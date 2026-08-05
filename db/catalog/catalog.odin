// ----- CATALOG -----
// Manages the internal catalog table that stores metadata for user tables.
/*
 * Catalog Row Binary Layout:
 *
 * ┌──────────┬──────────────┬──────────────────┬───────────┬────────────┬─────────────┐
 * │ table_id │ table_name   │   table_name     │ heap_root │ index_root │ schema_page │
 * │          │    _len      │  (name_len bytes)│           │            │             │
 * │  4 bytes │   4 bytes    │    variable      │  4 bytes  │  4 bytes   │   4 bytes   │
 * └──────────┴──────────────┴──────────────────┴───────────┴────────────┴─────────────┘
 */
package catalog

import "./../../common/"
import "./../../storage/heap/"
import "./../../storage/pager/"
import "./../../utils/"
import "core:fmt"

@(private)
_CATALOG_ROW_TABLE_ID_SIZE :: 4

@(private)
_CATALOG_ROW_TABLE_NAME_LEN_SIZE :: 4

@(private)
_CATALOG_ROW_HEAP_ROOT_SIZE :: 4

@(private)
_CATALOG_ROW_INDEX_ROOT_SIZE :: 4

@(private)
_CATALOG_ROW_SCHEMA_ROOT_SIZE :: 4

@(private)
_CATALOG_ROW_HM_PAGE_SIZE :: 4

// ----- CATALOG METHODS -----

// Catalog_Row represents one row in the internal catalog table (one entry per user table).
Catalog_Row :: struct {
	table_id:       u32,
	table_name_len: u32,
	table_name:     string,
	heap_root:      u32,
	index_root:     u32,
	schema_page:    u32,
	hm_page:        u32,
}

init_catalog_row :: proc(
	id: u32,
	name: string,
	heap_root: u32,
	index_root: u32,
	schema_page: u32,
	hm_page: u32,
) -> Catalog_Row {
	return Catalog_Row {
		table_id = id,
		table_name_len = u32(len(name)),
		table_name = name,
		heap_root = heap_root,
		index_root = index_root,
		schema_page = schema_page,
		hm_page = hm_page,
	}
}

/*
 * Catalog Page is the page which displays all the db catalog rows
 * This page represents all the table that exists in our db
 * It is esentially Slotted Page only, but each row is catalog row
 * Structure:
 */
Catalog :: struct {
	pg: ^pager.Pager,
	hm: ^heap.HeapManager,
}

// ----- MAIN METHODS -----

init_catalog :: proc(pg: ^pager.Pager, hm: ^heap.HeapManager) -> Catalog {
	return Catalog{pg = pg, hm = hm}
}

// ----- ROW LAYOUT HELPERS -----

get_catalog_row_len :: proc {
	get_catalog_row_len_via_cr,
	get_catalog_row_len_from_name_len,
}

@(private)
get_catalog_row_len_via_cr :: proc(cr: Catalog_Row) -> u32 {
	return(
		_CATALOG_ROW_TABLE_ID_SIZE +
		_CATALOG_ROW_TABLE_NAME_LEN_SIZE +
		cr.table_name_len +
		_CATALOG_ROW_HEAP_ROOT_SIZE +
		_CATALOG_ROW_INDEX_ROOT_SIZE +
		_CATALOG_ROW_HM_PAGE_SIZE +
		_CATALOG_ROW_SCHEMA_ROOT_SIZE \
	)
}

@(private)
get_catalog_row_len_from_name_len :: proc(name_len: u32) -> u32 {
	return(
		_CATALOG_ROW_TABLE_ID_SIZE +
		_CATALOG_ROW_TABLE_NAME_LEN_SIZE +
		name_len +
		_CATALOG_ROW_HEAP_ROOT_SIZE +
		_CATALOG_ROW_INDEX_ROOT_SIZE +
		_CATALOG_ROW_HM_PAGE_SIZE +
		_CATALOG_ROW_SCHEMA_ROOT_SIZE \
	)
}

// ----- SERIALIZATION -----

write_catalog_row_to_buf :: proc(cr: Catalog_Row, buf: []u8) {
	offset := u32(0)

	// [0..3] table_id
	utils.write_u32le(offset, _CATALOG_ROW_TABLE_ID_SIZE, cr.table_id, buf)
	offset += _CATALOG_ROW_TABLE_ID_SIZE

	// [4..7] table_name_len
	utils.write_u32le(offset, _CATALOG_ROW_TABLE_NAME_LEN_SIZE, cr.table_name_len, buf)
	offset += _CATALOG_ROW_TABLE_NAME_LEN_SIZE

	// [8..8+name_len] table_name
	copy(buf[offset:], transmute([]u8)cr.table_name)
	offset += cr.table_name_len

	// [8+name_len..12+name_len] heap_root
	utils.write_u32le(offset, _CATALOG_ROW_HEAP_ROOT_SIZE, cr.heap_root, buf)
	offset += _CATALOG_ROW_HEAP_ROOT_SIZE

	// [12+name_len..16+name_len] index_root
	utils.write_u32le(offset, _CATALOG_ROW_INDEX_ROOT_SIZE, cr.index_root, buf)
	offset += _CATALOG_ROW_INDEX_ROOT_SIZE

	// [16+name_len..20+name_len] schema_page
	utils.write_u32le(offset, _CATALOG_ROW_HM_PAGE_SIZE, cr.hm_page, buf)
	offset += _CATALOG_ROW_HM_PAGE_SIZE

	// [20+name_len..24+name_len] schema_page
	utils.write_u32le(offset, _CATALOG_ROW_SCHEMA_ROOT_SIZE, cr.schema_page, buf)
	offset += _CATALOG_ROW_SCHEMA_ROOT_SIZE
}

update_catalog_row_index_page_to_buf :: proc(name_len: u32, buf: []u8, p_id: u32) {
	offset := u32(0)

	// [0..3] table_id
	offset += _CATALOG_ROW_TABLE_ID_SIZE

	// [4..7] table_name_len
	offset += _CATALOG_ROW_TABLE_NAME_LEN_SIZE

	// [8..8+name_len] table_name
	offset += name_len

	// [8+name_len..12+name_len] heap_root
	offset += _CATALOG_ROW_HEAP_ROOT_SIZE

	// [12+name_len..16+name_len] index_root
	utils.write_u32le(offset, _CATALOG_ROW_INDEX_ROOT_SIZE, p_id, buf)
}

// ----- DESERIALIZATION -----

read_catalog_row_from_page :: proc(
	pg: ^pager.Pager,
	rid: common.RID,
	bytes_to_read: u32,
	buf: []u8,
) {
	cur_page, _ := pager.get_page_by_id(pg, rid.page_id)
	slot_id := rid.slot_num
	pos := heap.get_page_header_size() + (slot_id * heap.get_page_free_ptr_size())
	row_offset := utils.read_u32le(cur_page.data, pos, heap.get_page_free_ptr_size() / 2)
	copy(buf[:], cur_page.data[row_offset:row_offset + bytes_to_read])
}
