select po_id, po_line_no , sum(accepted_qty) as total_orders_recived
from `supplier info`.goods_receipt_lines
where received_date <= "2026-09-01"
group by po_id,po_line_no;


