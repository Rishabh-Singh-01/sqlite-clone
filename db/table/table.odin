package table

import "./../../common/"
import "./../../storage/btree/"
import "./../../storage/codec"
import "./../../storage/heap/"
import "./../../storage/page"
import "./../../storage/pager"
import "./../../utils/"
import "./../schema/"
import "core:fmt"
import "core:strings"

Table :: struct {
	pg: pager.Pager,
	hm: heap.HeapManager,
	bt: btree.Btree,
}

@(private)
_TABLE_TABLE_ID_SIZE :: 4

@(private)
_TABLE_TABLE_NAME_LEN_SIZE :: 4

@(private)
_TABLE_HEAP_ROOT_SIZE :: 4

@(private)
_TABLE_INDEX_ROOT_SIZE :: 4

@(private)
_TABLE_SCHEMA_ROOT_SIZE :: 4

Table_Generic :: struct {
	id:           u32,
	name:         string,
	heap_root:    u32,
	heap_manager: heap.HeapManager,
	index_root:   u32,
	sc:           schema.Schema,
	bt:           btree.Btree,
}

init_table :: proc(
	pg: ^pager.Pager,
	id: u32,
	name: string,
	val_heap_root: u32,
	schema: schema.Schema,
) -> Table_Generic {
	bt := btree.init_btree(pg)
	return Table_Generic {
		id = id,
		name = name,
		heap_root = val_heap_root,
		index_root = bt.root.metadata.id,
		sc = schema,
		bt = bt,
	}
}

init :: proc() -> Table {
	pg := pager.init()
	hm := heap.init_heap_manager()
	bt := btree.init_btree(&pg)
	return {pg = pg, hm = hm, bt = bt}
}


extract_table_from_buf :: proc(buf: []u8) -> Table_Generic {
	tb := Table_Generic{}
	offset := u32(0)
	tb.id = utils.convert_buf_into_u32le(buf, offset, _TABLE_TABLE_ID_SIZE)
	offset += _TABLE_TABLE_ID_SIZE
	tb_name_len := utils.convert_buf_into_u32le(buf, offset, _TABLE_TABLE_NAME_LEN_SIZE)
	offset += _TABLE_TABLE_NAME_LEN_SIZE
	tb.name = strings.clone(string(buf[offset:offset + tb_name_len]))
	offset += tb_name_len
	tb.heap_root = utils.convert_buf_into_u32le(buf, offset, _TABLE_HEAP_ROOT_SIZE)
	offset += _TABLE_HEAP_ROOT_SIZE
	tb.index_root = utils.convert_buf_into_u32le(buf, offset, _TABLE_INDEX_ROOT_SIZE)
	offset += _TABLE_INDEX_ROOT_SIZE
	sc_page_id := utils.convert_buf_into_u32le(buf, offset, _TABLE_SCHEMA_ROOT_SIZE)
	offset += _TABLE_SCHEMA_ROOT_SIZE
	return tb
}

extract_schema_page_id_from_buf :: proc(buf: []u8) -> u32 {
	tb := Table_Generic{}
	offset := u32(0)
	offset += _TABLE_TABLE_ID_SIZE
	tb_name_len := utils.convert_buf_into_u32le(buf, offset, _TABLE_TABLE_NAME_LEN_SIZE)
	offset += _TABLE_TABLE_NAME_LEN_SIZE
	offset += tb_name_len
	offset += _TABLE_HEAP_ROOT_SIZE
	offset += _TABLE_INDEX_ROOT_SIZE
	return utils.convert_buf_into_u32le(buf, offset, _TABLE_SCHEMA_ROOT_SIZE)
}

insert_row :: proc(t: ^Table, user: codec.User) {
	rid := heap.insert(&t.hm, &t.pg, user)
	btree.insert_into_btree(&t.bt, common.Key_RID_Pair{key = user.id, rid = rid}, &t.pg)
}

scan_generic :: proc(hm: heap.HeapManager, pg: ^pager.Pager, t: ^Table_Generic) {
	for page_id in hm.slotted_pages_id {
		cur_page, _ := pager.get_page_by_id(pg, page_id)
		cur_slotted_page := heap.init_slotted_page(cur_page)
		heap.debug_page(cur_slotted_page)
	}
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

traverse_index_generic :: proc(t: ^Table_Generic, pg: ^pager.Pager) {
	btree.traverse(pg, &t.bt.root)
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
