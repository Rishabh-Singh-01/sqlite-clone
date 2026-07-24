package main

import "./db/table"
import "core:encoding/json"
import "core:fmt"
import "core:os"
import "db/catalog"
import "db/engine"
import "storage/codec"

main :: proc() {
	db := engine.init_database()
	engine.bootstrap(&db)
	engine.create_table(&db, "user")
	tb := engine.open_table(&db, "user")
	fmt.println(tb)
	// fmt.println(db.pg.buffer_pool)
	// engine.debug_pages(&db)
	// fmt.println(db.hm.slotted_pages_id[:])
	// fmt.println(db.pg)
	users: []codec.User
	user_json, _ := os.read_entire_file(
		"assets/mock_user_table_random_1000.json",
		context.allocator,
	)
	_ = json.unmarshal(user_json, &users)

	// user_table := table.init()
	for user in users {
		engine.insert_row_generic(&db, &tb, user)
	}
	table.scan_generic(tb.heap_manager, &db.pg, &tb)
	table.traverse_index_generic(&tb, &db.pg)
	engine.get_by_index(&db, &tb, 929)

	// table.destroy(&user_table)
}
