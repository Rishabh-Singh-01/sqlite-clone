package pager

import "../../utils/"
import "./../../common/"
import "./../page/"
import "core:fmt"

Pager :: struct {
	db_file:     string,
	buffer_pool: map[u32]page.Page,
}

init :: proc() -> Pager {
	pager := Pager{}
	pager.db_file = common.get_db_file()
	pager.buffer_pool = make(map[u32]page.Page)
	return pager
}

destroy :: proc(pager: ^Pager) {
	for _, p in pager.buffer_pool {
		delete(p.data)
	}
	delete(pager.buffer_pool)
}

get_new_page :: proc(pager: ^Pager) -> page.Page {
	p := page.init_page(
		id = get_total_pages(pager^),
		buf = make([]u8, common.get_page_total_size()),
	)
	pager.buffer_pool[p.metadata.id] = p
	flush_page(pager, p)
	return p
}

// get_last_page :: proc(pager: ^Pager) -> (p: page.Page, err: utils.Error) {
// 	page_count := get_total_pages(pager^)
// 	page_id := page_count - 1
// 	return get_page_by_id(pager, page_id)
// }

get_page_by_id :: proc(pager: ^Pager, id: u32) -> (p: page.Page, err: utils.Error) {
	pg, ok := pager.buffer_pool[id]
	if !ok {
		return page.Page{}, utils.Not_Found_Error{msg = "Page not found"}
	}
	bytes_read := utils.read_file_with_offset(
		pager.db_file,
		i64(id * common.get_page_total_size()),
		pg.data,
	) or_return
	return page.init_page(id = id, buf = pg.data), nil
}

flush_page :: proc(pager: ^Pager, p: page.Page) -> utils.Error {
	page_offset := p.metadata.id
	utils.write_file_with_offset(
		pager.db_file,
		i64(page_offset * common.get_page_total_size()),
		pager.buffer_pool[p.metadata.id].data,
	) or_return
	return nil
}

get_total_pages :: proc(pager: Pager) -> u32 {
	file_size, _ := utils.get_file_size(pager.db_file)
	return u32(file_size) / common.get_page_total_size()
}
