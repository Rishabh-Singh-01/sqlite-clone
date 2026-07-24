// ----- SCHEMA PAGE -----
/*
 * Schema Page Binary Layout:
 *
 * ┌─────────────┬──────────────┬────────────────────────────────────────┐
 * │  page_type  │ column_count │  Column 0  │  Column 1  │  ...         │
 * │   4 bytes   │   4 bytes    │  variable  │  variable  │              │
 * └─────────────┴──────────────┴────────────────────────────────────────┘
 *
 * Each Column:
 *   [0..3]          col_type    (u32)  — 0 = Int, 1 = Text
 *   [4..7]          name_len    (u32)
 *   [8..8+name_len] name        (utf-8 bytes)
 */
package schema

import "../../storage/page/"
import "../../storage/pager/"
import "./../../common/"
import "./../../utils/"
import "core:fmt"

// NOTE: This gets the schema page header size, not to be confused with the heap page header.
@(private)
get_page_header_size :: proc() -> u32 {
	return common.PAGE_TYPE_SIZE + SCHEMA_COL_COUNT_LEN_SIZE
}

// ----- CREATION -----

create_new_schema_page :: proc(pg: ^pager.Pager, buf: []u8) -> page.Page {
	p := pager.get_new_page(pg)
	page.mark_page_with_type(&p, page.Page_Type.Schema)
	copy(p.data[common.PAGE_TYPE_SIZE:], buf[:])
	pager.flush_page(pg, p)
	return p
}

// ----- DEBUG -----

debug_page :: proc(p: page.Page) {
	total_cols := utils.read_u32le(
		p.data,
		common.PAGE_TYPE_SIZE,
		SCHEMA_COL_COUNT_LEN_SIZE,
	)
	fmt.printfln("======= Schema Page (Id: %d) =======", p.metadata.id)
	fmt.printfln("Total Columns: %d", total_cols)

	offset := get_page_header_size()
	for idx in 0 ..< total_cols {
		off_col_type_start := offset
		off_col_name_len_start := off_col_type_start + SCHEMA_COL_TYPE_LEN_SIZE
		off_col_name_start := off_col_name_len_start + SCHEMA_COL_NAME_LEN_SIZE

		col_type := utils.read_u32le(
			p.data,
			off_col_type_start,
			SCHEMA_COL_COUNT_LEN_SIZE,
		)
		col_name_len := utils.read_u32le(
			p.data,
			off_col_name_len_start,
			SCHEMA_COL_NAME_LEN_SIZE,
		)
		offset = off_col_name_start + col_name_len
		fmt.printfln(
			"Column (%d) => Type: %d, Name:  %s",
			idx,
			col_type,
			p.data[off_col_name_start:offset],
		)
	}
}


// ----- DESERIALIZATION -----

extract_schema :: proc(p: page.Page) -> Schema {
	column_counts := utils.read_u32le(
		p.data,
		common.PAGE_TYPE_SIZE,
		SCHEMA_COL_COUNT_LEN_SIZE,
	)
	sc := Schema {
		column_counts = column_counts,
		columns       = make([]Schema_Column, column_counts),
	}

	offset := get_page_header_size()
	for idx in 0 ..< sc.column_counts {
		sc_col := Schema_Column{}
		off_col_type_start := offset
		off_col_name_len_start := off_col_type_start + SCHEMA_COL_TYPE_LEN_SIZE
		off_col_name_start := off_col_name_len_start + SCHEMA_COL_NAME_LEN_SIZE

		col_type_num := utils.read_u32le(
			p.data,
			off_col_type_start,
			SCHEMA_COL_COUNT_LEN_SIZE,
		)
		col_type := get_schema_column_type_from_num(col_type_num)
		sc_col.type = col_type
		col_name_len := utils.read_u32le(
			p.data,
			off_col_name_len_start,
			SCHEMA_COL_NAME_LEN_SIZE,
		)
		sc_col.name_len = col_name_len
		offset = off_col_name_start + col_name_len
		sc_col.name = string(p.data[off_col_name_start:offset])
		sc.columns[idx] = sc_col
	}

	return sc
}
