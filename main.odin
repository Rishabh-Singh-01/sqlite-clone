package main

import "./common/"
import "./storage/page/"
import "./storage/slotted_page/"
import "core:encoding/json"
import "core:os"
import "storage/codec"
import "storage/pager"

main :: proc() {
	users: []codec.User
	user_json, _ := os.read_entire_file("resources/mock_user_table.json", context.allocator)
	_ = json.unmarshal(user_json, &users)

	main_pager := pager.init()

	for user in users {
		row_size := u32(codec.get_serialized_size(user))
		bytes_required := row_size + slotted_page.get_page_slot_size()
		cur_page, _ := pager.get_last_page(&main_pager)
		cur_slotted_page := slotted_page.init_slotted_page(cur_page)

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
				slotted_page.get_page_slot_size() / 2,
				slotted_page.get_page_header_size(),
				cur_page.data,
			)
			codec.convert_u32le_into_buf(
				common.get_page_type_size() + (slotted_page.get_page_slot_size() / 2),
				slotted_page.get_page_slot_size() / 2,
				common.get_page_total_size(),
				cur_page.data,
			)
			cur_slotted_page = slotted_page.init_slotted_page(cur_page)
		}

		slotted_page.update_page_row(&cur_slotted_page, row_size, user)
		pager.flush_page(&main_pager, cur_page)
	}

	total_pages := pager.get_total_pages(main_pager)
	for page_id in 1 ..= total_pages {
		cur_page, _ := pager.get_page_by_id(&main_pager, page_id)
		cur_slotted_page := slotted_page.init_slotted_page(cur_page)
		slotted_page.debug_page(cur_slotted_page)
	}

	total_pages = pager.get_total_pages(main_pager)
	for page_id in 1 ..= total_pages {
		cur_page, _ := pager.get_page_by_id(&main_pager, page_id)
		cur_slotted_page := slotted_page.init_slotted_page(cur_page)
		slotted_page.find_row_by_id(cur_slotted_page, 7)
	}

	pager.destroy(&main_pager)
}
