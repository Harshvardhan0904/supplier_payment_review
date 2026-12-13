WITH duplicate_res AS (
    SELECT invoice_id, supplier_id, supplier_invoice_no, posted_date,
           ROW_NUMBER() OVER (
               PARTITION BY supplier_id, supplier_invoice_no
               ORDER BY posted_date, invoice_id
           ) AS duplicate_rank
    FROM invoices
    WHERE posted_date < '2026-10-01'
),
original_invoice_lines AS (
    SELECT d.invoice_id, d.posted_date, il.po_id, il.po_line_no,
           il.invoice_line_no, il.billed_qty, il.invoice_unit_price_inr
    FROM duplicate_res d
    JOIN invoice_lines il ON d.invoice_id = il.invoice_id
    WHERE d.duplicate_rank = 1
),
invoice_line_with_prior_qty AS (
    SELECT *,
           COALESCE(SUM(billed_qty) OVER (
               PARTITION BY po_id, po_line_no
               ORDER BY posted_date, invoice_id, invoice_line_no
               ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
           ), 0) AS prior_billed_qty
    FROM original_invoice_lines
),
receipts_total AS (
    SELECT po_id, po_line_no, SUM(accepted_qty) AS total_received_qty
    FROM goods_receipt_lines
    WHERE received_date < '2026-10-01'
    GROUP BY po_id, po_line_no
),
remaining_qty_data AS (
    SELECT ilp.*, rt.total_received_qty,
           rt.po_id AS matched_receipt_po_id,
           rt.total_received_qty - ilp.prior_billed_qty AS remaining_qty
    FROM invoice_line_with_prior_qty ilp
    LEFT JOIN receipts_total rt
      ON ilp.po_id = rt.po_id
     AND ilp.po_line_no = rt.po_line_no
),
invoice_review AS (
    SELECT invoice_id, invoice_line_no, posted_date, po_id, po_line_no,
           billed_qty, invoice_unit_price_inr, total_received_qty,
           prior_billed_qty, remaining_qty,
           CASE
               WHEN matched_receipt_po_id IS NULL THEN 'Missing receipt'
               WHEN remaining_qty IS NULL OR billed_qty IS NULL THEN 'Missing quantity'
               WHEN GREATEST(remaining_qty, 0) >= billed_qty THEN 'Fully covered'
               ELSE 'Shortfall'
           END AS status,
           CASE
               WHEN matched_receipt_po_id IS NULL
                 OR remaining_qty IS NULL OR billed_qty IS NULL THEN NULL
               WHEN remaining_qty >= billed_qty THEN 0
               WHEN remaining_qty <= 0 THEN GREATEST(billed_qty, 0)
               ELSE billed_qty - remaining_qty
           END AS shortfall_qty
    FROM remaining_qty_data
),
priced_lines as(SELECT ir.*,
       pol.po_unit_price_inr,
       ir.shortfall_qty * ir.invoice_unit_price_inr AS shortfall_amount_inr, ir.billed_qty - ir.shortfall_qty as covered_qty,
       greatest(ir.invoice_unit_price_inr - pol.po_unit_price_inr,0) as over_price_per_unit
FROM invoice_review ir
LEFT JOIN purchase_order_lines pol
  ON ir.po_id = pol.po_id
 AND ir.po_line_no = pol.po_line_no
ORDER BY ir.po_id, ir.po_line_no, ir.posted_date, ir.invoice_id, ir.invoice_line_no),

TotalOverCharge as (select pl.*, pl.covered_qty*pl.over_price_per_unit as total_overprice_charge_inr
from priced_lines pl)

,
review_candidates AS (
    SELECT
        t.invoice_id, t.invoice_line_no, t.posted_date,
        d.supplier_id, d.supplier_invoice_no,
        t.po_id, t.po_line_no, t.billed_qty,
        t.invoice_unit_price_inr, t.po_unit_price_inr,
        t.shortfall_qty, t.covered_qty,
        t.shortfall_amount_inr,
        t.total_overprice_charge_inr AS price_overcharge_inr,
        CONCAT_WS(' + ',
            CASE WHEN t.status = 'Missing receipt' THEN 'Missing receipt' END,
            CASE WHEN t.status = 'Missing quantity' THEN 'Missing quantity' END,
            CASE WHEN t.shortfall_qty > 0 THEN 'Shortfall' END,
            CASE WHEN t.po_unit_price_inr IS NULL THEN 'Missing PO price' END,
            CASE WHEN t.invoice_unit_price_inr IS NULL THEN 'Missing invoice price' END,
            CASE WHEN t.total_overprice_charge_inr > 0 THEN 'Price overcharge' END
        ) AS review_reason,
        t.shortfall_amount_inr + t.total_overprice_charge_inr AS review_amount_inr
    FROM TotalOverCharge t
    JOIN duplicate_res d ON d.invoice_id = t.invoice_id

    UNION ALL

    SELECT
        d.invoice_id, il.invoice_line_no, d.posted_date,
        d.supplier_id, d.supplier_invoice_no,
        il.po_id, il.po_line_no, il.billed_qty,
        il.invoice_unit_price_inr, NULL,
        NULL, NULL, NULL, NULL,
        'Duplicate invoice',
        il.billed_qty * il.invoice_unit_price_inr
    FROM duplicate_res d
    JOIN invoice_lines il ON il.invoice_id = d.invoice_id
    WHERE d.duplicate_rank > 1
),
review_queue AS (
    SELECT *
    FROM review_candidates
    WHERE review_reason <> ''
)
-- SELECT *
-- FROM review_queue
-- ORDER BY posted_date, invoice_id, invoice_line_no;

SELECT
    (SELECT COUNT(*)
     FROM duplicate_res d
     JOIN invoice_lines il ON il.invoice_id = d.invoice_id
    ) AS source_lines_at_cutoff,
    (SELECT COUNT(*) FROM review_candidates) AS classified_lines,
    (SELECT COUNT(DISTINCT invoice_id, invoice_line_no)
     FROM review_candidates
    ) AS distinct_classified_lines,
    COUNT(*) AS lines_to_review,
    COUNT(DISTINCT invoice_id) AS invoices_to_review,
    COUNT(CASE WHEN review_reason = 'Duplicate invoice' THEN 1 END)
        AS duplicate_lines,
    COUNT(CASE WHEN review_reason LIKE '%Missing receipt%' THEN 1 END)
        AS missing_receipt_lines,
    COUNT(CASE WHEN review_amount_inr IS NULL THEN 1 END)
        AS lines_without_full_amount,
    SUM(review_amount_inr) AS known_review_amount_inr
FROM review_queue;