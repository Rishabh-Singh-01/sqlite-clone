// ----- INSERTION -----
// B+Tree insertion handling (descend, add to leaf, add to internal).
package btree

import "./../../common/"
import "./../../utils/"
import "./../page/"
import "./../pager/"
import "core:fmt"

// ----- DESCENT -----

descend_tree_till_leaf :: proc(bt: ^Btree, key: u32, pg: ^pager.Pager) -> page.Page {
	cur_page := bt.root

	for true {
		cur_page_type := page.get_page_type(cur_page.data)

		if cur_page_type != page.Page_Type.Btree_Internal_Node &&
		   cur_page_type != page.Page_Type.Btree_Leaf_Node {
			panic("Descend Tree Failed. Found Cur Page type invalid")
		}

		if cur_page_type == page.Page_Type.Btree_Leaf_Node {
			return cur_page
		}

		cur_node := init_internal_node(cur_page)
		key_counts := cur_node.metadata.keys_count
		next_node_id := get_page_id_from_internal(cur_node, key_counts)
		for i in 0 ..< key_counts {
			cur_node_key := get_key_from_internal(cur_node, i)
			if key < cur_node_key {
				next_node_id = get_page_id_from_internal(cur_node, i)
				break
			}
		}
		common.push_stack(&bt.stack, cur_page)
		cur_page, _ = pager.get_page_by_id(pg, next_node_id)
	}

	panic("Descend Tree Failed. Final page should never be this")
}

// ----- INSERT -----

add_key_rid_to_leaf_node :: proc(node: ^Leaf_Node, key: u32, rid: common.RID) {
	total_keys := node.metadata.keys_count
	insertion_offset :=
		get_page_header_size() + (total_keys * (get_page_key_size() + get_page_rid_size()))

	// find the valid key to insert to main sorted order
	for i in 0 ..< total_keys {
		k := get_key_from_leaf_node_via_idx(node^, i)
		if key < k {
			insertion_offset =
				get_page_header_size() + (u32(i) * (get_page_key_size() + get_page_rid_size()))
			break
		}
	}

	// shifting the arr to the right side
	cur_len := get_page_header_size() + (total_keys * (get_page_key_size() + get_page_rid_size()))
	starting_idx := insertion_offset
	size_to_move := get_page_key_size() + get_page_rid_size()
	for j := cur_len - 1; j >= starting_idx; j -= 1 {
		node.buf[j + size_to_move] = node.buf[j]
	}
	for j := starting_idx; j < starting_idx + size_to_move; j += 1 {
		node.buf[j] = 0
	}

	// inserting in the right place
	offset := insertion_offset
	utils.write_u32le(offset, get_page_key_size(), key, node.buf)
	offset += get_page_key_size()
	utils.write_u32le(offset, get_page_rid_size() / 2, rid.page_id, node.buf)
	offset += get_page_rid_size() / 2
	utils.write_u32le(offset, get_page_rid_size() / 2, rid.slot_num, node.buf)

	// updating the key count
	node.metadata.keys_count += 1
	utils.write_u32le(
		common.PAGE_TYPE_SIZE,
		get_page_key_count_size(),
		node.metadata.keys_count,
		node.buf,
	)
}

insert_into_leaf_and_flush :: proc(
	leaf_page: ^page.Page,
	pair: common.Key_RID_Pair,
	pg: ^pager.Pager,
) -> bool {
	cur_leaf_page := page.new_page(leaf_page.metadata.id, leaf_page.data)
	cur_leaf_node := init_leaf_node(cur_leaf_page)
	bytes_to_insert := get_leaf_node_key_size() + get_leaf_node_rid_size()

	if !can_insert_into_leaf_node(cur_leaf_node, bytes_to_insert) {
		return false
	}

	add_key_rid_to_leaf_node(&cur_leaf_node, pair.key, pair.rid)
	pager.flush_page(pg, cur_leaf_page)
	return true
}

insert_into_internal_and_flush :: proc(p: ^page.Page, param: Split_Node_Result, pg: ^pager.Pager) {
	node := init_internal_node(p^)
	total_keys := node.metadata.keys_count
	insertion_offset :=
		get_page_header_size() +
		(total_keys * (get_page_key_size() + get_page_page_id_size())) +
		get_page_page_id_size()

	key := param.promotion_key
	prev_page_id := param.left_page_id
	next_page_id := param.right_page_id

	// find the valid key to insert to main sorted order
	for i in 0 ..< total_keys {
		k := get_key_from_internal(node, i)
		if key < k {
			insertion_offset =
				get_page_header_size() +
				(u32(i) * (get_page_key_size() + get_page_page_id_size())) +
				get_page_page_id_size()
			break
		}
	}

	// shifting the arr to the right side
	cur_len :=
		get_page_header_size() +
		(total_keys * (get_page_key_size() + get_page_page_id_size())) +
		get_page_page_id_size()
	starting_idx := insertion_offset
	size_to_move := get_page_key_size() + get_page_page_id_size()
	for j := cur_len - 1; j >= starting_idx; j -= 1 {
		node.buf[j + size_to_move] = node.buf[j]
	}
	for j := starting_idx; j < starting_idx + size_to_move; j += 1 {
		node.buf[j] = 0
	}

	// inserting in the right place
	offset := insertion_offset - get_page_page_id_size()
	utils.write_u32le(offset, get_page_page_id_size(), prev_page_id, node.buf)
	offset = insertion_offset
	utils.write_u32le(offset, get_page_key_size(), key, node.buf)
	offset += get_page_key_size()
	utils.write_u32le(offset, get_page_page_id_size(), next_page_id, node.buf)

	// updating the key count
	node.metadata.keys_count += 1
	utils.write_u32le(
		common.PAGE_TYPE_SIZE,
		get_page_key_count_size(),
		node.metadata.keys_count,
		node.buf,
	)

	pager.flush_page(pg, p^)
}

insert_into_btree :: proc(bt: ^Btree, pair: common.Key_RID_Pair, pg: ^pager.Pager) {
	common.clear_stack(&bt.stack)

	leaf_page := descend_tree_till_leaf(bt, pair.key, pg)
	insertion_completed := insert_into_leaf_and_flush(&leaf_page, pair, pg)
	if insertion_completed {
		return
	}

	result := split_leaf(leaf_page, pair, pg)
	propagate_split(bt, result, pg)
}
