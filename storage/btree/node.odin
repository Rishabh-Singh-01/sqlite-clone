package btree

import "./../../common/"
import "./../../utils/"
import "./../codec/"
import "./../page/"
import "./../pager/"
import "core:fmt"

// TODO: only for dev/debug purpose, will remove later'
// used in traverse only, maybe make traverse func a callback acceptor
import "./../heap/"

@(private)
KEY_COUNT_SIZE :: 4

@(private)
KEY_SIZE :: 4

@(private)
PAGE_ID_SIZE :: 4

@(private)
RID_SIZE :: 8

Btree :: struct {
	root:  page.Page,
	stack: common.Stack(page.Page),
}

Internal_Node_Metadata :: struct {
	id:         u32,
	keys_count: u32,
}

Internal_Node :: struct {
	buf:      []u8,
	metadata: Internal_Node_Metadata,
}

Leaf_Node_Metadata :: struct {
	id:         u32,
	keys_count: u32,
}

Leaf_Node :: struct {
	buf:      []u8,
	metadata: Leaf_Node_Metadata,
}

@(private)
Split_Node_Result :: struct {
	promotion_key: u32,
	left_page_id:  u32,
	right_page_id: u32,
}

@(private)
get_page_key_count_size :: proc() -> u32 {
	return KEY_COUNT_SIZE
}

@(private)
get_page_key_size :: proc() -> u32 {
	return KEY_SIZE
}

@(private)
get_page_page_id_size :: proc() -> u32 {
	return PAGE_ID_SIZE
}

@(private)
get_key_page_id_size :: proc() -> u32 {
	return get_page_key_size() + get_page_page_id_size()
}

@(private)
get_page_rid_size :: proc() -> u32 {
	return RID_SIZE
}

@(private)
get_page_header_size :: proc() -> u32 {
	return common.get_page_type_size() + get_page_key_count_size()
}

@(private)
get_leaf_node_key_size :: proc() -> u32 {
	return KEY_SIZE
}

@(private)
get_leaf_node_rid_size :: proc() -> u32 {
	return RID_SIZE
}

@(private)
get_key_counts :: proc(p: page.Page) -> u32 {
	return utils.convert_buf_into_u32le(
		p.data,
		common.get_page_type_size(),
		get_page_key_count_size(),
	)
}

prepare_internal_node :: proc(p: ^page.Page) -> Internal_Node {
	page.mark_page_with_type(p, page.Page_Type.Btree_Internal_Node)
	node := Internal_Node{}
	keys_count := get_key_counts(p^)
	node.buf = p.data
	node.metadata = Internal_Node_Metadata {
		id         = p.metadata.id,
		keys_count = keys_count,
	}
	return node
}

@(private)
init_internal_node_via_page :: proc(p: page.Page) -> Internal_Node {
	node := Internal_Node{}
	node.buf = p.data
	keys_count := get_key_counts(p)
	node.metadata = Internal_Node_Metadata {
		id         = p.metadata.id,
		keys_count = keys_count,
	}
	return node
}

@(private)
init_internal_node_via_details :: proc(node_id: u32, keys_count: u32, buf: []u8) -> Internal_Node {
	node := Internal_Node{}
	node.buf = buf
	node.metadata = Internal_Node_Metadata {
		id         = node_id,
		keys_count = keys_count,
	}
	return node
}

init_internal_node :: proc {
	init_internal_node_via_page,
	init_internal_node_via_details,
}

@(private)
get_page_remaining_bytes_internal_node :: proc(node: ^Internal_Node) -> u32 {
	used_size := get_page_header_size() + (node.metadata.keys_count * get_key_page_id_size())
	return common.get_page_total_size() - used_size
}

@(private)
get_page_remaining_bytes_leaf_node :: proc(node: ^Leaf_Node) -> u32 {
	used_size :=
		get_page_header_size() +
		(node.metadata.keys_count * (get_page_key_size() + get_page_rid_size()))
	return common.get_page_total_size() - used_size
}

get_page_remaining_bytes :: proc {
	get_page_remaining_bytes_internal_node,
	get_page_remaining_bytes_leaf_node,
}

@(private)
get_page_id_from_internal :: proc(node: Internal_Node, key_num: u32) -> u32 {
	offset := get_page_header_size() + (key_num * get_key_page_id_size())
	return utils.convert_buf_into_u32le(node.buf, offset, get_key_page_id_size())
}

