package pager

import "./../codec/"
import "core:encoding/endian"
import "core:fmt"

@(private)
Page_Metadata :: struct {
	header_size: u32,
	slot_size:   u32,
	total_size:  u32,
}

Page :: struct {
	page_id:          u32,
	free_space_start: u32,
	free_space_end:   u32,
	buffer:           []u8,
	metadata:         Page_Metadata,
}

get_page_used_bytes :: proc(page: ^Page) -> u32 {
	return page.metadata.total_size - (page.free_space_end - page.free_space_start)
}

@(private)
get_page_remaining_bytes :: proc(page: ^Page) -> u32 {
	return page.free_space_end - page.free_space_start
}

@(private)
get_page_header_size :: proc(page: ^Page) -> u32 {
	return page.metadata.header_size
}

@(private)
get_page_free_space_start :: proc(page: ^Page) -> u32 {
	end := page.metadata.header_size / 2
	return endian.unchecked_get_u32le(page.buffer[:end])
}

@(private)
get_page_free_space_end :: proc(page: ^Page) -> u32 {
	start := (page.metadata.header_size / 2) - 1
	end := page.metadata.header_size
	return endian.unchecked_get_u32le(page.buffer[start:end])
}

@(private)
get_page_slot_size :: proc(page: ^Page) -> u32 {
	return page.metadata.slot_size
}

@(private)
get_page_total_size :: proc(page: ^Page) -> u32 {
	return page.metadata.total_size
}

@(private)
get_page_slots_count :: proc(page: ^Page) -> u32 {
	total_slots_size := page.free_space_start - get_page_header_size(page)
	total_slots := total_slots_size / get_page_slot_size(page)
	return total_slots
}

@(private)
init_page :: proc(
	buf: []u8,
	id: u32,
	free_space_start: u32,
	free_space_end: u32,
	total_size: u32,
) -> Page {
	return Page {
		buffer = buf,
		page_id = id,
		free_space_start = free_space_start,
		free_space_end = free_space_end,
		metadata = Page_Metadata{header_size = 8, slot_size = 8, total_size = total_size},
	}
}

@(private)
update_page_row :: proc(page: ^Page, row_size: u32, row: codec.User) -> u32 {
	offset := page.free_space_end - row_size
	codec.serialize(row, page.buffer, offset)
	page.free_space_end -= row_size
	update_page_header(page)
	return page.free_space_end
}

@(private)
update_page_header :: proc(page: ^Page) {
	codec.serialize_num(page.free_space_start, 0, page.buffer)
	codec.serialize_num(page.free_space_end, (get_page_header_size(page) / 2), page.buffer)
}

@(private)
update_page_slot :: proc(page: ^Page, slot_row_offset: u32, slot_row_length: u32) {
	codec.serialize_num(slot_row_offset, page.free_space_start, page.buffer)
	page.free_space_start += u32(get_page_slot_size(page) / 2)
	codec.serialize_num(slot_row_length, page.free_space_start, page.buffer)
	page.free_space_start += u32(get_page_slot_size(page) / 2)
	update_page_header(page)
}

@(private)
can_insert_row :: proc(page: ^Page, bytes_required: u32) -> bool {
	bytes_remaining := get_page_remaining_bytes(page)
	return bytes_remaining >= bytes_required
}

find_row_by_id :: proc(page: ^Page, key: u32) -> bool {
	slots_count := get_page_slots_count(page)
	visited_slots_count := u32(0)
	pos := u32(get_page_header_size(page))

	for visited_slots_count in 0 ..< slots_count {
		row_offset := codec.convert_buf_into_u32le(page.buffer, pos, get_page_slot_size(page) / 2)
		pos += get_page_slot_size(page)
		actual_id, _ := endian.get_u32(page.buffer[row_offset:row_offset + 4], .Little)
		if actual_id == key {
			fmt.println("------------------------")
			fmt.println("Found the row with key: ", key)
			codec.read_row(page.buffer, &row_offset)
			fmt.println("------------------------")
			return true
		}

		row_offset += 4
		str_len, _ := endian.get_u32(page.buffer[row_offset:row_offset + 4], .Little)
	}
	return false
}

debug_page :: proc(page: ^Page) {
	fmt.printfln("------Printing Page (%d)-----------", page.page_id)
	slots_count := get_page_slots_count(page)
	visited_slots_count := u32(0)
	pos := u32(get_page_header_size(page))
	for visited_slots_count < slots_count {
		fmt.printfln(">>>>>> Slot %d <<<<<<", visited_slots_count + 1)
		row_offset := codec.convert_buf_into_u32le(page.buffer, pos, get_page_slot_size(page) / 2)
		pos += get_page_slot_size(page)
		codec.read_row(page.buffer, &row_offset)
		visited_slots_count += 1
	}
	fmt.println("-----------------------------------")
}
