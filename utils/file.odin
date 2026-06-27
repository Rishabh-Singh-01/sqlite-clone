package utils

import "core:encoding/endian"
import "core:os"

// TODO: Error handling Required
read_file_with_offset :: proc(
	file_name: string,
	offset: i64,
	buf: []u8,
) -> (
	bytes_read: int,
	err: os.Error,
) {
	file := os.open(file_name) or_return
	defer os.close(file)
	os.seek(file, offset, .Start) or_return
	n, _ := os.read(file, buf)
	return n, os.ERROR_NONE
}

write_file_with_offset :: proc(
	file_name: string,
	offset: i64,
	buf: []u8,
) -> (
	bytes_read: int,
	err: os.Error,
) {
	file := os.open(file_name, os.O_WRONLY | os.O_CREATE) or_return
	defer os.close(file)
	os.seek(file, offset, .Start) or_return
	n := os.write(file, buf) or_return
	return n, os.ERROR_NONE
}

get_file_size :: proc(file_name: string) -> (size: i64, err: os.Error) {
	file_info := os.stat(file_name, context.allocator) or_return
	return file_info.size, nil
}
