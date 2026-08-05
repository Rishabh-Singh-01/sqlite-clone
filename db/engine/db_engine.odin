// ----- DATABASE ENGINE -----
// Top-level entry point coordinating table, catalog, and storage interactions.
package engine

import "../../common/"
import "../../db/row/"
import "../../storage/btree/"
import "../../storage/codec/"
import "../../storage/heap/"
import "../../storage/page/"
import "../../storage/pager/"
import "../catalog/"
import "../schema/"
import "../table/"
import "core:fmt"

// ----- CONSTANTS -----

@(private)
_CATALOG_TABLE_ID_FIXED :: 9999

@(private)
_CATALOG_TABLE_NAME_FIXED :: "i_t_catalog"

DB :: struct {
	pg:      pager.Pager,
	header:  catalog.DB_Header,
	catalog: table.Table,
}

// ----- BOOTSTRAP -----

init_database :: proc() -> DB {
	pg := pager.init()
	db_header := catalog.init_db_header(&pg)

	return DB{pg = pg, header = db_header}
}

// ----- TABLE MANAGEMENT -----

@(private)
write_schema_to_new_page :: proc(db: ^DB, sc: schema.Schema) -> page.Page {
	buf_len := codec.get_schema_serialized_len(sc) + schema.SCHEMA_COL_COUNT_LEN_SIZE
	buf := make([]u8, buf_len)
	defer (delete(buf))
	codec.serialize_schema(sc, buf, 0)
	schema_page := schema.create_new_schema_page(&db.pg, buf)
	return schema_page
}

@(private)
write_catalog_row_into_heap_page :: proc(
	db: ^DB,
	t_id: u32,
	t_name: string,
	heap_root: u32,
	index_root: u32,
	schema_page: page.Page,
	hm_page: u32,
) -> common.RID {
	catalog_row := catalog.init_catalog_row(
		t_id,
		t_name,
		heap_root,
		index_root,
		schema_page.metadata.id,
		hm_page,
	)
	catalog_row_len := catalog.get_catalog_row_len(catalog_row)
	buf := make([]u8, catalog_row_len)
	defer (delete(buf))
	catalog.write_catalog_row_to_buf(catalog_row, buf)
	return heap.insert_into_heap_page(&db.catalog.heap_manager, &db.pg, buf)
}

create_table :: proc(db: ^DB, name: string, sc: schema.Schema) {
	val_bt := btree.init_btree(&db.pg)
	schema_page := write_schema_to_new_page(db, sc)
	heap_manager := heap.init_heap_manager(&db.pg)
	val_heap_page := heap.get_new_heap_page(&heap_manager, &db.pg)
	cr_rid := write_catalog_row_into_heap_page(
		db,
		0,
		name,
		val_heap_page.metadata.id,
		val_bt.root.metadata.id,
		schema_page,
		heap_manager.hm_page.metadata.id,
	)
	btree.insert_into_btree(&db.catalog.bt, common.Key_RID_Pair{key = 0, rid = cr_rid}, &db.pg)
}

open_table :: proc(db: ^DB, name: string) -> table.Table {
	// TODO: think about name to id conversion
	rid := btree.get_by_key(&db.pg, &db.catalog.bt.root, 0)
	catalog_row_len := catalog.get_catalog_row_len(u32(len(name)))
	buf := make([]u8, catalog_row_len)
	defer (delete(buf))
	catalog.read_catalog_row_from_page(&db.pg, rid, catalog_row_len, buf)
	tb := table.extract_table_from_buf(&db.pg, buf)
	heap.load_heap_pages_from_hm_page(&db.pg, &tb.heap_manager)
	// heap.add_heap_id_to_hm_page(&db.pg, tb.heap_root, &tb.heap_manager)
	// append(&tb.heap_manager.slotted_pages_id, tb.heap_root)
	tb.bt = btree.get_btree(&db.pg, tb.index_root)
	sc_page_id := table.extract_schema_page_id_from_buf(buf)
	p, _ := pager.get_page_by_id(&db.pg, sc_page_id)
	tb.sc = schema.extract_schema(p)
	return tb
}

