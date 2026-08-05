// ----- HEAP MANAGER -----
// Manages the allocation and usage of slotted pages in the heap.
package heap

import "./../../common/"
import "./../../utils"
import "./../codec/"
import "./../page/"
import "./../pager/"
import "core:fmt"

// HeapManager tracks the allocated pages for a given table's heap file.
HeapManager :: struct {
	hm_page:          page.Page,
	// TODO: currently its in memory, later make it persist (i think i did it)
	slotted_pages_id: [dynamic]u32,
}

build_heap_manager :: proc(pg: ^pager.Pager, p_id: u32) -> HeapManager {
	p, _ := pager.get_page_by_id(pg, p_id)
	return HeapManager{hm_page = p}
}

init_heap_manager :: proc(pg: ^pager.Pager) -> HeapManager {
	p := get_new_hm_page(pg)
	return HeapManager{hm_page = p}
}

get_new_heap_page :: proc(hm: ^HeapManager, pg: ^pager.Pager) -> Slotted_Page {
	cur_page := pager.get_new_page(pg)
	cur_slotted_page := prepare_slotted_page(cur_page)
	add_heap_id_to_hm_page(pg, cur_slotted_page.metadata.id, hm)
	// append(&hm.slotted_pages_id, cur_slotted_page.metadata.id)
	pager.flush_page(pg, cur_page)
	return cur_slotted_page
}

insert :: proc(hm: ^HeapManager, pg: ^pager.Pager, user: codec.User) -> common.RID {
	row_size := u32(codec.get_user_serialized_size(user))
	bytes_required := row_size + get_slot_size()
	// cur_page, err := pager.get_last_page(pg)
	cur_page := page.Page{}
	cur_slotted_page := Slotted_Page{}

	if len(hm.slotted_pages_id) == 0 {
		cur_page = pager.get_new_page(pg)
		cur_slotted_page = prepare_slotted_page(cur_page)
		add_heap_id_to_hm_page(pg, cur_slotted_page.metadata.id, hm)
		// append(&hm.slotted_pages_id, cur_slotted_page.metadata.id)
	} else {
		cur_page, _ = pager.get_page_by_id(pg, hm.slotted_pages_id[len(hm.slotted_pages_id) - 1])
	}
	cur_slotted_page = init_slotted_page(cur_page)

	if !can_insert_row(cur_slotted_page, bytes_required) {
		cur_page = pager.get_new_page(pg)
		utils.write_u32le(
			0,
			common.PAGE_TYPE_SIZE,
			page.get_page_type_num(page.Page_Type.Slotted),
			cur_page.data,
		)
		utils.write_u32le(
			common.PAGE_TYPE_SIZE,
			get_page_free_ptr_size() / 2,
			get_page_header_size(),
			cur_page.data,
		)
		utils.write_u32le(
			common.PAGE_TYPE_SIZE + (get_page_free_ptr_size() / 2),
			get_page_free_ptr_size() / 2,
			common.PAGE_TOTAL_SIZE,
			cur_page.data,
		)
		// TODO: duplicates prepare_slotted_page logic
		cur_slotted_page = init_slotted_page(cur_page)
		add_heap_id_to_hm_page(pg, cur_slotted_page.metadata.id, hm)
		// append(&hm.slotted_pages_id, cur_slotted_page.metadata.id)
	}

	slot_num := update_page_row(&cur_slotted_page, row_size, user)
	pager.flush_page(pg, cur_page)
	return common.RID{page_id = cur_slotted_page.metadata.id, slot_num = slot_num}
}

insert_into_heap_page_via_id :: proc(
	hm: ^HeapManager,
	pg: ^pager.Pager,
	row_bytes: []u8,
	page_id: u32,
) -> common.RID {
	row_size := u32(len(row_bytes))
	bytes_required := row_size + get_slot_size()
	cur_page := page.Page{}
	cur_slotted_page := Slotted_Page{}

	cur_page, _ = pager.get_page_by_id(pg, page_id)
	cur_slotted_page = init_slotted_page(cur_page)

	if !can_insert_row(cur_slotted_page, bytes_required) {
		panic("Should be able to insert into heap page via id")
	}

	slot_num := update_page_row_bytes(&cur_slotted_page, row_size, row_bytes)
	pager.flush_page(pg, cur_page)
	return common.RID{page_id = cur_slotted_page.metadata.id, slot_num = slot_num}
}


insert_into_heap_page :: proc(hm: ^HeapManager, pg: ^pager.Pager, row_bytes: []u8) -> common.RID {
	row_size := u32(len(row_bytes))
	bytes_required := row_size + get_slot_size()
	cur_page := page.Page{}
	cur_slotted_page := Slotted_Page{}

	p_id := hm.slotted_pages_id[len(hm.slotted_pages_id) - 1]
	cur_page, _ = pager.get_page_by_id(pg, p_id)
	cur_slotted_page = init_slotted_page(cur_page)

	if !can_insert_row(cur_slotted_page, bytes_required) {
		cur_page = pager.get_new_page(pg)
		cur_slotted_page = prepare_slotted_page(cur_page)
		add_heap_id_to_hm_page(pg, cur_slotted_page.metadata.id, hm)
		// append(&hm.slotted_pages_id, cur_slotted_page.metadata.id)
	}

	slot_num := update_page_row_bytes(&cur_slotted_page, row_size, row_bytes)
	pager.flush_page(pg, cur_page)
	return common.RID{page_id = cur_slotted_page.metadata.id, slot_num = slot_num}
}
