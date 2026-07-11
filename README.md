# SQLite-Style Database in Odin

A SQLite-inspired embedded database built from scratch in **Odin** to learn database internals, storage engines, indexing, and systems programming.

The goal of this project is **learning**, not production readiness. Every subsystem is implemented incrementally to understand **why** modern databases are designed the way they are rather than simply reproducing their implementations.

---

# Goals

- Learn database internals from first principles
- Build a single-node embedded database
- Store data directly on disk
- Implement page-oriented storage
- Understand storage engines and indexing
- Progressively evolve toward a SQLite-like architecture

---

# Current Progress

## ✅ Phase 0 — Row Storage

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

## ✅ Phase 1 — Page-Based Storage

Refactored storage from an append-only file into fixed-size pages.

Features:

- Fixed-size pages (4 KB)
- Page allocation
- Multiple page support
- Page headers
- Rows stored inside pages
- Page offset calculation
- Page persistence

---

## ✅ Phase 2 — Pager

Introduced a pager abstraction responsible for all disk I/O.

Responsibilities:

- Allocate pages
- Read pages
- Write pages
- Count pages
- Manage page identifiers

The pager is completely generic and has no knowledge of rows, tables, or indexes.

---

## ✅ Phase 3 — Slotted Pages

Implemented slotted pages for efficient storage of variable-length records.

Features:

- Self-describing page header
- Slot directory
- Variable-length row storage
- Stable slot-based record references
- Rows grow from the end of the page
- Slots grow from the beginning of the page
- Free-space tracking

---

## ✅ Phase 4 — Generic Pages & B+Tree Index

Refactored the storage layer to support multiple page types and implemented an on-disk B+Tree.

Features:

### Generic Page Layer

- Generic page abstraction
- Page metadata
- Multiple page types
- Slotted pages
- B+Tree internal pages
- B+Tree leaf pages

### B+Tree

- On-disk B+Tree
- Internal nodes
- Leaf nodes
- Sorted insertion
- Tree traversal
- Leaf splitting
- Internal node splitting
- Root splitting
- Cascading split propagation
- Arbitrary tree growth

Leaf nodes store:

```
Primary Key → RID
```

Internal nodes store:

```
Separator Key → Child Page
```

---

## ✅ Phase 5 — Heap Storage & Table Abstraction

Connected the storage engine into a complete table abstraction.

Features:

### Heap Storage

- Heap file abstraction
- Collection of slotted pages
- Multi-page row storage
- Automatic page allocation
- Record Identifier (RID) generation

### Table

The `Table` acts as the storage engine orchestrator.

Responsibilities:

- Serialize rows
- Insert rows into the heap
- Maintain the primary B+Tree index
- Sequential table scans
- Primary-key lookups

The application no longer interacts directly with:

- Pager
- Pages
- Slotted Pages
- B+Tree

Instead, it interacts only with the `Table` abstraction.

Current capabilities:

- Insert rows
- Sequential scan
- Traverse the primary index
- Lookup rows using the primary index

---

# Current Architecture

```text
Application
      │
      ▼
Table
├── HeapFile
├── B+Tree
└── Codec
      │
      ▼
Pager
      │
      ▼
Disk
```

The heap stores records while the B+Tree stores:

```
Primary Key → RID(Page ID, Slot Number)
```

allowing indexed lookups without coupling the index to physical row storage.

---

# Planned Roadmap

- Persistent database/catalog metadata
- Multiple tables
- CREATE TABLE
- Record deletion
- Free-space reuse
- Page compaction
- Buffer pool / page cache
- Secondary indexes
- SQL parser
- Query planner
- Query execution engine
- Transactions
- Write-Ahead Logging (WAL)
- Basic query optimization

---

# Philosophy

This project intentionally avoids copying SQLite's implementation.

Instead, every subsystem is designed from first principles to understand:

- Why pages exist
- Why pagers exist
- Why slotted pages exist
- Why heap files exist
- Why B+Trees are used
- Why record identifiers (RIDs) exist
- How indexes reference table records
- How storage engines are architected
- How databases manage persistent data

The focus is on developing intuition about database internals and understanding the trade-offs behind real systems such as SQLite and PostgreSQL rather than reproducing their source code.
