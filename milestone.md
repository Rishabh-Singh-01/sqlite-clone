milestones ideas:

---

implmenting btree (till now 5th july) [OPEN]

- most hardest till
- why its required, esentially to cut searching time and since it could read from disk, use binary serach tree metaphor to search quickly through a sorted tree and then ease into what btree and they are similar to bst for disk but on steriods as we now have the option to tweak them into having even less height makeing it o(height) better
- tell what is btree
- current intenral node and leaf node diagram
- traversal (pretty easy use dfs)
- insertion
- now this is tricky, especially the overflow situation
- currently we are just walking through the btree (2 dpeths only) and inserting in the leaf node
- if the leaf node overflow, we check if the parent is existing (as we are passing it during the downward traversal) and if it exists we append on that, if not, we create it and then append
- question is what would happen if the internal node is overflowed as well, easy to say just do the same but now instead of passing the parent, we have to pass the grandparent, well one more thing to rememeber
- also another question, what would happen if the grandparent also overflow, simialr thing we have to provide and work with great grandparent
- this essentailly menas we are trying to rmeember our downaward traversal path and ths path is being required during the split
- this means our current approcah fall short for this grandparent split, and since we now need to kwno the path we traversed, we are need of "stack" to rememebr the path
- once we have the stack traversal path rememerbed, we could easily just pop the path and get the desried splitting cascade
- so much work to do now

---

Cascading B+ Tree Splits (10th July) [OPEN]

By far the hardest milestone so far.

Implementing a single leaf split was relatively straightforward. The real challenge began when an internal node also overflowed after receiving a promoted key, causing splits to cascade all the way toward the root.

Why this phase exists

A B+ Tree must always remain balanced. Whenever a node overflows, it is split into two nodes and a separator key is promoted to its parent. If the parent also overflows, the same process repeats until either a parent has room or the root splits, creating a new root and increasing the tree height.

Key concepts learned
Insertion is two separate phases:
Descend the tree to locate the target leaf.
Walk back up repairing any splits.
Remembering only the parent is insufficient. A stack is required to record the traversal path so split propagation can move back up the tree.
Every split returns the same logical result:
Promotion Key
Left Page ID
Right Page ID

This "split message" is propagated upward until no further splits are needed.

Internal node splitting

Unlike leaf nodes, the promoted key is removed from both internal nodes and exists only in the parent.

The split algorithm became:

Read the current node into temporary key/page arrays.
Insert the incoming promoted key and new child pointer.
Find the middle key.
Rewrite the left node.
Create and write the right node.
Return a new promotion to the parent.
Biggest realization

The difficult part wasn't splitting a node—it was designing a clean propagation algorithm. Once the implementation was reframed as repeatedly passing a small (promotion key, left page, right page) message upward using a stack, the entire insertion algorithm became much simpler.

Milestone completed when
✅ Leaf splits correctly.
✅ Internal node splits correctly.
✅ Cascading splits propagate to arbitrary heights.
✅ Root splits create a new root.
✅ Tree remains balanced after every insertion.
✅ All modified pages are persisted correctly.
✅ Remember it was easier to work with iteration rather than recursion (though it is also doable in recursion but still, or maybe i am just dumb boi).

---

## Milestone — Heap Storage & Table Abstraction (OPEN)

### Objective

Integrate the pager, heap storage, and B+Tree into a cohesive storage engine behind a single `Table` abstraction.

## Milestones

### ✅ Heap Storage

- Heap file abstraction managing a collection of slotted pages.
- Automatic allocation of new heap pages when existing pages become full.
- Multi-page row storage.
- Record Identifier (RID) generation using `(Page ID, Slot Number)`.

### ✅ Table Abstraction

- Introduced a `Table` as the primary interface for data operations.
- The application no longer interacts directly with:
  - Pager
  - Slotted Pages
  - B+Tree

- `Table` orchestrates all storage operations.

### ✅ Insert Path

A complete insert now performs:

```text
Serialize Row
        │
        ▼
Heap Insert
        │
        ▼
RID Generation
        │
        ▼
Primary B+Tree Insert
```

ensuring that every inserted row is immediately indexed.

### ✅ Primary-Key Lookup

Primary-key lookups now execute through the storage engine:

```text
Primary Key
      │
      ▼
B+Tree Search
      │
      ▼
RID
      │
      ▼
Heap Lookup
      │
      ▼
Deserialize Row
```

No full table scan is required.

### ✅ Sequential Scan

Implemented sequential scans across the heap independent of the primary index.

### ✅ Storage Separation

Established clear responsibilities between components:

| Component   | Responsibility                       |
| ----------- | ------------------------------------ |
| Table       | Coordinates storage operations       |
| HeapFile    | Manages table data pages             |
| SlottedPage | Manages records within a single page |
| B+Tree      | Maintains primary-key index          |
| Pager       | Reads/writes fixed-size pages        |
| Page        | Raw fixed-size storage block         |

### ✅ Integration Testing

Verified end-to-end operation by:

- Inserting 1000+ rows.
- Automatic heap page allocation.
- Automatic B+Tree growth and node splitting.
- Sequential table scans.
- Indexed lookups.
- Traversing the complete primary index.
- Testing with both sorted and randomly ordered inserts.

### ✅ Storage Invariants

Verified the following invariants hold after every insertion:

- Every row exists exactly once in the heap.
- Every primary key exists exactly once in the B+Tree.
- Every B+Tree entry points to the correct RID.
- Every RID resolves to the correct row.
- Heap and index remain consistent.

## Phase Completion Criteria

This phase is considered complete when:

- ✅ All row operations go through the `Table` abstraction.
- ✅ Heap and index remain synchronized.
- ✅ No application code directly manipulates pages or B+Tree nodes.
- ✅ Storage automatically grows as more rows are inserted.
- ✅ Indexed lookups return the correct rows.
- ✅ Sequential scans return every stored row.
- ✅ Component responsibilities are clearly separated.

---
