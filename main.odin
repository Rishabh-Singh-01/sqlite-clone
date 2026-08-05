package main


import "./db/engine/"
import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:strings"
import "sql/executor"
import "storage/codec"

main :: proc() {
	users: []codec.User
	user_json, _ := os.read_entire_file("assets/mock_user_table_100.json", context.allocator)
	_ = json.unmarshal(user_json, &users)

	db := engine.init_database()
	engine.bootstrap(&db)

	executor.execute(&db, `CREATE TABLE user (
	   id INT,
	   name TEXT
	 );`)

	parts: [dynamic]string
	for user in users {
		append(&parts, fmt.tprintf("(%d, '%s')", user.id, user.name))
	}
	query := fmt.tprintf("INSERT INTO user (id, name) VALUES %s;", strings.join(parts[:], ", "))
	executor.execute(&db, query)

	executor.execute(&db, "Select * from user where id < 63;")
}
