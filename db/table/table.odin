// ----- TABLE -----
// Orchestrates heap and B+Tree operations, providing high-level abstraction for data storage.
package table

import "./../../common/"
import "./../../storage/btree/"
import "./../../storage/codec"
import "./../../storage/heap/"
import "./../../storage/page/"
import "./../../storage/pager/"
import "./../../utils/"
import "./../schema/"
import "core:fmt"
import "core:strings"

// ----- TABLE STRUCT -----

Table :: struct {
	id:           u32,
	name:         string,
	heap_root:    u32,
	heap_manager: heap.HeapManager,
	index_root:   u32,
	sc:           schema.Schema,
	bt:           btree.Btree,
}

// ----- SERIALIZATION -----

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
@(private)
_TABLE_HM_PAGE_SIZE :: 4

extract_table_from_buf :: proc(pg: ^pager.Pager, buf: []u8) -> Table {
	tb := Table{}
	offset := u32(0)

	// [0..3] table_id
	tb.id = utils.read_u32le(buf, offset, _TABLE_TABLE_ID_SIZE)
	offset += _TABLE_TABLE_ID_SIZE

	// [4..7] name_len
	tb_name_len := utils.read_u32le(buf, offset, _TABLE_TABLE_NAME_LEN_SIZE)
	offset += _TABLE_TABLE_NAME_LEN_SIZE

	// [8..8+name_len] table_name
	tb.name = strings.clone(string(buf[offset:offset + tb_name_len]))
	offset += tb_name_len

	// [8+name_len..12+name_len] heap_root
	tb.heap_root = utils.read_u32le(buf, offset, _TABLE_HEAP_ROOT_SIZE)
	offset += _TABLE_HEAP_ROOT_SIZE

	// [12+name_len..16+name_len] index_root
	tb.index_root = utils.read_u32le(buf, offset, _TABLE_INDEX_ROOT_SIZE)
	offset += _TABLE_INDEX_ROOT_SIZE

	hm_page := utils.read_u32le(buf, offset, _TABLE_HM_PAGE_SIZE)
	tb.heap_manager = heap.build_heap_manager(pg, hm_page)
	heap.load_heap_id_to_hm_page(pg, tb.heap_root, &tb.heap_manager)
	offset += _TABLE_HM_PAGE_SIZE

	// [16+name_len..20+name_len] schema_page
	// schema page is loaded outside this function if needed
	return tb
}

extract_schema_page_id_from_buf :: proc(buf: []u8) -> u32 {
	tb := Table{}
	offset := u32(0)
	offset += _TABLE_TABLE_ID_SIZE

	tb_name_len := utils.read_u32le(buf, offset, _TABLE_TABLE_NAME_LEN_SIZE)
	offset += _TABLE_TABLE_NAME_LEN_SIZE
	offset += tb_name_len
	offset += _TABLE_HEAP_ROOT_SIZE
	offset += _TABLE_INDEX_ROOT_SIZE
	offset += _TABLE_HM_PAGE_SIZE

	return utils.read_u32le(buf, offset, _TABLE_SCHEMA_ROOT_SIZE)
}

// ----- SCAN -----

scan_generic :: proc(hm: heap.HeapManager, pg: ^pager.Pager, t: ^Table) {
	for page_id in hm.slotted_pages_id {
		cur_page, _ := pager.get_page_by_id(pg, page_id)
		cur_slotted_page := heap.init_slotted_page(cur_page)
		heap.debug_page(cur_slotted_page)
	}
}

// ----- INDEX TRAVERSAL -----

traverse_index_generic :: proc(t: ^Table, pg: ^pager.Pager) {
	on_rid := proc(rid: common.RID) {
		// Just traverse without printing rows directly to match decoupled behavior,
		// or if we need to print, it should be done carefully.
		// For now we pass a no-op as the user just wanted traversal to not error out.
	}
	btree.traverse(pg, &t.bt.root, on_rid)
}
