// ----- SPLIT & PROPAGATE -----
// B+Tree node splitting and split propagation handling.
package btree

import "./../../common/"
import "./../../utils/"
import "./../page/"
import "./../pager/"
import "core:fmt"

// ----- LEAF SPLIT -----

split_leaf :: proc(
	cur_page: page.Page,
	pair: common.Key_RID_Pair,
	pg: ^pager.Pager,
) -> Split_Node_Result {
	cur_leaf_page := page.new_page(cur_page.metadata.id, cur_page.data)
	cur_leaf_node := init_leaf_node(cur_leaf_page)

	key := pair.key
	rid := pair.rid
	// create a temp key store
	temp_key_store: [dynamic]u32
	leaf_node_keys_count := cur_leaf_node.metadata.keys_count
	i: u32
	is_extra_added := false
	idx: u32
	for i < leaf_node_keys_count {
		k := get_key_from_leaf_node_via_idx(cur_leaf_node, i)
		if key < k && !is_extra_added {
			idx = i
			append(&temp_key_store, key)
			is_extra_added = true
			continue
		}
		append(&temp_key_store, k)
		i += 1
	}
	if !is_extra_added {
		idx = i
		append(&temp_key_store, key)
		is_extra_added = true
	}

	// create a rid store
	temp_rid_store: [dynamic]common.RID
	i = 0
	is_extra_added = false
	for i < leaf_node_keys_count {
		if i == idx && !is_extra_added {
			append(&temp_rid_store, rid)
			is_extra_added = true
		} else {
			r := get_next_rid_from_leaf(cur_leaf_node, i)
			append(&temp_rid_store, r)
			i += 1
		}
	}
	if !is_extra_added {
		append(&temp_rid_store, rid)
		is_extra_added = true
	}

	// find the mid key from key store
	mid_key_idx := (leaf_node_keys_count + 1) / 2
	mid_key := temp_key_store[mid_key_idx]

	// create a new leaf node and copy the right side from key
	new_leaf_page := pager.get_new_page(pg)
	new_leaf_node := prepare_leaf_node(&new_leaf_page)
	key_to_insert := (leaf_node_keys_count + 1) - (mid_key_idx)
	for i in 0 ..< key_to_insert {
		utils.write_u32le(
			get_page_header_size() + (i * (get_page_key_size() + get_page_rid_size())),
			get_page_key_count_size(),
			temp_key_store[mid_key_idx + i],
			new_leaf_node.buf,
		)
		utils.write_u32le(
			get_page_header_size() +
			(i * (get_page_key_size() + get_page_rid_size())) +
			get_page_key_size(),
			get_page_rid_size() / 2,
			temp_rid_store[mid_key_idx + i].page_id,
			new_leaf_node.buf,
		)
		utils.write_u32le(
			get_page_header_size() +
			(i * (get_page_key_size() + get_page_rid_size())) +
			get_page_key_size() +
			get_page_rid_size() / 2,
			get_page_rid_size() / 2,
			temp_rid_store[mid_key_idx + i].slot_num,
			new_leaf_node.buf,
		)
	}
	new_leaf_node.metadata.keys_count = key_to_insert
	utils.write_u32le(
		common.PAGE_TYPE_SIZE,
		get_page_key_count_size(),
		new_leaf_node.metadata.keys_count,
		new_leaf_node.buf,
	)

	// zero out the left side of key in cur leaf node
	for &d in cur_leaf_node.buf[get_page_header_size():] {
		d = 0
	}
	key_to_insert = (mid_key_idx)
	for i in 0 ..< key_to_insert {
		utils.write_u32le(
			get_page_header_size() + (i * (get_page_key_size() + get_page_rid_size())),
			get_page_key_count_size(),
			temp_key_store[i],
			cur_leaf_node.buf,
		)
		utils.write_u32le(
			get_page_header_size() +
			(i * (get_page_key_size() + get_page_rid_size())) +
			get_page_key_size(),
			get_page_rid_size() / 2,
			temp_rid_store[i].page_id,
			cur_leaf_node.buf,
		)
		utils.write_u32le(
			get_page_header_size() +
			(i * (get_page_key_size() + get_page_rid_size())) +
			get_page_key_size() +
			get_page_rid_size() / 2,
			get_page_rid_size() / 2,
			temp_rid_store[i].slot_num,
			cur_leaf_node.buf,
		)
	}
	cur_leaf_node.metadata.keys_count = key_to_insert
	utils.write_u32le(
		common.PAGE_TYPE_SIZE,
		get_page_key_count_size(),
		cur_leaf_node.metadata.keys_count,
		cur_leaf_node.buf,
	)

	//flush pages
	pager.flush_page(pg, cur_leaf_page)
	pager.flush_page(pg, new_leaf_page)

	delete(temp_key_store)
	delete(temp_rid_store)

	return Split_Node_Result {
		promotion_key = mid_key,
		left_page_id = cur_leaf_node.metadata.id,
		right_page_id = new_leaf_page.metadata.id,
	}
}

