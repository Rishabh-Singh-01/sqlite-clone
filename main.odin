package main

import "core:os"
import "storage"

main :: proc() {
	user := storage.User {
		id   = 15,
		name = "Yo",
	}
	serializer := storage.Serializer {
		buf = make([dynamic]u8),
	}

	storage.Write_buf(&serializer, user)
	ok := os.write_entire_file("db/test.bin", serializer.buf[:])

	bytes, _ := os.read_entire_file("db/test.bin", context.allocator)
	deserializer := storage.Deserializer {
		data = bytes,
		pos  = 0,
	}
	storage.Read_file(&deserializer)
}
