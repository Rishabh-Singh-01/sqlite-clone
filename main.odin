package main

import "./db/table"
import "core:encoding/json"
import "core:os"
import "storage/codec"

main :: proc() {
	users: []codec.User
	user_json, _ := os.read_entire_file(
		"assets/mock_user_table_random_1000.json",
		context.allocator,
	)
	_ = json.unmarshal(user_json, &users)

	user_table := table.init()
	for user in users {
		table.insert_row(&user_table, user)
	}
	// table.scan(&user_table)
	// table.traverse_index(&user_table)
	table.get_by_index(&user_table, 698)

	table.destroy(&user_table)
}
