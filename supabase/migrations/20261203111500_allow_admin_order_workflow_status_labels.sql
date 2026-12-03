-- Keep the admin order workflow labels consistent with the database constraint.
-- The admin dashboard updates customer_orders directly using its dedicated admin session.
alter table public.customer_orders
  drop constraint if exists customer_orders_status_text_check;

alter table public.customer_orders
  add constraint customer_orders_status_text_check
  check (status_text = any (array[
    'بانتظار الاستلام',
    'تم الاستلام',
    'قيد التنفيذ',
    'مكتمل',
    'ملغي',
    'تمت موافقة الإدارة',
    'رفضت الإدارة الطلب',
    'قيد التجهيز',
    'جاري التجهيز',
    'تم التجهيز',
    'جاهز للتسليم',
    'خرج للتسليم',
    'تم التسليم',
    'تم التسليم وتأكيد الدفع'
  ]::text[]));
