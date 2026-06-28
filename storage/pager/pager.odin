package pager

import "../../utils/"
import "./../../common/"
import "./../page/"
import "core:mem"

Pager :: struct {
	db_file: string,
	buffer:  []u8,
}

@(private)
reset_pager_buf :: proc(pager: ^Pager) {
	mem.set(&pager.buffer[0], 0, size_of(pager.buffer))
}

init :: proc() -> Pager {
	pager := Pager{}
	pager.db_file = common.get_db_file()
	pager.buffer = make([]u8, common.get_page_total_size())
	return pager
}

destroy :: proc(pager: ^Pager) {
	delete(pager.buffer)
}

get_new_page :: proc(pager: ^Pager) -> page.Page {
	reset_pager_buf(pager)
	new_page_count := get_total_pages(pager^) + 1
	return page.init_page(id = new_page_count, buf = pager.buffer)
}

get_last_page :: proc(pager: ^Pager) -> (p: page.Page, err: utils.Error) {
	reset_pager_buf(pager)
	page_count := get_total_pages(pager^)
	page_offset := page_count >= 1 ? page_count - 1 : 0
	bytes_read := utils.read_file_with_offset(
		pager.db_file,
		i64(page_offset * common.get_page_total_size()),
		pager.buffer,
	) or_return
	return page.init_page(id = page_count, buf = pager.buffer), nil
}

get_page_by_id :: proc(pager: ^Pager, id: u32) -> (p: page.Page, err: utils.Error) {
	reset_pager_buf(pager)
	page_offset := id - 1 >= 1 ? id - 1 : 0
	bytes_read := utils.read_file_with_offset(
		pager.db_file,
		i64(u32(page_offset) * common.get_page_total_size()),
		pager.buffer,
	) or_return
	return page.init_page(id = id, buf = pager.buffer), nil
}

// TODO: do this
flush_page :: proc(pager: ^Pager, p: page.Page) -> utils.Error {
	page_offset := p.metadata.id - 1
	utils.write_file_with_offset(
		pager.db_file,
		i64(page_offset * common.get_page_total_size()),
		pager.buffer,
	) or_return
	return nil
}

get_total_pages :: proc(pager: Pager) -> u32 {
	file_size, _ := utils.get_file_size(pager.db_file)
	return u32(file_size) / common.get_page_total_size()
}
