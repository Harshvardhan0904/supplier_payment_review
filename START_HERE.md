# Supplier Payment Review: project dataset

## Your assignment
You support accounts payable at a fictional Indian industrial distributor. As of **2026-09-30**, which posted invoices should finance review before payment, why, and for how much? Build a line-level exception table in SQL, then roll it up to invoices, suppliers, and sites in Power BI.

All records are synthetic. Dates are ISO YYYY-MM-DD; currency is INR. Prices exclude taxes, freight, and discounts. These rules are for this exercise, not an accounting standard. No results are embedded in the input CSVs.

## Input tables

| File | Rows | What a row means | Primary key |
| --- | ---: | --- | --- |
| suppliers.csv | 24 | One supplier and its city | supplier_id |
| purchase_orders.csv | 620 | One order with supplier, order date and receiving site | po_id |
| purchase_order_lines.csv | 1,198 | One item on an order with ordered units and agreed INR/unit | po_id + po_line_no |
| goods_receipt_lines.csv | 1,748 | One delivery record with accepted units against a PO line | receipt_line_id |
| invoices.csv | 687 | One posted invoice record. The ERP ID is not the supplier's bill number. | invoice_id |
| invoice_lines.csv | 1,260 | One billed item against a PO line, with billed units and INR/unit | invoice_id + invoice_line_no |

Identifiers are text; line numbers, quantities, and unit prices are whole numbers in this dataset. The same PO can have several lines. A PO line can have multiple receipts and multiple invoice lines, so joining the raw detail tables can multiply rows. Invoice line number is the position within the invoice, not the matching PO line number. Invoices do not have payment statuses in this dataset; treat posted invoices as candidates for review.

## Review policy for this exercise

1. **Pick the review date.** Include invoices posted and receipts accepted on or before 2026-09-30. A receipt after the invoice date but before the review date can still count. A receipt after the review date cannot.
2. **Identify duplicate bills.** The same supplier ID plus supplier invoice number identifies the same bill in this dataset. Keep the earliest posting (tie: lowest invoice ID). Flag later copies for their full billed value under DUPLICATE_INVOICE and exclude them from quantity allocation. Different suppliers may reuse the same bill number.
3. **Allocate receipts.** Sum accepted units by PO ID + PO line number. On each PO line, allocate those units to original invoice lines in posted-date order, breaking ties by invoice ID and invoice line number. Each received unit can cover only one billed unit. Partial deliveries are fine when the quantity billed so far is covered.
4. **Flag exceptions and value them.** If a PO line has zero accepted units, use MISSING_RECEIPT; if there are some receipts but not enough, use BILLED_ABOVE_RECEIVED for the uncovered units. Value uncovered units at the billed unit price. For covered units, flag PRICE_ABOVE_PO and take just the positive difference between the billed and PO unit prices. A line can have both quantity and price reasons; do not count the same rupee twice. For duplicate copies, use only the duplicate reason.
5. **Report the result.** Amount to review is not a confirmed loss. Output one row per flagged invoice line with IDs, reasons and amount to review. Count distinct invoice IDs in Power BI. If you split multiple reasons into rows, do not sum the full line amount once per reason.

### Quick worked example (not a row from the dataset)
A PO line has 10 units at INR 100 each. Eight units were received and the supplier bills 10 at INR 110. Two uncovered units account for INR 220, and the eight covered units are INR 10 above the agreed price, adding INR 80. The line's total amount to review is **INR 300**, with two reasons. Billing only eight units at INR 100 would pass even with two units still outstanding.

## Suggested start
Load the six CSVs into MySQL. First, join invoice headers to invoice lines and confirm you still have **1,260 invoice lines**. Then create one receipt total per PO line. Build the SQL output before opening the separate OPS_Answer_Key.csv. The key lists only flagged lines; anything not listed should pass or is outside the invoice population.
