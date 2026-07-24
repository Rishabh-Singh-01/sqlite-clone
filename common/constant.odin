package common

@(private)
PAGE_TYPE_SIZE :: 4

get_page_type_size :: proc() -> u32 {
	return PAGE_TYPE_SIZE
}

@(private)
PAGE_TOTAL_SIZE :: 256

get_page_total_size :: proc() -> u32 {
	return PAGE_TOTAL_SIZE
}

@(private)
DB_FILE :: "bin/test.bin"

get_db_file :: proc() -> string {
	return DB_FILE
}

DB_VERSION :: 0
