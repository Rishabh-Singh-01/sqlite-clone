package main


import "./db/engine/"
import "./db/row"
import "./db/table"
import "./storage/heap"
import "core:encoding/json"
import "core:fmt"
import "core:os"
import "db/schema"
import "sql/executor"
import "storage/codec"

main :: proc() {
	db := engine.init_database()
	engine.bootstrap(&db)

	sc_id := schema.build_schema_column(schema.Schema_Column_Type.Int, "id")
	sc_name := schema.build_schema_column(schema.Schema_Column_Type.Text, "name")
	sc := schema.build_schema(sc_id, sc_name)

	engine.debug_pages(&db)
	engine.create_table(&db, "user", sc)
	fmt.println(1)
	tb := engine.open_table(&db, "user")

	// --- Load Mock JSON Data ---
	users: []codec.User
	user_json, _ := os.read_entire_file("assets/mock_user_table_100.json", context.allocator)
	_ = json.unmarshal(user_json, &users)

	// --- Bulk Insert 1000 Users ---
	for user in users {
		user_row := row.init_row(sc)
		row.add_value(&user_row, row.Row_Value(i32(user.id)))
		row.add_value(&user_row, row.Row_Value(user.name))

		engine.insert_row(&db, &tb, user_row)

		row.destroy(&user_row)
	}

	// --- Scan & Traverse ---
	// table.scan_generic(tb.heap_manager, &db.pg, &tb)
	// table.traverse_index_generic(&tb, &db.pg)

	/////////
	executor.execute(&db, "Select * from users;")

	// --- Lookup Example ---
	// engine.get_by_index(&db, &tb, 9)
}
