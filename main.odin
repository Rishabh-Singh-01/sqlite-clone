package main

import "core:encoding/json"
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

	// TODO: purposely made the page as harcoded 1
	pager.find_row_by_id(&pager_instance, 1, 6)
	pager.debug_page(&page)
}
