// ----- TRAVERSE & LOOKUP -----
// B+Tree traversal and debugging utilities.
package btree

import "./../../common/"
import "./../../utils/"
import "./../page/"
import "./../pager/"
import "core:fmt"

// ----- TRAVERSAL & LOOKUP -----

traverse :: proc(pg: ^pager.Pager, p: ^page.Page, on_rid: proc(rid: common.RID)) {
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
			traverse(pg, &next_page, on_rid)
		}
	}

	if (node_type == page.Page_Type.Btree_Leaf_Node) {
		node := init_leaf_node(p^)
		key_counts := node.metadata.keys_count
		for i in 0 ..< key_counts {
			next_rid := get_next_rid_from_leaf(node, i)
			on_rid(next_rid)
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
		case page.Page_Type.Slotted,
		     page.Page_Type.Schema,
		     page.Page_Type.Heap_Manager,
		     page.Page_Type.Not_Supported,
		     page.Page_Type.DB_Header:
			{}
		}
	}
}

get_by_condn_rec :: proc(
	pg: ^pager.Pager,
	p: ^page.Page,
	key: u32,
	fn: proc(a_key: u32, e_key: u32) -> bool,
	key_fn: proc(k: u32, key: u32) -> bool,
) -> [dynamic]common.RID {
	current := p
	res := [dynamic]common.RID{}

	node_type := page.get_page_type(current.data)

	switch node_type {
	case page.Page_Type.Btree_Internal_Node:
		node := init_internal_node(current^)

		// Find the child that may contain the key.
		idx: u32 = 0
		for idx < node.metadata.keys_count {
			k := get_key_from_internal(node, idx)
			if key_fn(k, key) || key < k {
				next_node_id := get_page_id_from_internal(node, idx)
				next_page, _ := pager.get_page_by_id(pg, next_node_id)
				current = &next_page
				temp := get_by_condn_rec(pg, current, key, fn, key_fn)
				append_elems(&res, ..temp[:])
			}
			idx += 1
		}
		next_node_id := get_page_id_from_internal(node, idx)
		next_page, _ := pager.get_page_by_id(pg, next_node_id)
		current = &next_page
		temp := get_by_condn_rec(pg, current, key, fn, key_fn)
		append_elems(&res, ..temp[:])

		return res

	case page.Page_Type.Btree_Leaf_Node:
		node := init_leaf_node(current^)

		for i in 0 ..< node.metadata.keys_count {
			k := get_key_from_leaf_node_via_idx(node, i)
			if fn(k, key) {
				append(&res, get_next_rid_from_leaf(node, i))
			}
		}
		return res

	case page.Page_Type.Slotted,
	     page.Page_Type.Schema,
	     page.Page_Type.Heap_Manager,
	     page.Page_Type.Not_Supported,
	     page.Page_Type.DB_Header:
		{}
	}
	return res
}

get_by_condn :: proc(
	pg: ^pager.Pager,
	p: ^page.Page,
	key: u32,
	fn: proc(a_key: u32, e_key: u32) -> bool,
) -> [dynamic]common.RID {
	current := p
	res := [dynamic]common.RID{}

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
				if fn(k, key) {
					append(&res, get_next_rid_from_leaf(node, i))
				}
			}

		case page.Page_Type.Slotted,
		     page.Page_Type.Schema,
		     page.Page_Type.Heap_Manager,
		     page.Page_Type.Not_Supported,
		     page.Page_Type.DB_Header:
			{}
		}
	}
	return res
}

// ----- DEBUG -----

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
