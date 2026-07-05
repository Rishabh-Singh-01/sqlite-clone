package btree

import "./../../common/"
import "./../../utils/"
import "./../codec/"
import "./../page/"
import "./../pager/"
import "core:fmt"
// TODO: only for dev/debug purpose, will remove later
import "./../slotted_page/"

@(private)
KEY_COUNT_SIZE :: 4

@(private)
KEY_SIZE :: 4

@(private)
PAGE_ID_SIZE :: 4

@(private)
RID_SIZE :: 8

Btree :: struct {
	root: page.Page,
}

get_page_key_count_size :: proc() -> u32 {
	return KEY_COUNT_SIZE
}

get_page_key_size :: proc() -> u32 {
	return KEY_SIZE
}

get_page_page_id_size :: proc() -> u32 {
	return PAGE_ID_SIZE
}

get_key_page_id_size :: proc() -> u32 {
	return get_page_key_size() + get_page_page_id_size()
}

get_page_rid_size :: proc() -> u32 {
	return RID_SIZE
}

Internal_Node_Metadata :: struct {
	id:         u32,
	keys_count: u32,
}

Internal_Node :: struct {
	buf:      []u8,
	metadata: Internal_Node_Metadata,
}

RID :: struct {
	page_id:  u32,
	slot_num: u32,
}

Leaf_Node_Metadata :: struct {
	id:         u32,
	keys_count: u32,
}

Leaf_Node :: struct {
	buf:      []u8,
	metadata: Leaf_Node_Metadata,
}

get_page_header_size :: proc() -> u32 {
	return common.get_page_type_size() + get_page_key_count_size()
}

get_key_counts :: proc(p: page.Page) -> u32 {
	return codec.convert_buf_into_u32le(
		p.data,
		common.get_page_type_size(),
		get_page_key_count_size(),
	)
}

prepare_internal_node :: proc(p: page.Page) -> Internal_Node {
	page.mark_page_with_type(p, page.Page_Type.Btree_Internal_Node)
	node := Internal_Node{}
	node.buf = p.data
	node.metadata = Internal_Node_Metadata {
		id         = p.metadata.id,
		keys_count = 0,
	}
	return node
}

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

get_page_id_from_internal :: proc(node: Internal_Node, key_num: u32) -> u32 {
	offset := get_page_header_size() + (key_num * get_key_page_id_size())
	return codec.convert_buf_into_u32le(node.buf, offset, get_key_page_id_size())
}

get_key_from_internal :: proc(node: Internal_Node, key_num: u32) -> u32 {
	offset := get_page_header_size() + (key_num * get_key_page_id_size()) + get_page_page_id_size()
	return codec.convert_buf_into_u32le(node.buf, offset, get_page_page_id_size())
}

get_next_rid_from_leaf :: proc(node: Leaf_Node, key_num: u32) -> RID {
	offset :=
		get_page_header_size() +
		(key_num * (get_page_key_size() + get_page_rid_size())) +
		get_page_key_size()
	rid := RID{}
	rid.page_id = codec.convert_buf_into_u32le(node.buf, offset, get_page_rid_size() / 2)
	rid.slot_num = codec.convert_buf_into_u32le(
		node.buf,
		offset + get_page_rid_size() / 2,
		get_page_rid_size() / 2,
	)
	return rid
}

get_internal_node_by_id :: proc(node: ^Internal_Node, id: u32) {
	utils.read_file_with_offset(
		common.get_db_file(),
		i64(id * common.get_page_total_size()),
		node.buf,
	)
	node.metadata.id = id
	keys_count := codec.convert_buf_into_u32le(
		node.buf,
		common.get_page_type_size(),
		get_page_page_id_size(),
	)
	node.metadata.keys_count = keys_count
}

get_leaf_node_by_id :: proc(node: ^Leaf_Node, id: u32) {
	utils.read_file_with_offset(
		common.get_db_file(),
		i64(id * common.get_page_total_size()),
		node.buf,
	)
	node.metadata.id = id
	keys_count := codec.convert_buf_into_u32le(
		node.buf,
		common.get_page_type_size(),
		get_page_page_id_size(),
	)
	node.metadata.keys_count = keys_count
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
			next_slotted_page := slotted_page.init_slotted_page(next_page)
			slotted_page.find_row_by_slot_id(next_slotted_page, next_rid.slot_num)
		}
	}
}

