-- The checkout RPC already snapshots the restaurant commission on customer_orders
-- before inserting line items. This AFTER INSERT trigger redundantly updates the
-- parent order as the authenticated customer, which the workflow audit trigger
-- correctly rejects. Remove only the redundant trigger; keep order auditing intact.
DROP TRIGGER IF EXISTS customer_order_item_restaurant_commission_snapshot
ON public.customer_order_items;
