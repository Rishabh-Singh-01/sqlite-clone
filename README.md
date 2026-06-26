# SQLite-Style Database in Odin

A SQLite-inspired embedded database built from scratch in **Odin** to learn database internals, storage engines, query execution, and systems programming.

The goal of this project is **learning**, not production readiness. Every subsystem is implemented incrementally to understand _why_ modern databases are designed the way they are.

## Goals

- Learn database internals from first principles
- Build a single-node embedded database
- Store data directly on disk
- Implement page-based storage
- Progressively evolve toward a SQLite-like architecture

## Current Progress

### ✅ Phase 0 — Row Storage

Implemented a simple binary row format.

Features:

- Binary serialization/deserialization
- Persistent storage in a `.bin` file
- Insert rows
- Read all rows
- Sequential full table scan
- Find row by ID
- Count rows

---

### ✅ Phase 1 — Page-Based Storage (Completed)

Refactoring storage from an append-only file into fixed-size pages.

Current design:

- Fixed-size pages (4 KB)
- Page header containing metadata (currently `used_bytes`)
- Pager responsible for:
  - Reading pages from disk
  - Writing pages back to disk
  - Managing page allocation
- Page acts as a lightweight view over the pager's buffer
- Rows are serialized into page free space

## Planned Roadmap

- Multiple page support
- Page allocation
- Page cache / buffer pool
- Table abstraction
- Slotted pages
- B-Tree storage
- SQL parser
- Query execution engine
- Transactions
- Write-Ahead Logging (WAL)
- Basic query optimization

## Project Structure

```text
db/
└── storage/
    └── pager/
        ├── pager.odin
        ├── page.odin
        └── page_header.odin
```

More modules will be introduced as the database evolves.

## Philosophy

This project intentionally avoids copying SQLite's implementation.

Instead, every subsystem is designed from scratch to understand:

- Why pages exist
- Why B-Trees are used
- How rows are stored
- How databases interact with disk
- How storage engines are architected

The focus is on developing intuition and understanding the trade-offs behind real database systems.
