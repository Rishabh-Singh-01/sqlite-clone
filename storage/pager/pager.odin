package pager

import "../../utils/"
import "./../codec/"
import "core:encoding/endian"
import "core:fmt"
import "core:mem"

Pager :: struct {
	db_file:          string,
	total_page_size:  u32,
	page_header_size: u32,
	pages_count:      u32,
	buffer:           []u8,
}

@(private)
reset_pager_buf :: proc(pager: ^Pager) {
	mem.set(&pager.buffer[0], 0, size_of(pager.buffer))
}

init :: proc(pager: ^Pager) {
	pager.db_file = "db/test.bin"
	pager.total_page_size = 4096
	pager.page_header_size = 4
	pager.pages_count = 0
	pager.buffer = make([]u8, pager.total_page_size)
}

destroy :: proc(pager: ^Pager) {
	delete(pager.buffer)
}

@(private)
get_new_page :: proc(pager: ^Pager) -> Page {
	reset_pager_buf(pager)
	pager.pages_count += 1
	return init_page(pager.buffer, pager.pages_count)
}

@(private)
get_last_page :: proc(pager: ^Pager) -> (page: Page, err: utils.Error) {
	reset_pager_buf(pager)
	page_offset := pager.pages_count >= 1 ? pager.pages_count - 1 : 0
	bytes_read := utils.read_file_with_offset(
		pager.db_file,
		i64(page_offset * pager.total_page_size),
		pager.buffer,
	) or_return
	return init_page(pager.buffer, pager.pages_count), nil
}

get_page_by_num :: proc(pager: ^Pager, num: u32) -> (page: Page, err: utils.Error) {
	reset_pager_buf(pager)
	page_offset := num - 1 >= 1 ? num - 1 : 0
	bytes_read := utils.read_file_with_offset(
		pager.db_file,
		i64(u32(page_offset) * pager.total_page_size),
		pager.buffer,
	) or_return
	return init_page(pager.buffer, u32(num)), nil
}

update_page_size :: proc(page: ^Page, size: ^u32) {
	offset := u32(0)
	codec.serialize_num(size, &offset, page.buffer)
}

insert_row :: proc(pager: ^Pager, row: codec.User) -> Page {
	page, _ := get_last_page(pager)
	bytes_used := get_page_used_bytes(&page)
	bytes_used = bytes_used == 0 ? pager.page_header_size : bytes_used
	bytes_remaining := pager.total_page_size - bytes_used
	row_size := u32(codec.get_serialized_size(row))

	if bytes_remaining < row_size {
		page = get_new_page(pager)
		bytes_used = pager.page_header_size
		bytes_remaining := pager.total_page_size - bytes_used
	}

	new_page_size := bytes_used + row_size
	update_page_size(&page, &new_page_size)

	codec.serialize(row, pager.buffer, &bytes_used)
	return page
}

flush_page :: proc(pager: ^Pager, page: ^Page) -> utils.Error {
	page_offset := pager.pages_count >= 1 ? pager.pages_count - 1 : 0
	utils.write_file_with_offset(
		pager.db_file,
		i64(page_offset * pager.total_page_size),
		pager.buffer,
	) or_return
	return nil
}


find_row_by_id :: proc(pager: ^Pager, page_id: u32, id: u32) -> bool {
	page, _ := get_page_by_num(pager, page_id)
	bytes_used := get_page_used_bytes(&page)
	pos := u32(pager.page_header_size)
	for pos < bytes_used {
		actual_id, _ := endian.get_u32(page.buffer[pos:pos + 4], .Little)
		if actual_id == id {
			fmt.println("Found the row by id")
			codec.read_row(page.buffer, &pos)
			return true
		}

		pos += 4
		str_len, _ := endian.get_u32(page.buffer[pos:pos + 4], .Little)
		pos += 4
		pos += u32(str_len)
	}

	return false
}