@(private)
get_key_from_internal :: proc(node: Internal_Node, key_num: u32) -> u32 {
	offset := get_page_header_size() + (key_num * get_key_page_id_size()) + get_page_page_id_size()
	return utils.convert_buf_into_u32le(node.buf, offset, get_page_key_size())
}

@(private)
get_next_rid_from_leaf :: proc(node: Leaf_Node, key_num: u32) -> common.RID {
	offset :=
		get_page_header_size() +
		(key_num * (get_page_key_size() + get_page_rid_size())) +
		get_page_key_size()
	rid := common.RID{}
	rid.page_id = utils.convert_buf_into_u32le(node.buf, offset, get_page_rid_size() / 2)
	rid.slot_num = utils.convert_buf_into_u32le(
		node.buf,
		offset + get_page_rid_size() / 2,
		get_page_rid_size() / 2,
	)
	return rid
}

traverse :: proc(pg: ^pager.Pager, p: ^page.Page) {
	node_type := page.get_page_type(p.data)
	if (!(node_type == page.Page_Type.Btree_Internal_Node ||
			   node_type == page.Page_Type.Btree_Leaf_Node)) {
		return
	}

	if (node_type == page.Page_Type.Btree_Internal_Node) {
		node := init_internal_node(p^)
		key_counts := node.metadata.keys_count
		for i in 0 ..= key_counts {
			next_node_id := get_page_id_from_internal(node, i)
			next_page, _ := pager.get_page_by_id(pg, next_node_id)
			traverse(pg, &next_page)
		}
	}

	if (node_type == page.Page_Type.Btree_Leaf_Node) {
		node := init_leaf_node(p^)
		key_counts := node.metadata.keys_count
		for i in 0 ..< key_counts {
			next_rid := get_next_rid_from_leaf(node, i)
			next_page, _ := pager.get_page_by_id(pg, next_rid.page_id)
			next_slotted_page := heap.init_slotted_page(next_page)
			heap.find_row_by_slot_id(next_slotted_page, next_rid.slot_num)
		}
	}
}

debug_page :: proc(p: ^page.Page) {
	node_type := page.get_page_type(p.data)
	if (!(node_type == page.Page_Type.Btree_Internal_Node ||
			   node_type == page.Page_Type.Btree_Leaf_Node)) {
		panic("Debugging for invalid btree node")
	}

	if (node_type == page.Page_Type.Btree_Internal_Node) {
		fmt.printfln("======= Btree Internal Page (Id: %d) =======", p.metadata.id)
		node := init_internal_node(p^)
		key_counts := node.metadata.keys_count
		for i in 0 ..< key_counts {
			next_node_id := get_page_id_from_internal(node, i)
			key := get_key_from_internal(node, i)
			fmt.printfln("Node Id: %d, Key: %d", next_node_id, key)
		}
		next_node_id := get_page_id_from_internal(node, key_counts)
		fmt.printfln("Node Id: %d", next_node_id)
	}

	if (node_type == page.Page_Type.Btree_Leaf_Node) {
		fmt.printfln("======= Btree Leaf Page (Id: %d) =======", p.metadata.id)
		node := init_leaf_node(p^)
		key_counts := node.metadata.keys_count
		for i in 0 ..< key_counts {
			next_rid := get_next_rid_from_leaf(node, i)
			key := get_key_from_leaf_node_via_idx(node, i)
			fmt.printfln(
				"Node Id: %d & Slot Num: %d, Key: %d",
				next_rid.page_id,
				next_rid.slot_num,
				key,
			)
		}
	}
}

get_by_key :: proc(pg: ^pager.Pager, p: ^page.Page, key: u32) -> common.RID {
	current := p

	for {
		node_type := page.get_page_type(current.data)

		switch node_type {
		case page.Page_Type.Btree_Internal_Node:
			node := init_internal_node(current^)

			// Find the child that may contain the key.
			idx: u32 = 0
			for idx < node.metadata.keys_count {
				k := get_key_from_internal(node, idx)
				if key < k {
					break
				}
				idx += 1
			}

			next_node_id := get_page_id_from_internal(node, idx)
			next_page, _ := pager.get_page_by_id(pg, next_node_id)
			current = &next_page

		case page.Page_Type.Btree_Leaf_Node:
			node := init_leaf_node(current^)

			for i in 0 ..< node.metadata.keys_count {
				k := get_key_from_leaf_node_via_idx(node, i)
				if k == key {
					return get_next_rid_from_leaf(node, i)
				}
			}

			return common.RID{}
		case page.Page_Type.Slotted:
			{}
		case page.Page_Type.Schema:
			{}
		case page.Page_Type.Not_Supported:
			{}
		case page.Page_Type.DB_Header:
			{}
		}
	}
}
can_insert_into_leaf_node :: proc(node: Leaf_Node, bytes: u32) -> bool {
	bytes_occupied :=
		get_page_header_size() +
		(node.metadata.keys_count * (get_leaf_node_key_size() + get_leaf_node_rid_size()))
	bytes_remaining := common.get_page_total_size() - bytes_occupied
	return bytes_remaining >= bytes
}

