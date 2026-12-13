# Supplier Payment Review

A MySQL and Power BI project that identifies which supplier invoice lines Finance should review before payment, why they need review, and how much of the billed amount can be quantified for review.

## Business problem

A supplier can bill for more units than the receipt records support, charge more than the purchase order (PO) price, or submit the same invoice twice. Missing data can also make an invoice impossible to verify. The goal is to turn those exceptions into one list at **invoice-line level**, rather than asking Finance to inspect every bill.

## What the project does

1. **Separate suspected duplicates.** Rank invoice headers by supplier and supplier invoice number, keeping the earliest posted entry as the original. Later copies go to review at their full billed line amount and do not consume receipts.
2. **Match original lines to receipts.** Aggregate accepted quantity by PO ID and PO line number before joining, so multiple receipts do not multiply invoice rows. Subtract previously billed original quantities before checking the current bill.
3. **Calculate the review amount.** Flag short units at the invoice price. On covered units, flag only the positive difference between invoice price and agreed PO unit price. Keep lines with incomplete records in the queue; do not turn an unknown amount into zero.
4. **Report the exceptions.** Combine both branches with `UNION ALL`. Power BI shows distinct invoices to review, known review amount, lines with unknown amounts, a supplier breakdown, and the underlying review lines.

**Example:** If a bill lists 50 units at ₹110 each, only 30 units are covered by receipts, and the agreed PO price is ₹100, the review amount is **₹2,500**: ₹2,200 for the 20 short units plus ₹300 in extra charges on the 30 covered units.

## Results and scope

- **₹13,63,167** in known review amounts shown in the dashboard.
- **26 invoice lines** had no complete review amount and still needed manual review.
- The data is synthetic. This is a **30 September 2026 snapshot**: receipts are used through the cutoff, not through each invoice's individual posting date.
- A review amount is **not a confirmed loss or payment decision**. This project checks receipt coverage and PO unit prices; it does not check ordered quantity or actual payment status.

## Power BI dashboard

![Supplier invoice review dashboard with a supplier filter, KPI cards, a supplier amount chart, and an invoice review table](Dashboard.png)

The supplier chart sums known review amounts. Lines with an unknown amount are counted separately.

## Reproduce the analysis

See [Run steps](RUN_STEPS.md) for MySQL imports, the final query, validation and Power BI refresh. You need MySQL 8+, MySQL Workbench and Power BI Desktop.
