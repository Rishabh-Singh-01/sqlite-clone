milestones ideas:

- implmenting btree (till now 5th july) [OPEN]
    > most hardest till
    > why its required, esentially to cut searching time and since it could read from disk, use binary serach tree metaphor to search quickly through a sorted tree and then ease into what btree and they are similar to bst for disk but on steriods as we now have the option to tweak them into having even less height makeing it o(height) better
    > tell what is btree
    > current intenral node and leaf node diagram
    > traversal (pretty easy use dfs)
    > insertion
        > now this is tricky, especially the overflow situation
        > currently we are just walking through the btree (2 dpeths only) and inserting in the leaf node
        > if the leaf node overflow, we check if the parent is existing (as we are passing it during the downward traversal) and if it exists we append on that, if not, we create it and then append
        > question is what would happen if the internal node is overflowed as well, easy to say just do the same but now instead of passing the parent, we have to pass the grandparent, well one more thing to rememeber
        > also another question, what would happen if the grandparent also overflow, simialr thing we have to provide and work with great grandparent
        > this essentailly menas we are trying to rmeember our downaward traversal path and ths path is being required during the split
        > this means our current approcah fall short for this grandparent split, and since we now need to kwno the path we traversed, we are need of "stack" to rememebr the path
        > once we have the stack traversal path rememerbed, we could easily just pop the path and get the desried splitting cascade
        > so much work to do now