can_insert_into_internal_node :: proc(node: Internal_Node, bytes: u32) -> bool {
	bytes_occupied :=
		get_page_header_size() +
		(node.metadata.keys_count * get_key_page_id_size()) +
		get_page_page_id_size()
	bytes_remaining := common.get_page_total_size() - bytes_occupied
	return bytes_remaining >= bytes
}

init_btree :: proc(pg: ^pager.Pager) -> Btree {
	node := pager.get_new_page(pg)
	page.mark_page_with_type(&node, page.Page_Type.Btree_Leaf_Node)
	pager.flush_page(pg, node)
	p_type := page.get_page_type(node.data)
	bt := Btree {
		root = node,
	}
	common.push_stack(&bt.stack, node)
	return bt
}

get_btree :: proc(pg: ^pager.Pager, p_id: u32) -> Btree {
	node, _ := pager.get_page_by_id(pg, p_id)
	bt := Btree {
		root = node,
	}
	common.push_stack(&bt.stack, node)
	return bt
}


prepare_leaf_node :: proc(p: ^page.Page) -> Leaf_Node {
	page.mark_page_with_type(p, page.Page_Type.Btree_Leaf_Node)
	node := Leaf_Node{}
	node.buf = p.data
	node.metadata = Leaf_Node_Metadata {
		id         = p.metadata.id,
		keys_count = 0,
	}
	return node
}

init_leaf_node :: proc(p: page.Page) -> Leaf_Node {
	node := Leaf_Node{}
	node.buf = p.data
	keys_count := get_key_counts(p)
	node.metadata = Leaf_Node_Metadata {
		id         = p.metadata.id,
		keys_count = keys_count,
	}
	return node
}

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

	// inserting while shitfing the arr to the right side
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
	utils.convert_u32le_into_buf(offset, get_page_key_size(), key, node.buf)
	offset += get_page_key_size()
	utils.convert_u32le_into_buf(offset, get_page_rid_size() / 2, rid.page_id, node.buf)
	offset += get_page_rid_size() / 2
	utils.convert_u32le_into_buf(offset, get_page_rid_size() / 2, rid.slot_num, node.buf)

	// updating the key count
	node.metadata.keys_count += 1
	utils.convert_u32le_into_buf(
		common.get_page_type_size(),
		get_page_key_count_size(),
		node.metadata.keys_count,
		node.buf,
	)
}

@(private)
get_key_from_leaf_node_via_idx :: proc(n: Leaf_Node, idx: u32) -> u32 {
	offset := get_page_header_size() + (idx * (get_page_key_size() + get_page_rid_size()))
	return utils.convert_buf_into_u32le(n.buf, offset, get_page_key_size())
}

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

