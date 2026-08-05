// ----- SLOTTED PAGE -----
/*
 * Slotted Page Binary Layout:
 *
 * ┌─────────────┬─────────────────┬─────────────────┬─────────┬─────────┬─────────────────────┐
 * │  page_type  │ free_space_start│  free_space_end │ Slot 0  │ Slot 1  │  ...                │
 * │   4 bytes   │    4 bytes      │     4 bytes     │ 8 bytes │ 8 bytes │                     │
 * └─────────────┴─────────────────┴─────────────────┼─────────┴─────────┘                     │
 *                                                   │          <── FREE SPACE ──>              │
 *                                         ┌─────────┴──────────────────────────────────────┐  │
 *                                         │            Row N  ···  Row 1  │  Row 0         │  │
 *                                         └────────────────────────────────────────────────┘  │
 *                                                                                              │
 * Each Slot (8 bytes):                                                                         │
 *   [0..3] row_offset  — byte offset of the row within the page                               │
 *   [4..7] row_size    — size of the row in bytes                                             │
 */
package heap

import "./../../common/"
import "./../../utils/"
import "./../codec/"
import "./../page/"
import "./../pager/"
import "core:encoding/endian"
import "core:fmt"

// ----- PAGE LAYOUT HELPERS -----

@(private)
PAGE_HEADER_FREE_PTR_SIZE :: 8

@(private)
PAGE_SLOT_SIZE :: 8

get_page_free_ptr_size :: proc() -> u32 {
	return PAGE_HEADER_FREE_PTR_SIZE
}

get_slot_size :: proc() -> u32 {
	return PAGE_SLOT_SIZE
}

get_page_header_size :: proc() -> u32 {
	return common.PAGE_TYPE_SIZE + get_page_free_ptr_size()
}

@(private)
Slotted_Page_Metadata :: struct {
	id: u32,
}

Slotted_Page :: struct {
	free_space_start: u32,
	free_space_end:   u32,
	data:             []u8,
	metadata:         Slotted_Page_Metadata,
}

get_page_used_bytes :: proc(p: ^Slotted_Page) -> u32 {
	return common.PAGE_TOTAL_SIZE - (p.free_space_end - p.free_space_start)
}

@(private)
get_page_remaining_bytes_page :: proc(p: page.Page) -> u32 {
	slotted_page := init_slotted_page(p)
	return slotted_page.free_space_end - slotted_page.free_space_start
}

@(private)
get_page_remaining_bytes_slotted_page :: proc(p: Slotted_Page) -> u32 {
	return p.free_space_end - p.free_space_start
}

get_page_remaining_bytes :: proc {
	get_page_remaining_bytes_page,
	get_page_remaining_bytes_slotted_page,
}

@(private)
get_page_slots_count :: proc(p: Slotted_Page) -> u32 {
	total_slots_size := p.free_space_start - get_page_header_size()
	total_slots := total_slots_size / get_page_free_ptr_size()
	return total_slots
}

@(private)
get_free_space_start :: proc(p: page.Page) -> u32 {
	return utils.read_u32le(p.data, common.PAGE_TYPE_SIZE, (get_page_free_ptr_size() / 2))
}

@(private)
get_free_space_end :: proc(p: page.Page) -> u32 {
	return utils.read_u32le(
		p.data,
		common.PAGE_TYPE_SIZE + (get_page_free_ptr_size() / 2),
		(get_page_free_ptr_size() / 2),
	)
}

// ----- INIT -----

prepare_slotted_page :: proc(p: page.Page) -> Slotted_Page {
	type_num := page.get_page_type_num(page.Page_Type.Slotted)
	utils.write_u32le(0, common.PAGE_TYPE_SIZE, type_num, p.data)
	utils.write_u32le(
		common.PAGE_TYPE_SIZE,
		get_page_free_ptr_size() / 2,
		get_page_header_size(),
		p.data,
	)
	utils.write_u32le(
		common.PAGE_TYPE_SIZE + (get_page_free_ptr_size() / 2),
		get_page_free_ptr_size() / 2,
		common.PAGE_TOTAL_SIZE,
		p.data,
	)
	return Slotted_Page {
		data = p.data,
		free_space_start = get_free_space_start(p),
		free_space_end = get_free_space_end(p),
		metadata = Slotted_Page_Metadata{id = p.metadata.id},
	}
}

init_slotted_page :: proc(p: page.Page) -> Slotted_Page {
	return Slotted_Page {
		data = p.data,
		free_space_start = get_free_space_start(p),
		free_space_end = get_free_space_end(p),
		metadata = Slotted_Page_Metadata{id = p.metadata.id},
	}
}

// ----- INSERT -----

// Writes the in-memory free_space_start and free_space_end values back into the page buffer.
@(private)
flush_free_pointers :: proc(p: ^Slotted_Page) {
	utils.write_u32le(
		common.PAGE_TYPE_SIZE,
		PAGE_HEADER_FREE_PTR_SIZE / 2,
		p.free_space_start,
		p.data,
	)
	utils.write_u32le(
		common.PAGE_TYPE_SIZE + (PAGE_HEADER_FREE_PTR_SIZE / 2),
		PAGE_HEADER_FREE_PTR_SIZE / 2,
		p.free_space_end,
		p.data,
	)
}

