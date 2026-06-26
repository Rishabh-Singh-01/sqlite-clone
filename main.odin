package main

import "core:encoding/json"
import "core:fmt"
import "core:os"
import "storage/codec"
import "storage/pager"

main :: proc() {
	users: []codec.User
	user_json, _ := os.read_entire_file("resources/mock_user_table.json", context.allocator)
	_ = json.unmarshal(user_json, &users)

	pager_instance := pager.Pager{}
	pager.init(&pager_instance)
	page := pager.Page{}
	for user in users {
		page = pager.insert_row(&pager_instance, user)
		pager.flush_page(&pager_instance, &page)
	}

	// page, _ = pager.get_page_by_num(&pager_instance, 1)
	// offset :=
	// 	(page.page_number - 1) * pager_instance.total_page_size + pager_instance.page_header_size
	// codec.read_row(page.buffer, &offset)

	// TODO: purposely made the page as harcoded 1
	pager.find_row_by_id(&pager_instance, 1, 10)
}
