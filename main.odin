package main

import "./common/"
import "./storage/page/"
import "./storage/slotted_page/"
import "./utils/"
import "core:encoding/json"
import "core:fmt"
import "core:os"
import "storage/btree"
import "storage/codec"
import "storage/pager"

main :: proc() {
	users: []codec.User
	user_json, _ := os.read_entire_file("resources/mock_user_table.json", context.allocator)
	_ = json.unmarshal(user_json, &users)

	main_pager := pager.init()

	for user in users {
		row_size := u32(codec.get_serialized_size(user))
		bytes_required := row_size + slotted_page.get_slot_size()
		cur_page, err := pager.get_last_page(&main_pager)
		cur_slotted_page := slotted_page.Slotted_Page{}

		switch e in err {
		case utils.Not_Found_Error:
			{
				cur_page = pager.get_new_page(&main_pager)
				cur_slotted_page = slotted_page.prepare_slotted_page(cur_page)
			}
		case utils.Value_Mismatch_Error, os.Error:
		case:
			{}
		}
		cur_slotted_page = slotted_page.init_slotted_page(cur_page)

		if !slotted_page.can_insert_row(cur_slotted_page, bytes_required) {
			cur_page = pager.get_new_page(&main_pager)
			codec.convert_u32le_into_buf(
				0,
				common.get_page_type_size(),
				page.get_page_type_num(page.Page_Type.Slotted),
				cur_page.data,
			)
			codec.convert_u32le_into_buf(
				common.get_page_type_size(),
				slotted_page.get_page_free_ptr_size() / 2,
				slotted_page.get_page_header_size(),
				cur_page.data,
			)
			codec.convert_u32le_into_buf(
				common.get_page_type_size() + (slotted_page.get_page_free_ptr_size() / 2),
				slotted_page.get_page_free_ptr_size() / 2,
				common.get_page_total_size(),
				cur_page.data,
			)
			cur_slotted_page = slotted_page.init_slotted_page(cur_page)
		}

		slotted_page.update_page_row(&cur_slotted_page, row_size, user)
		pager.flush_page(&main_pager, cur_page)
	}
	//
	total_pages := pager.get_total_pages(main_pager)
	for page_id in 0 ..< total_pages {
		cur_page, _ := pager.get_page_by_id(&main_pager, page_id)
		cur_slotted_page := slotted_page.init_slotted_page(cur_page)
		slotted_page.debug_page(cur_slotted_page)
	}
	//
	// total_pages = pager.get_total_pages(main_pager)
	// for page_id in 0 ..< total_pages {
	// 	cur_page, _ := pager.get_page_by_id(&main_pager, page_id)
	// 	cur_slotted_page := slotted_page.init_slotted_page(cur_page)
	// 	slotted_page.find_row_by_id(cur_slotted_page, 7)
	// }


	node := pager.get_new_page(&main_pager)
	page.mark_page_with_type(node, page.Page_Type.Btree_Leaf_Node)
	pager.flush_page(&main_pager, node)
	bt := btree.init_btree(node)
	for i in 0 ..< 9 {
		btree.insert_rid_into_btree(
			&bt,
			nil,
			&bt.root,
			users[i].id,
			btree.RID{page_id = u32(i / 2), slot_num = u32(i % 2)},
			&main_pager,
		)
	}
	btree.traverse(&main_pager, &bt.root)

	fmt.println(&main_pager.buffer_pool)

	pager.destroy(&main_pager)
}
