// ----- PAGE ABSTRACTION -----
// Raw fixed-size page representation and metadata.
package page

import "./../../common/"
import "./../../utils/"

Page_Type :: enum {
	Slotted,
	Btree_Internal_Node,
	Btree_Leaf_Node,
	Schema,
	Heap_Manager,
	DB_Header,
	Not_Supported,
}

Page_Metadata :: struct {
	id: u32,
}

Page :: struct {
	data:     []u8,
	metadata: Page_Metadata,
}

new_page :: proc(id: u32, buf: []u8) -> Page {
	page := Page{}
	page.data = buf
	page.metadata = Page_Metadata {
		id = id,
	}
	return page
}

// Canonical mapping of page types to their u32 representation.
get_page_type_num :: proc(type: Page_Type) -> u32 {
	switch type {
	case Page_Type.Slotted:
		return 0
	case Page_Type.Btree_Internal_Node:
		return 1
	case Page_Type.Btree_Leaf_Node:
		return 2
	case Page_Type.Schema:
		return 3
	case Page_Type.Heap_Manager:
		return 4
	case Page_Type.DB_Header:
		return 99
	case Page_Type.Not_Supported:
		return 999
	case:
		return 999
	}
}

get_page_type :: proc(buf: []u8) -> Page_Type {
	type_u32 := utils.read_u32le(buf, 0, common.PAGE_TYPE_SIZE)
	switch type_u32 {
	case 0:
		return Page_Type.Slotted
	case 1:
		return Page_Type.Btree_Internal_Node
	case 2:
		return Page_Type.Btree_Leaf_Node
	case 3:
		return Page_Type.Schema
	case 4:
		return Page_Type.Heap_Manager
	case 99:
		return Page_Type.DB_Header
	case:
		return Page_Type.Not_Supported
	}
}

mark_page_with_type :: proc(p: ^Page, type: Page_Type) {
	type_num := get_page_type_num(type)
	utils.write_u32le(0, common.PAGE_TYPE_SIZE, type_num, p.data)
}
