package engine

import "../../storage/btree/"
import "../../storage/heap/"
import "../../storage/page/"
import "../../storage/pager/"
import "../catalog/"
import "../schema/"
import "./../../storage/codec/"
import "core:fmt"

DB :: struct {
	pg:     pager.Pager,
	hm:     heap.HeapManager,
	header: catalog.DB_Header,
}

init_database :: proc() -> DB {
	pg := pager.init()
	hm := heap.init_heap_manager()
	db_header := catalog.init_db_header(&pg, &hm)

	return DB{pg = pg, header = db_header}
}

@(private)
write_schema_to_new_page :: proc(db: ^DB, sc: schema.Schema) -> page.Page {
	buf_len := codec.get_serialize_row_len(sc)
	buf := make([]u8, buf_len)
	defer (delete(buf))
	codec.serialize_row(sc, buf, 0)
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
) {
	catalog_row := catalog.init_catalog_row(
		t_id,
		t_name,
		heap_root,
		index_root,
		schema_page.metadata.id,
	)
	catalog_row_len := catalog.get_catalog_row_len(catalog_row)
	buf := make([]u8, catalog_row_len)
	defer (delete(buf))
	catalog.write_catalog_row_to_buf(catalog_row, buf)
	heap.insert_into_heap_page_via_id(&db.hm, &db.pg, buf, db.header.catalog_heap_root)
}

create_table :: proc(db: ^DB, name: string) {
	user_schema := schema.Schema {
		column_counts = 2,
		columns       = []schema.Schema_Column {
			{type = schema.Schema_Column_Type.Int, name_len = 2, name = "id"},
			{type = schema.Schema_Column_Type.Text, name_len = 4, name = "name"},
		},
	}

	heap_page := heap.get_new_heap_page(&db.hm, &db.pg)
	bt := btree.init_btree(&db.pg)
	schema_page := write_schema_to_new_page(db, user_schema)
	write_catalog_row_into_heap_page(
		db,
		0,
		name,
		heap_page.metadata.id,
		bt.root.metadata.id,
		schema_page,
	)
}

open_table :: proc(db: ^DB, name: string) {
	db_header := catalog.get_db_header(&db.pg)
	fmt.println(db_header)
}
