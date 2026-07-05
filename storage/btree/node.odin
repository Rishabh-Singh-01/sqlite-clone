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

get_page_value_size :: proc() -> u32 {
	return PAGE_ID_SIZE
}

get_key_val_size :: proc() -> u32 {
	return get_page_key_size() + get_page_value_size()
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
	used_size := get_page_header_size() + (node.metadata.keys_count * get_key_val_size())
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

get_next_node_from_internal :: proc(node: Internal_Node, key_num: u32) -> u32 {
	offset := get_page_header_size() + (key_num * get_page_rid_size())
	return codec.convert_buf_into_u32le(node.buf, offset, get_page_rid_size())
}

get_next_rid_from_leaf :: proc(node: Leaf_Node, key_num: u32) -> RID {
	offset := get_page_header_size() + (key_num * get_page_rid_size())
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
		get_page_value_size(),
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
		get_page_value_size(),
	)
	node.metadata.keys_count = keys_count
}

traverse :: proc(pg: ^pager.Pager, p: ^page.Page) {
	node_type := page.get_page_type(p.data)
	if (node_type != page.Page_Type.Btree_Internal_Node ||
		   node_type != page.Page_Type.Btree_Leaf_Node) {
		return
	}

	if (node_type == page.Page_Type.Btree_Internal_Node) {
		node := init_internal_node(p^)
		key_counts := node.metadata.keys_count
		for i in 0 ..= key_counts {
			next_node_id := get_next_node_from_internal(node, i)
			next_page, _ := pager.get_page_by_id(pg, next_node_id)
			traverse(pg, &next_page)
		}
	}

	if (node_type == page.Page_Type.Btree_Leaf_Node) {
		node := init_leaf_node(p^)
		key_counts := node.metadata.keys_count
		for i in 0 ..= key_counts {
			next_rid := get_next_rid_from_leaf(node, i)
			next_page, _ := pager.get_page_by_id(pg, next_rid.page_id)
			next_slotted_page := slotted_page.init_slotted_page(next_page)
			slotted_page.find_row_by_slot_id(next_slotted_page, next_rid.slot_num)
		}
	}
}

update_internal_node :: proc(node: ^Internal_Node, key: u32, page_id: u32) {
	if (get_page_remaining_bytes(node) >= get_key_val_size()) {
		add_to_internal_node(node, key, page_id)
		return
	}
}

// TODO: only appending at last for now, assuming unlimited lemgth
add_to_internal_node :: proc(node: ^Internal_Node, key: u32, page_id: u32) {
	total_keys := node.metadata.keys_count
	offset := get_page_header_size() + (total_keys * get_key_val_size())
	codec.convert_u32le_into_buf(offset, get_page_key_size(), key, node.buf)
	offset += get_page_key_size()
	codec.convert_u32le_into_buf(offset, get_page_value_size(), page_id, node.buf)
	node.metadata.keys_count += 1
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

// TODO: only appending at last for now, assuming unlimited lemgth
add_to_leaf_node :: proc(node: ^Leaf_Node, key: u32, rid: RID) {
	total_keys := node.metadata.keys_count
	offset := get_page_header_size() + (total_keys * get_page_rid_size())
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

insert_rid_into_btree :: proc(bt: ^Btree, key: u32, rid: RID, pg: ^pager.Pager) {
	cur_node := bt.root

	cur_node_type := page.get_page_type(cur_node.data)
	if cur_node_type == page.Page_Type.Btree_Leaf_Node {
		cur_page := page.init_page(cur_node.metadata.id, cur_node.data)
		cur_leaf_node := init_leaf_node(cur_page)
		bytes_to_insert := get_leaf_node_key_size() + get_leaf_node_rid_size()
		if !can_insert_into_leaf_node(cur_leaf_node, bytes_to_insert) {
			// TODO: do the logic for splitting
			fmt.println("should not be here")
		}

		add_to_leaf_node(&cur_leaf_node, key, rid)
		pager.flush_page(pg, cur_page)
	}
}
