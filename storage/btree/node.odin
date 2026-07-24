// ----- B+TREE NODE -----
// Core types, layout diagrams, and size helpers for B+Tree nodes.
/*
 * B+Tree Leaf Node Binary Layout:
 *
 * ┌─────────────┬────────────┬─────────────────────────────────────────┐
 * │  page_type  │ keys_count │  Entry 0  │  Entry 1  │  ...            │
 * │   4 bytes   │  4 bytes   │ 12 bytes  │ 12 bytes  │                 │
 * └─────────────┴────────────┴─────────────────────────────────────────┘
 *
 * Each Entry (12 bytes):
 *   [0..3]  key      (u32)
 *   [4..7]  page_id  (u32)  ─── RID
 *   [8..11] slot_num (u32)  ─/
 *
 *
 * B+Tree Internal Node Binary Layout:
 *
 * ┌─────────────┬────────────┬──────────┬───────┬──────────┬───────┬──────────┐
 * │  page_type  │ keys_count │ child_0  │ key_0 │ child_1  │ key_1 │ child_2  │ ...
 * │   4 bytes   │  4 bytes   │ 4 bytes  │4 bytes│ 4 bytes  │4 bytes│ 4 bytes  │
 * └─────────────┴────────────┴──────────┴───────┴──────────┴───────┴──────────┘
 *
 * There are always (keys_count + 1) child page pointers and keys_count separator keys.
 */
package btree

import "./../../common/"
import "./../../utils/"
import "./../page/"
import "./../pager/"
import "core:fmt"

// ----- CONSTANTS -----

@(private)
KEY_COUNT_SIZE :: 4

@(private)
KEY_SIZE :: 4

@(private)
PAGE_ID_SIZE :: 4

@(private)
RID_SIZE :: 8

// ----- TYPES -----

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

Split_Node_Result :: struct {
	promotion_key: u32,
	left_page_id:  u32,
	right_page_id: u32,
}

// ----- SIZE & OFFSET HELPERS -----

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
	return common.PAGE_TYPE_SIZE + get_page_key_count_size()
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
	return utils.read_u32le(
		p.data,
		common.PAGE_TYPE_SIZE,
		get_page_key_count_size(),
	)
}

// ----- LEAF NODE -----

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

@(private)
get_page_remaining_bytes_leaf_node :: proc(node: ^Leaf_Node) -> u32 {
	used_size :=
		get_page_header_size() +
		(node.metadata.keys_count * (get_page_key_size() + get_page_rid_size()))
	return common.PAGE_TOTAL_SIZE - used_size
}

can_insert_into_leaf_node :: proc(node: Leaf_Node, bytes: u32) -> bool {
	bytes_occupied :=
		get_page_header_size() +
		(node.metadata.keys_count * (get_leaf_node_key_size() + get_leaf_node_rid_size()))
	bytes_remaining := common.PAGE_TOTAL_SIZE - bytes_occupied
	return bytes_remaining >= bytes
}

get_next_rid_from_leaf :: proc(node: Leaf_Node, key_num: u32) -> common.RID {
	offset :=
		get_page_header_size() +
		(key_num * (get_page_key_size() + get_page_rid_size())) +
		get_page_key_size()
	rid := common.RID{}
	rid.page_id = utils.read_u32le(node.buf, offset, get_page_rid_size() / 2)
	rid.slot_num = utils.read_u32le(
		node.buf,
		offset + get_page_rid_size() / 2,
		get_page_rid_size() / 2,
	)
	return rid
}

get_key_from_leaf_node_via_idx :: proc(n: Leaf_Node, idx: u32) -> u32 {
	offset := get_page_header_size() + (idx * (get_page_key_size() + get_page_rid_size()))
	return utils.read_u32le(n.buf, offset, get_page_key_size())
}

// ----- INTERNAL NODE -----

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
	return common.PAGE_TOTAL_SIZE - used_size
}

can_insert_into_internal_node :: proc(node: Internal_Node, bytes: u32) -> bool {
	bytes_occupied :=
		get_page_header_size() +
		(node.metadata.keys_count * get_key_page_id_size()) +
		get_page_page_id_size()
	bytes_remaining := common.PAGE_TOTAL_SIZE - bytes_occupied
	return bytes_remaining >= bytes
}

get_page_id_from_internal :: proc(node: Internal_Node, key_num: u32) -> u32 {
	offset := get_page_header_size() + (key_num * get_key_page_id_size())
	return utils.read_u32le(node.buf, offset, get_key_page_id_size())
}

get_key_from_internal :: proc(node: Internal_Node, key_num: u32) -> u32 {
	offset := get_page_header_size() + (key_num * get_key_page_id_size()) + get_page_page_id_size()
	return utils.read_u32le(node.buf, offset, get_page_key_size())
}

get_page_remaining_bytes :: proc {
	get_page_remaining_bytes_internal_node,
	get_page_remaining_bytes_leaf_node,
}

// ----- BTREE INIT -----

init_btree :: proc(pg: ^pager.Pager) -> Btree {
	node := pager.get_new_page(pg)
	page.mark_page_with_type(&node, page.Page_Type.Btree_Leaf_Node)
	pager.flush_page(pg, node)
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
