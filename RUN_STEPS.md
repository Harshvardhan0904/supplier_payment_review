# Run the Supplier Payment Review project

## 1. Load the synthetic data into MySQL

1. Open MySQL Workbench and connect to MySQL 8 or later.
2. Create a schema and set it as the default before running the SQL. The original local schema was named `supplier info`; you can use a different name if you also select that schema in Power BI.
3. Import the six synthetic CSVs into `suppliers`, `purchase_orders`, `purchase_order_lines`, `goods_receipt_lines`, `invoices` and `invoice_lines`. Use Workbench's **Table Data Import Wizard**. Keep IDs as text, line numbers and quantities numeric, and posted/received dates as dates. The final query uses the invoice, invoice line, receipt line and PO line tables.

## 2. Run the final SQL

Open the final SQL, not the early receipt-join drafts. Run everything from the opening `WITH duplicate_res AS (...)` through the last `SELECT * FROM review_queue` and its `ORDER BY`, as **one statement**. The final cutoff condition is `< '2026-10-01'`, which includes 30 September. The separate 1 September query was only a test.

## 3. Validate the result

1. Keep the same CTEs and run them with the validation SELECT **instead of** the final SELECT from `review_queue`. If the validation block is commented out in your SQL file, uncomment it before running.
2. Check that `source_lines_at_cutoff`, `classified_lines` and `distinct_classified_lines` match. Spot-check one duplicate, one line with both shortfall and overcharge, and one missing receipt.
3. Compare `invoices_to_review`, `known_review_amount_inr` and `lines_without_full_amount` to the corresponding Power BI cards with slicers cleared. An unknown amount must still be present in the queue.

## 4. Load the review queue into Power BI

- **Direct from MySQL:** In Power BI Desktop, go to **Home → Get Data → MySQL database**. Use your MySQL server address and schema. Under **Advanced options → SQL statement**, paste only the full review queue statement, not the validation statement. Enter credentials in Power BI, not in the SQL file. Install Oracle MySQL Connector/NET if the connector asks for it.
- **CSV alternative:** Export the main review queue result grid from Workbench as CSV and import it through **Home → Get Data → Text/CSV**. The CSV is a snapshot; replace it and refresh when data changes.

Keep ID fields as text, `posted_date` as Date and amounts numeric. Count **distinct invoice IDs** for the invoice KPI, sum known amounts and **count lines** with blank amounts separately. A PBIX connected to local MySQL must be pointed at the reader's own server before it can refresh.

## 5. Check the dashboard against the reference

Open [Dashboard.png](Dashboard.png) to see the expected layout: a supplier slicer, three KPI cards, a supplier amount chart, and the review table. With the supplier set to All, the screenshot shows INR 13,63,167 in known review amounts and 26 lines with unknown amounts. Use the SQL validation result to confirm the distinct invoice count. The supplier bar chart sums known amounts; blank amounts are not included in that sum.

Keep Dashboard.png in the project root when uploading so the README preview and this link both work.

## 6. Before uploading to GitHub

Commit the final SQL, validation SQL or block, synthetic input files, this README, these steps and a clean dashboard screenshot. If you keep drafts, label them as exploratory. Do not commit employer data, passwords, `.env` files or screenshots with private connection details. Include the PBIX only if you want to share it and have checked what data and connection details it contains.
