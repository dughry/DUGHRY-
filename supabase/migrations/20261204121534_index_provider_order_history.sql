create index if not exists customer_orders_provider_created_at_idx
  on public.customer_orders (assigned_provider_id, created_at desc);