// ----- INTERNAL SPLIT -----

split_internal :: proc(
	cur_page: page.Page,
	pair: Split_Node_Result,
	pg: ^pager.Pager,
) -> Split_Node_Result {
	cur_node := init_internal_node(cur_page)
	cur_node_total_keys := cur_node.metadata.keys_count

	// create the temp key store and add promotion key
	temp_key_store: [dynamic]u32
	for i in 0 ..< cur_node_total_keys {
		k := get_key_from_internal(cur_node, i)
		append(&temp_key_store, k)
	}
	idx := cur_node_total_keys
	for i in 0 ..< cur_node_total_keys {
		k := temp_key_store[i]
		if pair.promotion_key < k {
			idx = i
			break
		}
	}
	inject_at(&temp_key_store, idx, pair.promotion_key)

	// create temp page id store and insert right page id to it
	temp_page_id_store: [dynamic]u32
	for i in 0 ..= cur_node_total_keys {
		k := get_page_id_from_internal(cur_node, i)
		append(&temp_page_id_store, k)
	}
	for i in 0 ..= cur_node_total_keys {
		k := temp_page_id_store[i]
		if pair.left_page_id == k {
			idx = i + 1
			break
		}
	}
	inject_at(&temp_page_id_store, idx, pair.right_page_id)

	// Compute the middle (i.e. new promotion key)
	promote_key_idx := u32(len(temp_key_store) / 2)
	promote_key := temp_key_store[promote_key_idx]

	// Create a new page
	new_page := pager.get_new_page(pg)
	new_node := prepare_internal_node(&new_page)

	// Erase the cur node (left node) and rewrite it
	for &d in cur_node.buf[get_page_header_size():] {
		d = 0
	}
	left_node_keys_count := promote_key_idx
	for i in 0 ..< left_node_keys_count {
		utils.write_u32le(
			get_page_header_size() + (i * get_key_page_id_size()) + get_page_page_id_size(),
			get_page_key_size(),
			temp_key_store[i],
			cur_node.buf,
		)
	}
	for i in 0 ..= left_node_keys_count {
		utils.write_u32le(
			get_page_header_size() + (i * get_key_page_id_size()),
			get_page_page_id_size(),
			temp_page_id_store[i],
			cur_node.buf,
		)
	}
	cur_node.metadata.keys_count = left_node_keys_count
	utils.write_u32le(
		common.PAGE_TYPE_SIZE,
		get_page_key_count_size(),
		cur_node.metadata.keys_count,
		cur_node.buf,
	)

	// rewrite new node (right node)
	total_key_store_len := u32(len(temp_key_store))
	right_idx := u32(0)
	for i in promote_key_idx + 1 ..< total_key_store_len {
		utils.write_u32le(
			get_page_header_size() +
			(right_idx * get_key_page_id_size()) +
			get_page_page_id_size(),
			get_page_key_size(),
			temp_key_store[i],
			new_node.buf,
		)
		right_idx += 1
	}
	right_idx = 0
	for i in promote_key_idx + 1 ..= total_key_store_len {
		utils.write_u32le(
			get_page_header_size() + (right_idx * get_key_page_id_size()),
			get_page_page_id_size(),
			temp_page_id_store[i],
			new_node.buf,
		)
		right_idx += 1
	}
	new_node.metadata.keys_count = total_key_store_len - promote_key_idx - 1
	utils.write_u32le(
		common.PAGE_TYPE_SIZE,
		get_page_key_count_size(),
		new_node.metadata.keys_count,
		new_node.buf,
	)

	//flush pages
	pager.flush_page(pg, cur_page)
	pager.flush_page(pg, new_page)

	delete(temp_key_store)
	delete(temp_page_id_store)

	return Split_Node_Result {
		promotion_key = promote_key,
		left_page_id = cur_node.metadata.id,
		right_page_id = new_node.metadata.id,
	}
}

// ----- PROPAGATION -----

propagate_split :: proc(bt: ^Btree, param: Split_Node_Result, pg: ^pager.Pager) {
	split_result := param

	for true {
		if common.empty_stack(bt.stack) {
			new_root_page := pager.get_new_page(pg)
			bt.root = new_root_page
			prepare_internal_node(&new_root_page)
			insert_into_internal_and_flush(&new_root_page, split_result, pg)
			return
		}

		cur_page := common.pop_stack(&bt.stack)
		cur_internal_node := init_internal_node(cur_page)
		bytes_to_insert := get_key_page_id_size()

		if can_insert_into_internal_node(cur_internal_node, bytes_to_insert) {
			insert_into_internal_and_flush(&cur_page, split_result, pg)
			return
		}

		split_result = split_internal(cur_page, split_result, pg)
	}
}
