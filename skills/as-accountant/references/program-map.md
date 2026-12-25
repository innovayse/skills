# Menus, documents, accounts and import

Sources: the vendor's course handbook for ՀԾ-Հաշվապահ 9 (https://www.armsoft.am/legacy/data/accountant_training_materials.pdf, 2026), its product page (https://www.armsoft.am/hy/hc_hashvapah_nkaragrutyun) and what was seen in 9.3.11. "Check on screen" marks what they do not confirm.

## Where things are
- Subsystems: Հաշվապահություն, Պահեստ, Արագամաշ առարկաներ, Աշխատավարձ, Հիմնական միջոցներ, Բանկ (in newer versions ԻնտերնետԲանկինգ), b2b.armsoft, e-Invoicing, Ադմինիստրատորի գործիքներ. Each has Տեղեկատուներ, Փաստաթղթեր, Գործողություններ, Մատյաններ, Հաշվետվություններ, as far as it needs them.
- Ribbon: Գլխավոր, Ընտրյալներ, Տվյալներ, Արտահանել (Word, Excel, XML), Օգնություն.
- Հաշվապահություն → Տեղեկատուներ: Հաշվային պլան, Գործընկերների խմբեր, Գործընկերներ, Բանկեր, Հաշվարկային հաշիվներ բանկում, Դրամարկղեր, Ծառայություններ.
- Հաշվապահություն → Հաշվետվություններ: Հաշիվների սկզբնական մնացորդներ, Գործընկերների սկզբնական մնացորդներ, Մնացորդներ, Շրջանառություն.
- Settings: Դրույթներ (Ctrl+O). The page Հաշիվներ holds the default accounts of the documents. Look there, change nothing without a yes.
- Refresh a list or journal: Ctrl+R.

## Documents
All are in Հաշվապահություն → Մատյաններ → `Փաստաթղթերի մատյան`. It first asks for a period (`Կատարել` opens it). `Ավելացնել` opens `Փաստաթղթերի տեսակներ`; choose the kind there.

| Need | Document |
|---|---|
| Any entry between accounts | Հիշարար օրդեր |
| Payment from the bank account | Վճարման հանձնարարագիր |
| Cash in, cash out | Դրամարկղի մուտքի օրդեր, Դրամարկղի ելքի օրդեր |
| Goods in, out, moved | Պահեստի մուտքի օրդեր, Պահեստի ելքի օրդեր, Նյութական արժեքի տեղաշարժ |
| Sale, invoice | Հաշիվ-Ապրանքագիր, Վաճառք (Մանրածախ), Փոխանցման հաշիվ |
| Bought services | Ստացված ծառայություններ |
| Return | Վերադարձ գնորդից |
| Currency exchange, revaluation | Արտարժույթի փոխարկում, Հաշվի վերագնահատում |
| Spent advances of employees | Առհաշիվ գումարների ծախս |

Prefer the document made for the case. Most of them write their entries themselves (the wand button, `Գեներացնել գործառնություններ`), so no row has to be typed; check the generated rows. A lock on the entries means that they follow the form; unlocking lets you edit them, and changes in the form no longer update them. Ask before unlocking.

## Accounts often needed
Codes come from the handbook's example or were seen in a demo database. Each database has its own sub-accounts: look up every code in `Հաշվային պլան` (code **and** name) before you use it.

| Code | What it is there |
|---|---|
| 2511 | cash desk, AMD |
| 25211, 25212, 25213 … | bank accounts in AMD, one per account; which bank stands behind which code differs, e.g. 25213 |
| 25311 … | bank accounts in foreign currency |
| 2211 | customers (receivables) |
| 2241, 2243 | advances given to suppliers: goods, services |
| 2111, 2151, 2161, 2162 | materials, finished goods, goods in stock, goods in retail |
| 52111, 52131 | suppliers (payables): goods, services |
| 5231 | advances received |
| 5243 | VAT |
| 61121, 61141 | income from goods, from services |
| 7112 | cost of goods sold |
| 7139 | other administrative expenses |

The account for bank fees, for a payment without a known reason or for anything not in this table: ask the person.

## Import: try it before typing many rows
The vendor names these ways; the exact menu item and the columns or fields of the file are to be checked on screen in the installed version:
- **Excel**: import of reference data and documents.
- **XML**: export and import of all data. The program exports documents as `AccDocExport  <date>.xml`. Export one that is like yours, keep its format, write the new documents into a copy under a new name.
- **ՀԾ-ԻնտերնետԲանկ**: transfers made on the bank accounts can be brought from it into ՀԾ-Հաշվապահ. Only for a bank that works with this system; the person signs in. Import of any other bank's statement file is not confirmed.
- **e-Invoicing**: received invoices, directly or as an XML file.

How to do it:
1. Look for an import command in the subsystem's Գործողություններ, in the list's context menu and in the help (Օգնություն). If there is none → tell the person, do not guess a format.
2. Never invent columns or tags: start from a file or template the program itself made.
3. Ask before importing, and try one document first, best in a test database.
4. Check the result in `Փաստաթղթերի մատյան`: number of documents, amounts, no duplicates.
