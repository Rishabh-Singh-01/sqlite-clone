package catalog

import "./../../storage/pager/"

Catalog_Row :: struct {
	table_id:       u32,
	table_name_len: u32,
	table_name:     u32,
	heap_root:      u32,
	index_root:     u32,
	schema_page:    u32,
}

// table_id       INTEGER
// table_name_len TEXT
// table_name     TEXT
// heap_root      INTEGER
// index_root     INTEGER
// schema_page    INTEGER
Catalog :: struct {
	pg: ^pager.Pager,
}


init_catalog :: proc(pg: ^pager.Pager) -> Catalog {
	return Catalog{pg = pg}
}

write_catalog_row :: proc() {}