update_internal_node :: proc(node: ^Internal_Node, key: u32, page_id: u32) {
	if (get_page_remaining_bytes(node) >= get_key_page_id_size()) {
		add_to_internal_node(node, key, page_id)
		return
	}
}

//////
//

get_leaf_node_key_size :: proc() -> u32 {
	return KEY_SIZE
}

get_leaf_node_rid_size :: proc() -> u32 {
	return RID_SIZE
}

can_insert_into_leaf_node :: proc(node: Leaf_Node, bytes: u32) -> bool {
	bytes_occupied :=
		get_page_header_size() +
		(node.metadata.keys_count * (get_leaf_node_key_size() + get_leaf_node_rid_size()))
	bytes_remaining := common.get_page_total_size() - bytes_occupied
	return bytes_remaining >= bytes
}

init_btree :: proc(p: page.Page) -> Btree {
	p_type := page.get_page_type(p.data)
	if !(p_type == page.Page_Type.Btree_Internal_Node ||
		   p_type == page.Page_Type.Btree_Leaf_Node) {
		fmt.println("Should provide valid page type for btree root")
	}
	return Btree{root = p}
}

prepare_leaf_node :: proc(p: page.Page) -> Leaf_Node {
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

//
// init_leaf_node_via_details :: proc(node_id: u32, keys_count: u32, buf: []u8) -> Leaf_Node {
// 	node := Leaf_Node{}
// 	node.buf = buf
// 	node.metadata = Leaf_Node_Metadata {
// 		id         = node_id,
// 		keys_count = keys_count,
// 	}
// 	return node
// }
//
shift_right_keys_to_new_node :: proc(cur_node: ^Leaf_Node, new_node: ^Leaf_Node, key_idx: u32) {
	offset :=
		get_page_header_size() + (key_idx * (get_leaf_node_key_size() + get_leaf_node_rid_size()))
	copy(new_node.buf[get_page_header_size():], cur_node.buf[offset:])
	fmt.println("cur node buf", cur_node.buf)
	fmt.println("new node buf", new_node.buf)
	remaining_keys := cur_node.metadata.keys_count - key_idx
	cur_node.metadata.keys_count = key_idx
	codec.convert_u32le_into_buf(
		common.get_page_type_size(),
		get_page_key_count_size(),
		cur_node.metadata.keys_count,
		cur_node.buf,
	)
	new_node.metadata.keys_count = remaining_keys
	codec.convert_u32le_into_buf(
		common.get_page_type_size(),
		get_page_key_count_size(),
		new_node.metadata.keys_count,
		new_node.buf,
	)
	for &d in cur_node.buf[offset:] {
		d = 0
	}
}

// TODO: only appending at last for now, assuming unlimited lemgth
add_to_internal_node :: proc(node: ^Internal_Node, key: u32, prev_page_id: u32) {
	total_keys := node.metadata.keys_count
	offset := get_page_header_size() + (total_keys * get_key_page_id_size())
	codec.convert_u32le_into_buf(offset, get_page_page_id_size(), prev_page_id, node.buf)
	offset += get_page_page_id_size()
	codec.convert_u32le_into_buf(offset, get_page_key_size(), key, node.buf)
	node.metadata.keys_count += 1
	codec.convert_u32le_into_buf(
		common.get_page_type_size(),
		get_page_key_count_size(),
		node.metadata.keys_count,
		node.buf,
	)
}

add_to_internal_node_at_last :: proc(node: ^Internal_Node, page_id: u32) {
	total_keys := node.metadata.keys_count
	offset := get_page_header_size() + (total_keys * get_key_page_id_size())
	codec.convert_u32le_into_buf(offset, get_page_page_id_size(), page_id, node.buf)
}

// TODO: only appending at last for now, assuming unlimited lemgth
add_to_leaf_node :: proc(node: ^Leaf_Node, key: u32, rid: RID) {
	total_keys := node.metadata.keys_count
	offset := get_page_header_size() + (total_keys * (get_page_key_size() + get_page_rid_size()))
	codec.convert_u32le_into_buf(offset, get_page_key_size(), key, node.buf)
	offset += get_page_key_size()
	codec.convert_u32le_into_buf(offset, get_page_rid_size() / 2, rid.page_id, node.buf)
	offset += get_page_rid_size() / 2
	codec.convert_u32le_into_buf(offset, get_page_rid_size() / 2, rid.slot_num, node.buf)
	node.metadata.keys_count += 1
	codec.convert_u32le_into_buf(
		common.get_page_type_size(),
		get_page_key_count_size(),
		node.metadata.keys_count,
		node.buf,
	)
}

@(private)
get_key_from_leaf_node_via_idx :: proc(n: Leaf_Node, idx: u32) -> u32 {
	offset := get_page_header_size() + (idx * (get_page_key_size() + get_page_rid_size()))
	return codec.convert_buf_into_u32le(n.buf, offset, get_page_key_size())
}

insert_rid_into_btree :: proc(
	bt: ^Btree,
	parent_node: ^page.Page,
	cur_node: ^page.Page,
	key: u32,
	rid: RID,
	pg: ^pager.Pager,
) {
	cur_node_type := page.get_page_type(cur_node.data)

	if cur_node_type == page.Page_Type.Btree_Internal_Node {
		cur_internal_page := page.init_page(cur_node.metadata.id, cur_node.data)
		cur_internal_node := init_internal_node(cur_internal_page)
		// TODO: do the logic for splitting

		keys_count := cur_internal_node.metadata.keys_count
		for i in 0 ..< keys_count {
			k := get_key_from_internal(cur_internal_node, i)
			if key < k {
				next_node_id := get_page_id_from_internal(cur_internal_node, i)
				next_page, _ := pager.get_page_by_id(pg, next_node_id)
				insert_rid_into_btree(bt, &cur_internal_page, &next_page, key, rid, pg)
				return
			}
		}
		next_node_id := get_page_id_from_internal(cur_internal_node, keys_count)
		next_page, _ := pager.get_page_by_id(pg, next_node_id)
		insert_rid_into_btree(bt, &cur_internal_page, &next_page, key, rid, pg)
		return
	}

	if cur_node_type == page.Page_Type.Btree_Leaf_Node {
		cur_leaf_page := page.init_page(cur_node.metadata.id, cur_node.data)
		cur_leaf_node := init_leaf_node(cur_leaf_page)
		bytes_to_insert := get_leaf_node_key_size() + get_leaf_node_rid_size()

		if !can_insert_into_leaf_node(cur_leaf_node, bytes_to_insert) {
			// Get the mid key
			keys_count := cur_leaf_node.metadata.keys_count
			mid_key_idx := keys_count / 2
			mid_key := get_key_from_leaf_node_via_idx(cur_leaf_node, mid_key_idx)

			// create a new intenral node
			new_root_page := page.Page{}
			new_root_node := Internal_Node{}
			if parent_node == nil {
				new_root_page = pager.get_new_page(pg)
				new_root_node = prepare_internal_node(new_root_page)
			} else {
				new_root_page = parent_node^
				new_root_node = init_internal_node(parent_node^)
			}

			// push the key to the internal node
			add_to_internal_node(&new_root_node, mid_key, cur_leaf_node.metadata.id)

			// create a new leaf node
			new_leaf_page := pager.get_new_page(pg)
			new_leaf_node := prepare_leaf_node(new_leaf_page)

			fmt.println("main cur leaf", cur_leaf_node.buf)
			// push the right keys to the new node & remove the left keys from cur node
			shift_right_keys_to_new_node(&cur_leaf_node, &new_leaf_node, mid_key_idx)

			// do the linking between the nodes
			add_to_internal_node_at_last(&new_root_node, new_leaf_node.metadata.id)

			// add the new key
			add_to_leaf_node(&new_leaf_node, key, rid)

			// flush everything
			pager.flush_page(pg, cur_leaf_page)
			pager.flush_page(pg, new_root_page)
			pager.flush_page(pg, new_leaf_page)

			// update the root node of btree
			bt.root = new_root_page
			return
		}

		add_to_leaf_node(&cur_leaf_node, key, rid)
		pager.flush_page(pg, cur_leaf_page)
	}
}
