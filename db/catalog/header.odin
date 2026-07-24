// ----- DB HEADER -----
/*
 * DB Header Page Binary Layout (Page 0):
 *
 * ┌─────────────┬────────────┬───────────────────┬──────────────────────┐
 * │  page_type  │ db_version │ catalog_heap_root │ catalog_index_root   │
 * │   4 bytes   │  4 bytes   │      4 bytes      │       4 bytes        │
 * └─────────────┴────────────┴───────────────────┴──────────────────────┘
 */
package catalog

import "./../../common/"
import "./../../storage/btree/"
import "./../../storage/heap/"
import "./../../storage/page/"
import "./../../storage/pager/"
import "./../../utils/"
import "core:fmt"

@(private)
_DB_VERSION_SIZE :: 4

@(private)
_CATALOG_HEAP_ROOT_ID_SIZE :: 4

@(private)
_CATALOG_INDEX_ROOT_ID_SIZE :: 4

// Page 0 is always reserved for the database header.
DB_HEADER_PAGE_ID :: 0

/*
 * DB_Header is the page which displays all the db information 
 * Structure:
 * header (contains only page type)
 * db version (contains only version)
 * catalog heap root (contains only catalog slotted page id)
 * catalog index root (contains only catalog btree index page id)
 */
DB_Header :: struct {
	pg:                 ^pager.Pager,
	db_version:         u32,
	catalog_heap_root:  u32,
	catalog_index_root: u32,
}

// ----- OFFSETS -----

@(private)
get_page_header_size :: proc() -> u32 {
	return common.PAGE_TYPE_SIZE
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

// ----- WRITE -----

@(private)
write_page_header :: proc(p: ^page.Page) {
	page.mark_page_with_type(p, page.Page_Type.DB_Header)
}

// ----- READ -----

@(private)
extract_db_version :: proc(p: page.Page) -> u32 {
	return utils.read_u32le(p.data, get_db_version_start_offset(), _DB_VERSION_SIZE)
}

@(private)
write_db_version :: proc(p: ^page.Page) {
	utils.write_u32le(
		get_db_version_start_offset(),
		_DB_VERSION_SIZE,
		common.DB_VERSION,
		p.data,
	)
}

@(private)
extract_catalog_heap_root :: proc(p: page.Page) -> u32 {
	return utils.read_u32le(
		p.data,
		get_catalog_heap_root_start_offset(),
		_CATALOG_HEAP_ROOT_ID_SIZE,
	)
}

@(private)
write_catalog_heap_root :: proc(p: ^page.Page, id: u32) {
	utils.write_u32le(
		get_catalog_heap_root_start_offset(),
		_CATALOG_HEAP_ROOT_ID_SIZE,
		id,
		p.data,
	)
}

@(private)
extract_catalog_index_root :: proc(p: page.Page) -> u32 {
	return utils.read_u32le(
		p.data,
		get_catalog_index_root_start_offset(),
		_CATALOG_INDEX_ROOT_ID_SIZE,
	)
}

@(private)
write_catalog_index_root :: proc(p: ^page.Page, id: u32) {
	utils.write_u32le(
		get_catalog_index_root_start_offset(),
		_CATALOG_INDEX_ROOT_ID_SIZE,
		id,
		p.data,
	)
}

// ----- INIT / LOAD -----

init_db_header :: proc(pg: ^pager.Pager, hm: ^heap.HeapManager) -> DB_Header {
	db_header_page := pager.get_new_page(pg)
	write_page_header(&db_header_page)
	write_db_version(&db_header_page)
	catalog_heap_root := heap.get_new_heap_page(hm, pg)
	write_catalog_heap_root(&db_header_page, catalog_heap_root.metadata.id)
	// catalog_index_root := pager.get_new_page(pg)
	bt := btree.init_btree(pg)
	write_catalog_index_root(&db_header_page, bt.root.metadata.id)
	pager.flush_page(pg, db_header_page)

	return DB_Header {
		pg = pg,
		db_version = extract_db_version(db_header_page),
		catalog_heap_root = extract_catalog_heap_root(db_header_page),
		catalog_index_root = extract_catalog_index_root(db_header_page),
	}
}

get_db_header :: proc(pg: ^pager.Pager) -> DB_Header {
	db_header_page, _ := pager.get_page_by_id(pg, DB_HEADER_PAGE_ID)
	return DB_Header {
		pg = pg,
		db_version = extract_db_version(db_header_page),
		catalog_heap_root = extract_catalog_heap_root(db_header_page),
		catalog_index_root = extract_catalog_index_root(db_header_page),
	}
}

// ----- DEBUG -----

debug_db_header_page :: proc(p: page.Page) {
	db_version := extract_db_version(p)
	catalog_heap_root := extract_catalog_heap_root(p)
	catalog_index_root := extract_catalog_index_root(p)
	fmt.printfln("======= DB Header Page (Id: %d) =======", p.metadata.id)
	fmt.printfln("DB Version : %d", db_version)
	fmt.printfln("Catalog Heap Root : %d", catalog_heap_root)
	fmt.printfln("Catalog Index Root : %d", catalog_index_root)
}
