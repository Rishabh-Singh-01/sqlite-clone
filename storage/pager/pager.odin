// ----- PAGER -----
// Disk I/O management and page buffering (buffer pool).
// Operates exclusively over fixed-size pages.
package pager

import "../../utils/"
import "./../../common/"
import "./../page/"
import "core:fmt"

Pager :: struct {
	db_file:     string,
	buffer_pool: map[u32]page.Page,
}

// ----- INIT -----

init :: proc() -> Pager {
	// Initialize the pager struct.
	pager_inst := Pager{}
	pager_inst.db_file = common.DB_FILE
	pager_inst.buffer_pool = make(map[u32]page.Page)
	return pager_inst
}

destroy :: proc(pager: ^Pager) {
	for _, p in pager.buffer_pool {
		delete(p.data)
	}
	delete(pager.buffer_pool)
}

// ----- PAGE ALLOCATION -----

get_new_page :: proc(pager: ^Pager) -> page.Page {
	p := page.new_page(
		id = get_total_pages(pager^),
		buf = make([]u8, common.PAGE_TOTAL_SIZE),
	)
	pager.buffer_pool[p.metadata.id] = p
	flush_page(pager, p)
	return p
}

// ----- PAGE I/O -----

get_page_by_id :: proc(pager: ^Pager, id: u32) -> (p: page.Page, err: utils.Error) {
	// Check the buffer pool cache first.
	// NOTE: Currently, if the page is NOT in the cache, we return an error rather than loading it from disk on demand.
	pg, ok := pager.buffer_pool[id]
	if !ok {
		return page.Page{}, utils.Not_Found_Error{msg = "Page not found"}
	}
	bytes_read := utils.read_file_with_offset(
		pager.db_file,
		i64(id * common.PAGE_TOTAL_SIZE),
		pg.data,
	) or_return
	return page.new_page(id = id, buf = pg.data), nil
}

flush_page :: proc(pager: ^Pager, p: page.Page) -> utils.Error {
	page_offset := p.metadata.id
	utils.write_file_with_offset(
		pager.db_file,
		i64(page_offset * common.PAGE_TOTAL_SIZE),
		pager.buffer_pool[p.metadata.id].data,
	) or_return
	return nil
}

get_total_pages :: proc(pager: Pager) -> u32 {
	file_size, _ := utils.get_file_size(pager.db_file)
	return u32(file_size) / common.PAGE_TOTAL_SIZE
}
