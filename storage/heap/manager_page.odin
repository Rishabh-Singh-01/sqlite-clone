package heap

import "../../common/"
import "../../utils/"
import "../page/"
import "../pager/"
import "core:fmt"

@(private)
HM_PAGE_PAGES_COUNT_LEN_SIZE :: 4
HM_PAGE_PAGE_ID_SIZE :: 4

@(private)
get_hm_page_header_size :: proc() -> u32 {
	return common.PAGE_TYPE_SIZE + HM_PAGE_PAGES_COUNT_LEN_SIZE
}

@(private)
write_hm_page_pages_count_header :: proc(count: u32, buf: []u8) {
	off := u32(common.PAGE_TYPE_SIZE)
	utils.write_u32le(off, HM_PAGE_PAGES_COUNT_LEN_SIZE, count, buf)
}

read_hm_page_pages_count_header :: proc(buf: []u8) -> u32 {
	off := u32(common.PAGE_TYPE_SIZE)
	return utils.read_u32le(buf, off, HM_PAGE_PAGES_COUNT_LEN_SIZE)
}

@(private)
get_total_size_hm_page :: proc(count: u32) -> u32 {
	return get_hm_page_header_size() + count * HM_PAGE_PAGE_ID_SIZE
}

get_new_hm_page :: proc(pg: ^pager.Pager) -> page.Page {
	p := pager.get_new_page(pg)
	page.mark_page_with_type(&p, page.Page_Type.Heap_Manager)
	pager.flush_page(pg, p)
	return p
}

@(private)
flush_heap_pages_in_hm_page :: proc(pg: ^pager.Pager, hm: ^HeapManager) {
	count := u32(len(hm.slotted_pages_id))

	write_hm_page_pages_count_header(count, hm.hm_page.data)
	off := get_hm_page_header_size()
	idx := u32(0)
	for idx < count {
		utils.write_u32le(off, HM_PAGE_PAGE_ID_SIZE, hm.slotted_pages_id[idx], hm.hm_page.data)
		idx += 1
		off += HM_PAGE_PAGE_ID_SIZE
	}

	pager.flush_page(pg, hm.hm_page)
}

add_heap_id_to_hm_page :: proc(pg: ^pager.Pager, p_id: u32, hm: ^HeapManager) {
	append(&hm.slotted_pages_id, p_id)
	flush_heap_pages_in_hm_page(pg, hm)
}

load_heap_id_to_hm_page :: proc(pg: ^pager.Pager, p_id: u32, hm: ^HeapManager) {
	append(&hm.slotted_pages_id, p_id)
}

load_heap_pages_from_hm_page :: proc(pg: ^pager.Pager, hm: ^HeapManager) {
	count := read_hm_page_pages_count_header(hm.hm_page.data)

	off := get_hm_page_header_size()
	// NOTE: skipping the first one as its heap root and hence already loaded
	idx := u32(1)
	off += HM_PAGE_PAGE_ID_SIZE
	for idx < count {

		p_id := utils.read_u32le(hm.hm_page.data, off, HM_PAGE_PAGES_COUNT_LEN_SIZE)
		append(&hm.slotted_pages_id, p_id)
		idx += 1
		off += HM_PAGE_PAGE_ID_SIZE
	}
}

debug_hm_page :: proc(p: page.Page) {
	count := utils.read_u32le(p.data, common.PAGE_TYPE_SIZE, HM_PAGE_PAGES_COUNT_LEN_SIZE)
	fmt.printfln("======= HM Page (Id: %d) =======", p.metadata.id)
	fmt.printfln("Total Columns: %d", count)

	off := get_hm_page_header_size()
	idx := u32(0)
	for idx < count {
		p_id := utils.read_u32le(p.data, off, HM_PAGE_PAGE_ID_SIZE)
		fmt.printfln("Heap Page Id => %d", p_id)
		idx += 1
		off += HM_PAGE_PAGE_ID_SIZE
	}
}


prepare_hm :: proc(p: page.Page) -> HeapManager {
	hm := HeapManager {
		hm_page = p,
	}
	count := utils.read_u32le(p.data, common.PAGE_TYPE_SIZE, HM_PAGE_PAGES_COUNT_LEN_SIZE)

	off := get_hm_page_header_size()
	idx := u32(0)
	for idx < count {
		p_id := utils.read_u32le(p.data, off, HM_PAGE_PAGE_ID_SIZE)
		append(&hm.slotted_pages_id, p_id)
		idx += 1
		off += HM_PAGE_PAGE_ID_SIZE
	}

	return hm
}
