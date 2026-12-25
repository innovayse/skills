# Filling a memorial order (Հիշարար օրդեր)

Sources: the vendor's course handbook for ՀԾ-Հաշվապահ 9 (https://www.armsoft.am/legacy/data/accountant_training_materials.pdf, 2026) and what was seen in 9.3.11. "Check on screen" marks what neither confirms: look, do not assume.

## Form fields (by automationId, in the background)

| Field on screen | automationId | Notes |
|---|---|---|
| Ամսաթիվ | `DocDate` | `dd/mm/yy`, required |
| Փաստաթղթի N | `DocNum` | the program proposes the next number; keep it unless told otherwise |
| Գումար | `Sum` | the header amount; the handbook leaves it 0.00 and enters the amounts in the rows. What a value here does: check on screen |
| Արժույթ | `CurrCode` | `AMD`; the exchange rate fields are active only for another currency |
| Մեկնաբանություն | `Comment` | a new row takes it over as its own comment; change it in the row if needed |

Fill them with `set-value` (Armenian through `-ValueFile`), read each back, and only then go to the rows.

## The rows: `GridControlTransactions`

Columns, left to right (the headers are cut off in a narrow window; the order is the vendor's):

| # | Header | What goes in |
|---|---|---|
| 1 | Դեբետ | debit account code |
| 2 | Դ-տ գործընկ. | partner code of the debit side, when that account tracks partners |
| 3 | Արժ. | currency of the debit side |
| 4 | Կրեդիտ | credit account code |
| 5 | Կ-տ գործընկ. | partner code of the credit side, when that account tracks partners |
| 6 | Արժ. | currency of the credit side |
| 7 | Գումար արժ. | amount in the currency |
| 8 | Գումար դրամով | amount in AMD; the footer total stands under this column |
| 9 | Մեկնաբանություն | comment of the row |

A person can move or hide columns, so read the headers of the open window first and widen the window if they are cut off. Two columns are called Արժ. and two amounts look alike: go by the neighbours, not by the name alone. For AMD the two amounts are equal; whether the second one fills itself: check on screen after the first row.

Buttons above the rows: green plus = new row (`ButtonAdd`), red cross = delete the current row, two sheets = new row copied from the current one, the table with a red cross = delete **all** rows. Arrows, when shown, move the row (check on screen). Never delete a row or all rows without a yes, except an empty one you just added.

### One row at a time
1. Press `ButtonAdd` once with `invoke`. The counter at the bottom left goes up (`1/1` = row 1 of 1).
2. Find the active cell: `win-ui focused`, then the picture. The active cell has a frame, a text cursor or an open arrow button; the active row has a mark at its left edge. Both must agree. If neither says which cell it is → stop and ask.
3. Move with the keyboard only: Tab and Shift+Tab, the arrows, Enter. What each does in this grid (next cell, next row, open the list) is not documented: press it **once**, look where the frame went, and only then rely on it. In the program's lists Insert marks a row; it does not add one.
4. Type one value into the active cell. When the typing tool needs a target, give the active cell itself, never the grid or a guessed point.
5. Leave the cell with one key and read the cell just left. A code must be there in full: `13` instead of `25213` means that the first characters were lost. Correct it before you go on. Clear the cell first; new text may be added to the old.
6. After the row: every code, partner and amount is right, no red cross icon is left, and the footer total equals the sum of the rows so far. If one of them is not so, do not start the next row.

After the **first** row show the person what was read back; go on with the rest only when it is right.

### What the signs mean
- A white cross on a red circle in a cell, or a pink row: that cell is empty or wrong; the row's mark is at the left edge. A new row has them in Դեբետ, Կրեդիտ and both amounts until they are filled. Known message: `'Դեբետ' դաշտի արժեքը դատարկ է`.
- Amounts must not be zero. With the setting `Անտեսել 0-ական գումարով գործառնությունները` such rows are silently ignored, and at least one row must have an amount.
- Use an account of the last level, without sub-accounts; whether a higher one is refused: check on screen.

## Before and after saving
1. The footer total, the number of rows and each row match the table the person gave. A bank account's change matches the statement: opening balance + money in - money out = closing balance.
2. Show it and ask. Save only after the yes: `Հիշել`, or `Հիշել և փակել`. `Հիշել և նոր` opens the next document. `Սևագիր` keeps a draft that counts in no balance: a good offer when something is still open, but it is a save too, so ask.
3. Find the document in `Փաստաթղթերի մատյան` (refresh with Ctrl+R) with its number, amount and state `գրանցված է`.
