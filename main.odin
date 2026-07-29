package main


import "./db/engine/"
import "./db/row"
import "./db/table"
import "./storage/heap"
import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:strings"
import "db/schema"
import "sql/executor"
import "storage/codec"

main :: proc() {
	db := engine.init_database()
	engine.bootstrap(&db)

	executor.execute(&db, `CREATE TABLE user (
	   id INT,
	   name TEXT
	 );`)

	// --- Load Mock JSON Data ---
	users: []codec.User
	user_json, _ := os.read_entire_file("assets/mock_user_table_100.json", context.allocator)
	_ = json.unmarshal(user_json, &users)

	// --- Bulk Insert 1000 Users ---
	// for user in users {
	// 	executor.execute(
	// 		&db,
	// 		fmt.tprintf("INSERT INTO user (id, name) VALUES (%d, %s);", user.id, user.name),
	// 	)
	// }
	parts: [dynamic]string
	for user in users {
		append(&parts, fmt.tprintf("(%d, %s)", user.id, user.name))
	}
	query := fmt.tprintf("INSERT INTO user (id, name) VALUES %s;", strings.join(parts[:], ", "))
	executor.execute(&db, query)

	// --- Scan & Traverse ---
	// table.scan_generic(tb.heap_manager, &db.pg, &tb)
	// table.traverse_index_generic(&tb, &db.pg)

	/////////
	executor.execute(&db, "Select * from user;")

	// --- Lookup Example ---
	// engine.get_by_index(&db, &tb, 9)
}
