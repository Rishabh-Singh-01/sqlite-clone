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

// ----- CATALOG METHODS  ----- //

Catalog_Row :: struct {
	table_id:       u32,
	table_name_len: u32,
	table_name:     string,
	heap_root:      u32,
	index_root:     u32,
	schema_page:    u32,
}

init_catalog_row :: proc(
	id: u32,
	name: string,
	heap_root: u32,
	index_root: u32,
	schema_page: u32,
) -> Catalog_Row {
	return Catalog_Row {
		table_id = id,
		table_name_len = u32(len(name)),
		table_name = name,
		heap_root = heap_root,
		index_root = index_root,
		schema_page = schema_page,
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

Catalog_Table :: struct {}

// ----- MAIN METHODS  ----- //

init_catalog :: proc(pg: ^pager.Pager, hm: ^heap.HeapManager) -> Catalog {
	return Catalog{pg = pg, hm = hm}
}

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
		_CATALOG_ROW_SCHEMA_ROOT_SIZE \
	)
}

write_catalog_row_to_buf :: proc(cr: Catalog_Row, buf: []u8) {
	offset := u32(0)
	utils.convert_u32le_into_buf(offset, _CATALOG_ROW_TABLE_ID_SIZE, cr.table_id, buf)
	offset += _CATALOG_ROW_TABLE_ID_SIZE
	utils.convert_u32le_into_buf(offset, _CATALOG_ROW_TABLE_NAME_LEN_SIZE, cr.table_name_len, buf)
	offset += _CATALOG_ROW_TABLE_NAME_LEN_SIZE
	copy(buf[offset:], transmute([]u8)cr.table_name)
	offset += cr.table_name_len
	utils.convert_u32le_into_buf(offset, _CATALOG_ROW_HEAP_ROOT_SIZE, cr.heap_root, buf)
	offset += _CATALOG_ROW_HEAP_ROOT_SIZE
	utils.convert_u32le_into_buf(offset, _CATALOG_ROW_INDEX_ROOT_SIZE, cr.index_root, buf)
	offset += _CATALOG_ROW_INDEX_ROOT_SIZE
	utils.convert_u32le_into_buf(offset, _CATALOG_ROW_SCHEMA_ROOT_SIZE, cr.schema_page, buf)
	offset += _CATALOG_ROW_SCHEMA_ROOT_SIZE
}

read_catalog_row_into_buf :: proc(
	pg: ^pager.Pager,
	rid: common.RID,
	bytes_to_read: u32,
	buf: []u8,
) {
	cur_page, _ := pager.get_page_by_id(pg, rid.page_id)
	slot_id := rid.slot_num
	pos := heap.get_page_header_size() + (slot_id * heap.get_page_free_ptr_size())
	row_offset := utils.convert_buf_into_u32le(
		cur_page.data,
		pos,
		heap.get_page_free_ptr_size() / 2,
	)
	copy(buf[:], cur_page.data[row_offset:row_offset + bytes_to_read])
}
