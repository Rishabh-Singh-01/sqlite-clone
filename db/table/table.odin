package table

import "./../../common/"
import "./../../storage/btree/"
import "./../../storage/codec"
import "./../../storage/heap/"
import "./../../storage/page"
import "./../../storage/pager"
import "./../../utils/"

Table :: struct {
	pg: pager.Pager,
	hm: heap.HeapManager,
	bt: btree.Btree,
}

init :: proc() -> Table {
	pg := pager.init()
	hm := heap.init_heap_manager()
	bt := btree.init_btree(&pg)
	return {pg = pg, hm = hm, bt = bt}
}

insert_row :: proc(t: ^Table, user: codec.User) {
	rid := heap.insert(&t.hm, &t.pg, user)
	btree.insert_into_btree(&t.bt, btree.Key_RID_Pair{key = user.id, rid = rid}, &t.pg)
}

scan :: proc(t: ^Table) {
	for page_id in t.hm.slotted_pages_id {
		cur_page, _ := pager.get_page_by_id(&t.pg, page_id)
		cur_slotted_page := heap.init_slotted_page(cur_page)
		heap.debug_page(cur_slotted_page)
	}
}

traverse_index :: proc(t: ^Table) {
	btree.traverse(&t.pg, &t.bt.root)
}

get_by_index :: proc(t: ^Table, idx: u32) {
	rid := btree.get_by_key(&t.pg, &t.bt.root, idx)
	cur_page, _ := pager.get_page_by_id(&t.pg, rid.page_id)
	slotted_page := heap.init_slotted_page(cur_page)
	heap.find_row_by_slot_id(slotted_page, rid.slot_num)
}

destroy :: proc(t: ^Table) {
	pager.destroy(&t.pg)
}
