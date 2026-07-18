package catalog

import "./../../storage/heap/"
import "./../../storage/pager/"
import "./../../utils/"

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

// ----- MAIN METHODS  ----- //

init_catalog :: proc(pg: ^pager.Pager, hm: ^heap.HeapManager) -> Catalog {
	return Catalog{pg = pg, hm = hm}
}

get_catalog_row_len :: proc(cr: Catalog_Row) -> u32 {
	return(
		_CATALOG_ROW_TABLE_ID_SIZE +
		_CATALOG_ROW_TABLE_NAME_LEN_SIZE +
		cr.table_name_len +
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
