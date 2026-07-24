package heap

import "./../../common/"
import "./../../utils"
import "./../codec/"
import "./../page/"
import "./../pager/"
import "core:fmt"

HeapManager :: struct {
	// TODO: currently its in memory, later make it persist
	slotted_pages_id: [dynamic]u32,
}

init_heap_manager :: proc() -> HeapManager {
	return HeapManager{}
}

get_new_heap_page :: proc(hm: ^HeapManager, pg: ^pager.Pager) -> Slotted_Page {
	cur_page := pager.get_new_page(pg)
	cur_slotted_page := prepare_slotted_page(cur_page)
	append(&hm.slotted_pages_id, cur_slotted_page.metadata.id)
	pager.flush_page(pg, cur_page)
	return cur_slotted_page
}

insert :: proc(hm: ^HeapManager, pg: ^pager.Pager, user: codec.User) -> common.RID {
	row_size := u32(codec.get_serialized_size(user))
	bytes_required := row_size + get_slot_size()
	// cur_page, err := pager.get_last_page(pg)
	cur_page := page.Page{}
	cur_slotted_page := Slotted_Page{}

	if len(hm.slotted_pages_id) == 0 {
		cur_page = pager.get_new_page(pg)
		cur_slotted_page = prepare_slotted_page(cur_page)
		append(&hm.slotted_pages_id, cur_slotted_page.metadata.id)
	} else {
		cur_page, _ = pager.get_page_by_id(pg, hm.slotted_pages_id[len(hm.slotted_pages_id) - 1])
	}
	cur_slotted_page = init_slotted_page(cur_page)

	if !can_insert_row(cur_slotted_page, bytes_required) {
		cur_page = pager.get_new_page(pg)
		utils.convert_u32le_into_buf(
			0,
			common.get_page_type_size(),
			page.get_page_type_num(page.Page_Type.Slotted),
			cur_page.data,
		)
		utils.convert_u32le_into_buf(
			common.get_page_type_size(),
			get_page_free_ptr_size() / 2,
			get_page_header_size(),
			cur_page.data,
		)
		utils.convert_u32le_into_buf(
			common.get_page_type_size() + (get_page_free_ptr_size() / 2),
			get_page_free_ptr_size() / 2,
			common.get_page_total_size(),
			cur_page.data,
		)
		cur_slotted_page = init_slotted_page(cur_page)
		append(&hm.slotted_pages_id, cur_slotted_page.metadata.id)
	}

	slot_num := update_page_row(&cur_slotted_page, row_size, user)
	pager.flush_page(pg, cur_page)
	return common.RID{page_id = cur_slotted_page.metadata.id, slot_num = slot_num}
}

insert_into_heap_page_via_id :: proc(
	hm: ^HeapManager,
	pg: ^pager.Pager,
	row_bytes: []u8,
	p_id: u32,
) -> common.RID {
	row_size := u32(len(row_bytes))
	bytes_required := row_size + get_slot_size()
	cur_page := page.Page{}
	cur_slotted_page := Slotted_Page{}

	cur_page, _ = pager.get_page_by_id(pg, p_id)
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
		append(&hm.slotted_pages_id, cur_slotted_page.metadata.id)
	}

	slot_num := update_page_row_bytes(&cur_slotted_page, row_size, row_bytes)
	pager.flush_page(pg, cur_page)
	return common.RID{page_id = cur_slotted_page.metadata.id, slot_num = slot_num}
}