update_page_row :: proc(p: ^Slotted_Page, row_size: u32, row: codec.User) -> u32 {
	slot_num := get_page_slots_count(p^)
	offset := p.free_space_end - row_size
	codec.serialize(row, p.data, offset)
	p.free_space_end -= row_size

	codec.serialize_num(p.free_space_end, p.free_space_start, p.data)
	p.free_space_start += u32(get_page_free_ptr_size() / 2)
	codec.serialize_num(row_size, p.free_space_start, p.data)
	p.free_space_start += u32(get_page_free_ptr_size() / 2)

	flush_free_pointers(p)

	return slot_num
}

update_page_row_bytes :: proc(p: ^Slotted_Page, row_size: u32, row: []u8) -> u32 {
	slot_num := get_page_slots_count(p^)
	offset := p.free_space_end - row_size
	copy(p.data[offset:], row[:])
	p.free_space_end -= row_size

	codec.serialize_num(p.free_space_end, p.free_space_start, p.data)
	p.free_space_start += u32(get_page_free_ptr_size() / 2)
	codec.serialize_num(row_size, p.free_space_start, p.data)
	p.free_space_start += u32(get_page_free_ptr_size() / 2)

	flush_free_pointers(p)

	return slot_num
}

update_row_by_slot_id :: proc(p: Slotted_Page, slot_id: u32, buf: []u8) {
	pos := get_page_header_size() + (slot_id * get_page_free_ptr_size())
	row_offset := utils.read_u32le(p.data, pos, get_page_free_ptr_size() / 2)
	copy(p.data[row_offset:], buf)
}

// ----- LOOKUP -----

find_row_by_slot_id :: proc(p: Slotted_Page, slot_id: u32) {
	pos := get_page_header_size() + (slot_id * get_page_free_ptr_size())
	row_offset := utils.read_u32le(p.data, pos, get_page_free_ptr_size() / 2)
	codec.debug_print_row(p.data, &row_offset)
}

find_row_by_id :: proc(p: Slotted_Page, key: u32) -> bool {
	slots_count := get_page_slots_count(p)
	pos := u32(get_page_header_size())

	for _ in 0 ..< slots_count {
		row_offset := utils.read_u32le(p.data, pos, get_page_free_ptr_size() / 2)
		pos += get_page_free_ptr_size()
		actual_id, _ := endian.get_u32(p.data[row_offset:row_offset + 4], .Little)
		if actual_id == key {
			fmt.println("------------------------")
			fmt.println("Found the row with key: ", key)
			codec.debug_print_row(p.data, &row_offset)
			fmt.println("------------------------")
			return true
		}

		row_offset += 4
		str_len, _ := endian.get_u32(p.data[row_offset:row_offset + 4], .Little)
	}
	return false
}

// ----- DEBUG -----

debug_page :: proc {
	debug_page_via_page,
	debug_page_via_slotted_page,
}

@(private)
debug_page_via_page :: proc(p: page.Page) {
	page := init_slotted_page(p)
	fmt.printfln("======= Slotted Page (Id: %d) =======", p.metadata.id)
	slots_count := get_page_slots_count(page)
	fmt.printfln("Total Slots: %d", slots_count)
	pos := u32(get_page_header_size())
	for _ in 0 ..< slots_count {
		row_offset := utils.read_u32le(page.data, pos, get_page_free_ptr_size() / 2)
		pos += get_page_free_ptr_size()
		codec.debug_print_row(page.data, &row_offset)
	}
}

@(private)
debug_page_via_slotted_page :: proc(page: Slotted_Page) {
	fmt.printfln("------Printing Page (%d)-----------", page.metadata.id)
	slots_count := get_page_slots_count(page)
	pos := u32(get_page_header_size())
	for visited_slots_count in 0 ..< slots_count {
		fmt.printfln(">>>>>> Slot %d <<<<<<", visited_slots_count + 1)
		row_offset := utils.read_u32le(page.data, pos, get_page_free_ptr_size() / 2)
		pos += get_page_free_ptr_size()
		codec.debug_print_row(page.data, &row_offset)
	}
	fmt.println("-----------------------------------")
}

can_insert_row :: proc(p: Slotted_Page, bytes_required: u32) -> bool {
	bytes_remaining := get_page_remaining_bytes(p)
	return bytes_remaining >= bytes_required
}

get_kv_from_rid :: proc(pg: ^pager.Pager, rid: common.RID) -> common.KV_Pair {
	cur_page, _ := pager.get_page_by_id(pg, rid.page_id)
	sp := init_slotted_page(cur_page)
	slot_id := rid.slot_num
	pos := get_page_header_size() + (slot_id * get_page_free_ptr_size())
	row_offset := utils.read_u32le(sp.data, pos, get_page_free_ptr_size() / 2)

	id, _ := endian.get_u32(sp.data[row_offset:row_offset + 4], .Little)
	row_offset += 4
	str_len, _ := endian.get_u32(sp.data[row_offset:row_offset + 4], .Little)
	row_offset += 4
	str := string(sp.data[row_offset:row_offset + str_len])

	return common.KV_Pair{key = id, value = str}
}