insert_into_leaf_and_flush :: proc(
	p: ^page.Page,
	pair: common.Key_RID_Pair,
	pg: ^pager.Pager,
) -> bool {
	cur_leaf_page := page.init_page(p.metadata.id, p.data)
	cur_leaf_node := init_leaf_node(cur_leaf_page)
	bytes_to_insert := get_leaf_node_key_size() + get_leaf_node_rid_size()

	if !can_insert_into_leaf_node(cur_leaf_node, bytes_to_insert) {
		return false
	}

	add_key_rid_to_leaf_node(&cur_leaf_node, pair.key, pair.rid)
	pager.flush_page(pg, cur_leaf_page)
	return true
}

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
		utils.convert_u32le_into_buf(
			get_page_header_size() + (i * get_key_page_id_size()) + get_page_page_id_size(),
			get_page_key_size(),
			temp_key_store[i],
			cur_node.buf,
		)
	}
	for i in 0 ..= left_node_keys_count {
		utils.convert_u32le_into_buf(
			get_page_header_size() + (i * get_key_page_id_size()),
			get_page_page_id_size(),
			temp_page_id_store[i],
			cur_node.buf,
		)
	}
	cur_node.metadata.keys_count = left_node_keys_count
	utils.convert_u32le_into_buf(
		common.get_page_type_size(),
		get_page_key_count_size(),
		cur_node.metadata.keys_count,
		cur_node.buf,
	)

	// rewrite new node (right node)
	total_key_store_len := u32(len(temp_key_store))
	temp := u32(0)
	for i in promote_key_idx + 1 ..< total_key_store_len {
		utils.convert_u32le_into_buf(
			get_page_header_size() + (temp * get_key_page_id_size()) + get_page_page_id_size(),
			get_page_key_size(),
			temp_key_store[i],
			new_node.buf,
		)
		temp += 1
	}
	temp = 0
	for i in promote_key_idx + 1 ..= total_key_store_len {
		utils.convert_u32le_into_buf(
			get_page_header_size() + (temp * get_key_page_id_size()),
			get_page_page_id_size(),
			temp_page_id_store[i],
			new_node.buf,
		)
		temp += 1
	}
	new_node.metadata.keys_count = total_key_store_len - promote_key_idx - 1
	utils.convert_u32le_into_buf(
		common.get_page_type_size(),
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

split_leaf :: proc(
	cur_page: page.Page,
	pair: common.Key_RID_Pair,
	pg: ^pager.Pager,
) -> Split_Node_Result {
	cur_leaf_page := page.init_page(cur_page.metadata.id, cur_page.data)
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
	// mid_key := get_key_from_leaf_node_via_idx(cur_leaf_node, mid_key_idx)

	// create a new leaf node and copy the right side from key
	new_leaf_page := pager.get_new_page(pg)
	new_leaf_node := prepare_leaf_node(&new_leaf_page)
	key_to_insert := (leaf_node_keys_count + 1) - (mid_key_idx)
	for i in 0 ..< key_to_insert {
		utils.convert_u32le_into_buf(
			get_page_header_size() + (i * (get_page_key_size() + get_page_rid_size())),
			get_page_key_count_size(),
			temp_key_store[mid_key_idx + i],
			new_leaf_node.buf,
		)
		utils.convert_u32le_into_buf(
			get_page_header_size() +
			(i * (get_page_key_size() + get_page_rid_size())) +
			get_page_key_size(),
			get_page_rid_size() / 2,
			temp_rid_store[mid_key_idx + i].page_id,
			new_leaf_node.buf,
		)
		utils.convert_u32le_into_buf(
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
	utils.convert_u32le_into_buf(
		common.get_page_type_size(),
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
		utils.convert_u32le_into_buf(
			get_page_header_size() + (i * (get_page_key_size() + get_page_rid_size())),
			get_page_key_count_size(),
			temp_key_store[i],
			cur_leaf_node.buf,
		)
		utils.convert_u32le_into_buf(
			get_page_header_size() +
			(i * (get_page_key_size() + get_page_rid_size())) +
			get_page_key_size(),
			get_page_rid_size() / 2,
			temp_rid_store[i].page_id,
			cur_leaf_node.buf,
		)
		utils.convert_u32le_into_buf(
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
	utils.convert_u32le_into_buf(
		common.get_page_type_size(),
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

	// inserting while shitfing the arr to the right side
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
	utils.convert_u32le_into_buf(offset, get_page_page_id_size(), prev_page_id, node.buf)
	offset = insertion_offset
	utils.convert_u32le_into_buf(offset, get_page_key_size(), key, node.buf)
	offset += get_page_key_size()
	utils.convert_u32le_into_buf(offset, get_page_page_id_size(), next_page_id, node.buf)

	// updating the key count
	node.metadata.keys_count += 1
	utils.convert_u32le_into_buf(
		common.get_page_type_size(),
		get_page_key_count_size(),
		node.metadata.keys_count,
		node.buf,
	)

	pager.flush_page(pg, p^)
}

propogate_split :: proc(bt: ^Btree, param: Split_Node_Result, pg: ^pager.Pager) {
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

insert_into_btree :: proc(bt: ^Btree, pair: common.Key_RID_Pair, pg: ^pager.Pager) {
	common.clear_stack(&bt.stack)

	fmt.println(1.1)
	fmt.println(bt.root.metadata.id)
	leaf_page := descend_tree_till_leaf(bt, pair.key, pg)
	fmt.println(1.2)
	insertion_completed := insert_into_leaf_and_flush(&leaf_page, pair, pg)
	fmt.println(1.3)
	if insertion_completed {
		return
	}

	fmt.println(1.4)
	result := split_leaf(leaf_page, pair, pg)
	fmt.println(1.5)
	propogate_split(bt, result, pg)
}
