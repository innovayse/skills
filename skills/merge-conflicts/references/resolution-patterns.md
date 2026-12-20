# Resolution patterns

Open this file at Procedure steps 3-6 when a hunk is not trivially "take one side".

## Reading a conflict
With `merge.conflictstyle=diff3` (or `zdiff3`) each hunk has three parts:
```
<<<<<<< HEAD            current branch side (ours)
...
||||||| base            common ancestor
...
=======
...                     incoming side (theirs)
>>>>>>> feature
```
Decide by diffing each side against the base, not by comparing the two sides to each other:
- Side A changed, side B equals base: take A.
- Side B changed, side A equals base: take B.
- Both changed differently: combine.
- Both made the same change: take either.

Ours and theirs swap meaning during a rebase: "ours" is the branch being rebased onto (upstream), "theirs" is your own commit being replayed. Read the diffs, not the labels.

## Hunk classification table
| Situation | Resolution |
|---|---|
| Different lines edited in one region | Keep both edits in order |
| Same line edited by both | Write one line that satisfies both intents; if impossible, ask the user |
| Both added entries to a list, import block, enum, route table | Keep both, then sort or order as the file does |
| One side reformatted, other changed logic | Take the logic change, apply the formatting style of the target branch |
| One side renamed a symbol, other added a new use of the old name | Keep the rename and update the new use |
| One side moved a block, other edited it | Apply the edit at the new location |
| One side deleted the file, other edited it | Decide if the edit is still needed; if yes, restore the file with the edit applied; if no, keep the deletion; report the choice |
| Both added a file with the same path | Diff the two versions; merge contents; check which callers exist |
| Changelog or docs list entries | Keep both entries, newest first |
| Version number bumped by both | Take the higher version and make every version holder agree |
| Config key edited by both | Keep both keys if distinct; for the same key, check which value the code on the final tree expects |

## Semantic conflicts (no markers, still broken)
After removing markers, a file can parse and still be wrong. Check:
1. Renamed or removed symbols: `git grep -n "<old name>"` across the repo.
2. Changed function signatures: find every caller (`git grep -n "functionName("`) and align argument lists.
3. Duplicate definitions after keeping both sides: duplicate imports, duplicate keys, two functions with one name.
4. Changed database migrations: two migrations with the same number or timestamp order; keep both, renumber the newer one only if the project tooling requires it, and report it.
5. Type or schema drift: build or type-check output is the real judge; run it.

## Worked examples
Imports, both sides added one:
```
<<<<<<< HEAD
import { parse } from './parse';
=======
import { render } from './render';
>>>>>>> feature
```
Result: both lines, in the file's existing import order.

Same line changed:
```
<<<<<<< HEAD
const TIMEOUT_MS = 5000;
||||||| base
const TIMEOUT = 3000;
=======
const TIMEOUT = 10000;
>>>>>>> feature
```
Ours renamed the constant and raised the value; theirs only raised the value. Combine: `const TIMEOUT_MS = 10000;` only if the theirs-side intent was "longer timeout"; if the intent is unclear from `git log -p --merge`, ask the user which value wins. Then update remaining uses of `TIMEOUT`.

Delete versus edit: `git status` shows `DU path` (deleted by us, modified by them). Read `git log -p --merge -- path` to see why it was deleted. If the functionality moved, port their edit to the new file and `git rm path`. If it is gone for good, `git rm path` and mention the dropped edit in the report.

## When to ask the user
- Both sides change the same behavior in incompatible ways and neither history nor tests show which one is right.
- The resolution would drop a feature or a fix from one side.
- A database migration or public API contract is involved.
State the two options in one sentence each, give your recommendation, and wait.

## Do not
- Do not accept a whole side with a blanket strategy flag to "make it go away".
- Do not reformat the file while resolving; the diff must show only the resolution.
- Do not delete a marker line without resolving the code around it.
