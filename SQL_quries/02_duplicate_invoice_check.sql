with duplicate_res as (
SELECT invoice_id , supplier_id , supplier_invoice_no , invoice_date , posted_date,
row_number() over(partition by supplier_id,supplier_invoice_no order by posted_date asc,invoice_id asc) as duplicate_rank
from invoices
where posted_date <='2026-09-30'
),
amount_to_review as(
select * from 
duplicate_res
where duplicate_rank>1
),
original_data as (  
select * from duplicate_res
where duplicate_rank = 1
)
SELECT
    atr.invoice_id,
    il.invoice_line_no,
    atr.supplier_id,
    atr.supplier_invoice_no,
    'DUPLICATE_INVOICE' AS review_reason,
    il.billed_qty * il.invoice_unit_price_inr AS amount_to_review_inr
FROM amount_to_review AS atr
JOIN invoice_lines AS il
    ON atr.invoice_id = il.invoice_id;