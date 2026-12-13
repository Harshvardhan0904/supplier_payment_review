WITH invoice_lines_with_headers AS (
    SELECT
        il.invoice_id,
        il.invoice_line_no,
        il.po_id,
        il.po_line_no,
        il.billed_qty,
        ih.posted_date
    FROM invoice_lines AS il
    LEFT JOIN invoices AS ih
        ON il.invoice_id = ih.invoice_id
),
recipts_total AS(
select po_id, po_line_no , sum(accepted_qty) as total_orders_recived
from goods_receipt_lines
where received_date <= "2026-09-30"
group by po_id,po_line_no
)

select il.invoice_id,
il.invoice_line_no,
il.po_id,
il.po_line_no,
il.billed_qty,
il.posted_date, rt.total_orders_recived
from invoice_lines_with_headers as il
left join recipts_total rt
on il.po_id = rt.po_id and il.po_line_no = rt.po_line_no