bootstrap :: proc(db: ^DB) {
	catalog_tb := table.Table{}
	db_header := catalog.get_db_header(&db.pg)
	catalog_tb.id = _CATALOG_TABLE_ID_FIXED
	catalog_tb.name = _CATALOG_TABLE_NAME_FIXED
	catalog_tb.heap_root = db_header.catalog_heap_root
	catalog_tb.heap_manager = heap.init_heap_manager(&db.pg)
	heap.add_heap_id_to_hm_page(&db.pg, catalog_tb.heap_root, &catalog_tb.heap_manager)
	// append(&catalog_tb.heap_manager.slotted_pages_id, catalog_tb.heap_root)
	catalog_tb.index_root = db_header.catalog_index_root
	catalog_tb.bt = btree.get_btree(&db.pg, db_header.catalog_index_root)
	db.catalog = catalog_tb
}

// ----- DEBUG -----

debug_pages :: proc(db: ^DB) {
	for _, &p in db.pg.buffer_pool {
		p_type := page.get_page_type(p.data)
		switch p_type {
		case page.Page_Type.DB_Header:
			catalog.debug_db_header_page(p)
		case page.Page_Type.Schema:
			schema.debug_page(p)
		case page.Page_Type.Slotted:
			heap.debug_page(p)
		case page.Page_Type.Btree_Internal_Node, page.Page_Type.Btree_Leaf_Node:
			btree.debug_page(&p)
		case page.Page_Type.Heap_Manager:
			heap.debug_hm_page(p)
		case page.Page_Type.Not_Supported:
			panic("Debugging Unsupported Page Type")
		case:
			panic("Debugging Unknown Page Type")
		}
	}
}

// ----- ROW OPERATIONS -----

insert_row :: proc(db: ^DB, t: ^table.Table, r: row.Row) {
	length := codec.get_schema_serialized_len(t.sc)
	buf := make([]u8, length)
	defer (delete(buf))
	codec.serialize_row(r, buf, 0)
	rid := heap.insert_into_heap_page(&t.heap_manager, &db.pg, buf)
	val := row.get_value_num(r, 0)
	btree.insert_into_btree(&t.bt, common.Key_RID_Pair{key = u32(val), rid = rid}, &db.pg)

	// just to flush the table index that might have been updated
	new_rid := btree.get_by_key(&db.pg, &db.catalog.bt.root, 0)
	pp, _ := pager.get_page_by_id(&db.pg, new_rid.page_id)
	sl_pp := heap.init_slotted_page(pp)
	catalog_row_len := catalog.get_catalog_row_len(u32(len(t.name)))
	new_buf := make([]u8, catalog_row_len)
	defer (delete(new_buf))
	catalog.read_catalog_row_from_page(&db.pg, new_rid, catalog_row_len, new_buf)
	catalog.update_catalog_row_index_page_to_buf(u32(len(t.name)), new_buf, t.bt.root.metadata.id)
	heap.update_row_by_slot_id(sl_pp, new_rid.slot_num, new_buf)
	pager.flush_page(&db.pg, pp)
}

get_all :: proc(db: ^DB, t: ^table.Table) {
	for page_id in t.heap_manager.slotted_pages_id {
		cur_page, _ := pager.get_page_by_id(&db.pg, page_id)
		cur_slotted_page := heap.init_slotted_page(cur_page)
		heap.debug_page(cur_slotted_page)
	}
}

get_by_condn :: proc(
	db: ^DB,
	t: ^table.Table,
	idx: u32,
	fn: proc(a_key: u32, e_key: u32) -> bool,
	key_fn: proc(k: u32, key: u32) -> bool,
) {
	rids := btree.get_by_condn_rec(&db.pg, &t.bt.root, idx, fn, key_fn)
	if len(rids) == 0 {
		fmt.println("No idx exists for: ", idx)
		return
	}
	for rid in rids {
		cur_page, _ := pager.get_page_by_id(&db.pg, rid.page_id)
		slotted_page := heap.init_slotted_page(cur_page)
		heap.find_row_by_slot_id(slotted_page, rid.slot_num)
	}
}

get_by_index :: proc(db: ^DB, t: ^table.Table, idx: u32) {
	rid := btree.get_by_key(&db.pg, &t.bt.root, idx)
	if rid.page_id == catalog.DB_HEADER_PAGE_ID {
		fmt.println("No idx exists for: ", idx)
		return
	}
	cur_page, _ := pager.get_page_by_id(&db.pg, rid.page_id)
	slotted_page := heap.init_slotted_page(cur_page)
	heap.find_row_by_slot_id(slotted_page, rid.slot_num)
}
