package catalog

import "./../../common/"
import "./../../storage/codec/"
import "./../../storage/page/"
import "./../../storage/pager/"

@(private)
_DB_VERSION_SIZE :: 4

@(private)
_CATALOG_HEAP_ROOT_ID_SIZE :: 4

@(private)
_CATALOG_INDEX_ROOT_ID_SIZE :: 4

@(private)
_DB_HEADER_PAGE_ID_FIXED :: 0

/*
 * DB_Header is the page which displays all the db information 
 * Structure:
 * header (contains only page type)
 * db version (contains only version)
 * catalog heap root (contains only catalog heap root page id)
 * catalog index root (contains only catalog index root page id)
 */
DB_Header :: struct {
	pg:                 ^pager.Pager,
	db_version:         u32,
	catalog_heap_root:  u32,
	catalog_index_root: u32,
}

// ----- SIZES AND OFFSETS CALCULATIONS ----- //

@(private)
get_page_header_size :: proc() -> u32 {
	return common.get_page_type_size()
}

@(private)
get_db_version_start_offset :: proc() -> u32 {
	return get_page_header_size()
}

@(private)
get_catalog_heap_root_start_offset :: proc() -> u32 {
	return get_page_header_size() + _DB_VERSION_SIZE
}

@(private)
get_catalog_index_root_start_offset :: proc() -> u32 {
	return get_catalog_heap_root_start_offset() + _CATALOG_HEAP_ROOT_ID_SIZE
}

// ----- WRITE OR EXTRACTION IN DB HEADER  ----- //

@(private)
write_page_header :: proc(p: ^page.Page) {
	page.mark_page_with_type(p, page.Page_Type.DB_Header)
}

@(private)
extract_db_version :: proc(p: page.Page) -> u32 {
	return codec.convert_buf_into_u32le(p.data, get_db_version_start_offset(), _DB_VERSION_SIZE)
}

@(private)
write_db_version :: proc(p: ^page.Page) {
	codec.convert_u32le_into_buf(
		get_db_version_start_offset(),
		_DB_VERSION_SIZE,
		common.DB_VERSION,
		p.data,
	)
}

@(private)
extract_catalog_heap_root :: proc(p: page.Page) -> u32 {
	return codec.convert_buf_into_u32le(
		p.data,
		get_catalog_heap_root_start_offset(),
		_CATALOG_HEAP_ROOT_ID_SIZE,
	)
}

@(private)
write_catalog_heap_root :: proc(p: ^page.Page, id: u32) {
	codec.convert_u32le_into_buf(
		get_catalog_heap_root_start_offset(),
		_CATALOG_HEAP_ROOT_ID_SIZE,
		id,
		p.data,
	)
}

@(private)
extract_catalog_index_root :: proc(p: page.Page) -> u32 {
	return codec.convert_buf_into_u32le(
		p.data,
		get_catalog_index_root_start_offset(),
		_CATALOG_INDEX_ROOT_ID_SIZE,
	)
}

@(private)
write_catalog_index_root :: proc(p: ^page.Page, id: u32) {
	codec.convert_u32le_into_buf(
		get_catalog_index_root_start_offset(),
		_CATALOG_INDEX_ROOT_ID_SIZE,
		id,
		p.data,
	)
}

// ----- MAIN METHODS  ----- //

init_db_header :: proc(pg: ^pager.Pager) -> DB_Header {
	db_page, err := pager.get_page_by_id(pg, _DB_HEADER_PAGE_ID_FIXED)
	if err != nil {
		db_page = pager.get_new_page(pg)
		write_page_header(&db_page)
		write_db_version(&db_page)
		write_catalog_heap_root(&db_page, 0)
		write_catalog_index_root(&db_page, 0)
		pager.flush_page(pg, db_page)
	}

	return DB_Header {
		pg = pg,
		db_version = extract_db_version(db_page),
		catalog_heap_root = extract_catalog_heap_root(db_page),
		catalog_index_root = extract_catalog_heap_root(db_page),
	}
}
