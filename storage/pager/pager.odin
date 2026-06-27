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
	pager.total_page_size = 8192
	pager.page_header_size = 8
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
	return init_page(
		buf = pager.buffer,
		id = pager.pages_count,
		free_space_start = pager.page_header_size,
		free_space_end = pager.total_page_size,
		total_size = pager.total_page_size,
	)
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
	free_space_start := codec.convert_buf_into_u32le(pager.buffer, 0, pager.page_header_size / 2)
	free_space_end := codec.convert_buf_into_u32le(
		pager.buffer,
		pager.page_header_size / 2,
		pager.page_header_size / 2,
	)
	return init_page(
			buf = pager.buffer,
			id = pager.pages_count,
			free_space_start = free_space_start,
			free_space_end = free_space_end,
			total_size = pager.total_page_size,
		),
		nil
}

@(private)
update_page_size :: proc(page: ^Page, size: u32) {
	offset := u32(0)
	codec.serialize_num(size, 0, page.buffer)
}

@(private)
allocate_page :: proc(pager: ^Pager, bytes_required: u32) -> Page {
	page, _ := get_last_page(pager)
	if !can_insert_row(&page, bytes_required) {
		page = get_new_page(pager)
	}
	return page
}

get_page_by_id :: proc(pager: ^Pager, id: u32) -> (page: Page, err: utils.Error) {
	reset_pager_buf(pager)
	page_offset := id - 1 >= 1 ? id - 1 : 0
	bytes_read := utils.read_file_with_offset(
		pager.db_file,
		i64(u32(page_offset) * pager.total_page_size),
		pager.buffer,
	) or_return
	free_space_start := codec.convert_buf_into_u32le(pager.buffer, 0, pager.page_header_size / 2)
	free_space_end := codec.convert_buf_into_u32le(
		pager.buffer,
		pager.page_header_size / 2,
		pager.page_header_size / 2,
	)
	return init_page(
			buf = pager.buffer,
			id = u32(id),
			free_space_start = free_space_start,
			free_space_end = free_space_end,
			total_size = pager.total_page_size,
		),
		nil
}

insert_row :: proc(pager: ^Pager, row: codec.User) -> Page {
	row_size := u32(codec.get_serialized_size(row))
	page := allocate_page(pager, row_size)
	row_offset := update_page_row(&page, row_size, row)
	update_page_slot(&page, row_offset, row_size)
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
	page, _ := get_page_by_id(pager, page_id)
	slots_count := get_page_slots_count(&page)
	visited_slots_count := u32(0)
	pos := u32(pager.page_header_size)
	for visited_slots_count < slots_count {
		row_offset := codec.convert_buf_into_u32le(page.buffer, pos, get_page_slot_size(&page) / 2)
		pos += get_page_slot_size(&page)
		actual_id, _ := endian.get_u32(page.buffer[row_offset:row_offset + 4], .Little)
		if actual_id == id {
			codec.read_row(page.buffer, &row_offset)
			return true
		}

		row_offset += 4
		str_len, _ := endian.get_u32(page.buffer[row_offset:row_offset + 4], .Little)
		visited_slots_count += 1
	}

	return false
}

get_total_pages :: proc(pager: ^Pager) -> u32 {
	file_size, _ := utils.get_file_size(pager.db_file)
	return u32(file_size) / pager.total_page_size
}
