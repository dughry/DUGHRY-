# مرجع مخطط قاعدة بيانات DUGHRY — 2026-12-23

## مصدر المرجع

- مشروع Supabase: `spgeybmfbxoswauxlboa` (DUGHRY، PostgreSQL 17.12).
- الفرع: `work/homepage-ad-management-from-884-2026-12-23`.
- المصدر: قراءة مباشرة فقط من `information_schema`/واجهات Supabase الوصفية وأداة توليد الأنواع؛ لم تُقرأ صفوف المستخدمين ولم يُنفذ أي DDL أو DML.
- ملف الأنواع `supabase/database.types.ts` مولّد من مخطط `public` الحي، ويشمل تعريفات الجداول والـviews والدوال المتاحة في ذلك المخطط.

## مخطط DUGHRY العام (`public`)

- عدد الجداول: 49.
- جميع الجداول المدرجة مفعّل عليها RLS: نعم.
- القائمة أدناه تسجل الأعمدة والمفاتيح الأساسية وعدد علاقات المفاتيح الخارجية لكل جدول كما ظهرت وقت الفحص.

| الجدول | الأعمدة | المفتاح الأساسي | علاقات FK | RLS |
|---|---|---|---:|---|
| `public.registration_requests` | `id`, `role`, `full_name`, `phone`, `governorate_ar`, `address_or_center`, `primary_detail`, `secondary_detail`, `grace_period_days`, `status`, `created_at`, `profile_image_path`, `accepted_contract`, `contract_version`, `accepted_at`, `user_id`, `email`, `provider_type`, `business_image_path`, `transport_details`, `store_name`, `accepted_contract_text` | `id` | 23 | مفعّل |
| `public.market_listings` | `id`, `title`, `description`, `category`, `governorate_ar`, `price`, `seller_name`, `seller_phone`, `created_at`, `status`, `image_url`, `owner_user_id`, `payment_fee_amount`, `payment_status`, `payment_proof_path`, `payment_reviewed_at`, `payment_reviewed_by`, `image_url_2` | `id` | 4 | مفعّل |
| `public.in_app_notifications` | `id`, `event_type`, `title`, `body`, `entity_table`, `entity_id`, `audience`, `recipient_user_id`, `is_read`, `created_at`, `metadata` | `id` | 1 | مفعّل |
| `public.customer_orders` | `order_id`, `created_at`, `governorate_ar`, `summary_text`, `total_amount`, `status_text`, `latitude`, `longitude`, `customer_user_id`, `customer_full_name`, `customer_phone`, `address_text`, `admin_approval_status`, `assigned_provider_id`, `provider_confirmation_status`, `preparation_status`, `delivery_status`, `customer_received_at`, `payment_method`, `payment_status`, `commission_rate`, `commission_amount`, `customer_paid_at`, `merchant_paid_at`, `dughry_commission_received_amount`, `dughry_commission_received_at`, `dughry_commission_receipt_note`, `service_scheduled_at`, `service_mode`, `service_notes`, `service_booking_status`, `service_provider_confirmed_at`, `service_started_at`, `service_completed_at`, `customer_service_confirmed_at`, `service_cancellation_reason` | `order_id` | 5 | مفعّل |
| `public.customer_profiles` | `user_id`, `full_name`, `phone`, `governorate_ar`, `center_ar`, `created_at`, `updated_at`, `profile_image_path`, `account_status`, `country_ar`, `workplace_text` | `user_id` | 1 | مفعّل |
| `public.customer_addresses` | `id`, `user_id`, `label`, `governorate_ar`, `center_ar`, `address_text`, `latitude`, `longitude`, `is_default`, `created_at`, `updated_at` | `id` | 1 | مفعّل |
| `public.customer_cart_items` | `id`, `user_id`, `product_id`, `product_name`, `category_id`, `unit_price`, `quantity`, `product_snapshot`, `created_at`, `updated_at` | `id` | 1 | مفعّل |
| `public.customer_order_items` | `id`, `order_id`, `product_id`, `product_name`, `category_id`, `unit_price`, `quantity`, `line_total`, `assigned_provider_id`, `created_at` | `id` | 2 | مفعّل |
| `public.customer_order_events` | `id`, `order_id`, `actor_user_id`, `actor_role`, `event_type`, `old_values`, `new_values`, `note`, `created_at` | `id` | 2 | مفعّل |
| `public.provider_directory` | `provider_id`, `role`, `display_name`, `governorate_ar`, `center_ar`, `category_key`, `primary_detail`, `status`, `updated_at`, `profile_image_path`, `business_image_path` | `provider_id` | 1 | مفعّل |
| `public.provider_catalog_items` | `id`, `provider_id`, `name`, `description`, `category_key`, `price`, `unit_label`, `image_url`, `status`, `created_at`, `updated_at` | `id` | 1 | مفعّل |
| `public.customer_order_reviews` | `order_id`, `customer_user_id`, `provider_id`, `rating`, `review_text`, `created_at` | `order_id` | 3 | مفعّل |
| `public.provider_financial_ledger` | `id`, `order_id`, `provider_id`, `provider_name`, `provider_role`, `service_summary`, `governorate_ar`, `service_value`, `dughry_rate`, `dughry_amount`, `completed_at`, `created_at`, `customer_full_name`, `items_snapshot`, `order_created_at` | `id` | 0 | مفعّل |
| `public.provider_financial_closings` | `id`, `period_type`, `period_start`, `period_end`, `provider_id`, `provider_name`, `provider_role`, `completed_orders`, `service_value_total`, `dughry_commission_total`, `confirmed_paid_orders`, `confirmed_paid_service_value_total`, `confirmed_paid_dughry_commission_total`, `unpaid_orders`, `unpaid_service_value_total`, `unpaid_dughry_commission_total`, `failed_payment_orders`, `failed_service_value_total`, `failed_dughry_commission_total`, `closed_by`, `closed_at` | `id` | 1 | مفعّل |
| `public.provider_profile_change_requests` | `id`, `provider_request_id`, `provider_user_id`, `requested_changes`, `status`, `rejection_reason`, `submitted_at`, `reviewed_at`, `reviewed_by` | `id` | 3 | مفعّل |
| `public.dughry_commission_settings` | `singleton`, `default_rate`, `updated_at`, `updated_by` | `singleton` | 0 | مفعّل |
| `public.provider_commission_rates` | `provider_id`, `rate`, `updated_at`, `updated_by` | `provider_id` | 1 | مفعّل |
| `public.fcm_device_tokens` | `id`, `user_id`, `fcm_token`, `platform`, `updated_at` | `id` | 1 | مفعّل |
| `public.transport_rides` | `id`, `passenger_user_id`, `passenger_name`, `passenger_phone`, `pickup_label`, `pickup_latitude`, `pickup_longitude`, `destination_label`, `destination_latitude`, `destination_longitude`, `governorate_ar`, `proposed_fare`, `agreed_fare`, `status`, `assigned_driver_provider_id`, `created_at`, `updated_at`, `selected_at`, `completed_at`, `cancelled_at`, `cancellation_reason`, `commission_rate_snapshot`, `commission_rate_snapshot_at`, `fare_collected` | `id` | 5 | مفعّل |
| `public.transport_ride_offers` | `id`, `ride_id`, `driver_provider_id`, `driver_user_id`, `offered_fare`, `message`, `status`, `created_at`, `updated_at` | `id` | 3 | مفعّل |
| `public.transport_ride_events` | `id`, `ride_id`, `actor_user_id`, `actor_role`, `event_type`, `details`, `created_at` | `id` | 2 | مفعّل |
| `public.transport_driver_locations` | `driver_provider_id`, `driver_user_id`, `latitude`, `longitude`, `heading`, `accuracy_meters`, `updated_at` | `driver_provider_id` | 2 | مفعّل |
| `public.transport_commission_rate_history` | `id`, `driver_provider_id`, `rate_percent`, `effective_at`, `agreed_at`, `agreement_note`, `created_by`, `created_at` | `id` | 2 | مفعّل |
| `public.transport_ride_accounting` | `ride_id`, `driver_provider_id`, `driver_user_id`, `passenger_name`, `fare_collected`, `commission_rate`, `commission_amount`, `completed_at`, `created_at` | `ride_id` | 3 | مفعّل |
| `public.transport_driver_restrictions` | `driver_provider_id`, `is_restricted`, `reason`, `restricted_at`, `restricted_by`, `reinstated_at`, `reinstated_by`, `updated_at` | `driver_provider_id` | 3 | مفعّل |
| `public.transport_driver_restriction_events` | `id`, `driver_provider_id`, `action`, `reason`, `actor_user_id`, `created_at` | `id` | 2 | مفعّل |
| `public.transport_payment_submissions` | `id`, `driver_provider_id`, `driver_user_id`, `amount_submitted`, `payment_channel`, `transaction_reference`, `proof_path`, `driver_note`, `status`, `amount_confirmed`, `admin_note`, `submitted_at`, `reviewed_at`, `reviewed_by` | `id` | 3 | مفعّل |
| `public.transport_period_closes` | `id`, `period_type`, `period_start`, `period_end`, `closed_by`, `closed_at` | `id` | 2 | مفعّل |
| `public.transport_period_close_lines` | `id`, `close_id`, `driver_provider_id`, `rides_count`, `fare_total`, `commission_total`, `paid_total`, `outstanding_total` | `id` | 2 | مفعّل |
| `public.restaurant_commission_settings` | `singleton`, `commission_enabled`, `commission_rate`, `effective_at`, `updated_at`, `updated_by` | `singleton` | 0 | مفعّل |
| `public.restaurant_commission_history` | `id`, `commission_enabled`, `commission_rate`, `effective_at`, `changed_at`, `changed_by`, `note` | `id` | 0 | مفعّل |
| `public.department_admin_assignments` | `user_id`, `department_key`, `is_active`, `created_by`, `created_at`, `updated_at` | `user_id`, `department_key` | 2 | مفعّل |
| `public.supermarket_commission_settings` | `singleton`, `commission_enabled`, `commission_rate`, `effective_at`, `updated_at`, `updated_by` | `singleton` | 0 | مفعّل |
| `public.supermarket_provider_commission_rates` | `provider_id`, `commission_enabled`, `commission_rate`, `effective_at`, `updated_at`, `updated_by` | `provider_id` | 1 | مفعّل |
| `public.supermarket_commission_history` | `id`, `scope`, `provider_id`, `commission_enabled`, `commission_rate`, `effective_at`, `changed_at`, `changed_by`, `note` | `id` | 0 | مفعّل |
| `public.supermarket_commission_ledger` | `order_id`, `provider_id`, `provider_name`, `order_total`, `commission_rate`, `commission_amount`, `completed_at`, `recorded_at` | `order_id` | 0 | مفعّل |
| `public.clothing_commission_settings` | `singleton`, `commission_enabled`, `commission_rate`, `updated_at`, `updated_by` | `singleton` | 0 | مفعّل |
| `public.clothing_provider_commission_rates` | `provider_id`, `commission_enabled`, `commission_rate`, `updated_at`, `updated_by` | `provider_id` | 1 | مفعّل |
| `public.electrical_appliances_commission_settings` | `singleton`, `commission_enabled`, `commission_rate`, `updated_at`, `updated_by` | `singleton` | 0 | مفعّل |
| `public.electrical_appliances_provider_commission_rates` | `provider_id`, `commission_enabled`, `commission_rate`, `updated_at`, `updated_by` | `provider_id` | 1 | مفعّل |
| `public.spare_parts_commission_settings` | `singleton`, `commission_enabled`, `commission_rate`, `updated_at`, `updated_by` | `singleton` | 0 | مفعّل |
| `public.spare_parts_provider_commission_rates` | `provider_id`, `commission_enabled`, `commission_rate`, `updated_at`, `updated_by` | `provider_id` | 1 | مفعّل |
| `public.home_tools_commission_settings` | `singleton`, `commission_enabled`, `commission_rate`, `updated_at`, `updated_by` | `singleton` | 0 | مفعّل |
| `public.home_tools_provider_commission_rates` | `provider_id`, `commission_enabled`, `commission_rate`, `updated_at`, `updated_by` | `provider_id` | 1 | مفعّل |
| `public.marketplace_purchase_requests` | `id`, `listing_id`, `buyer_user_id`, `seller_user_id`, `status`, `created_at`, `accepted_at`, `buyer_confirmed_at`, `seller_confirmed_at`, `completed_at` | `id` | 5 | مفعّل |
| `public.marketplace_messages` | `id`, `request_id`, `sender_user_id`, `body`, `created_at` | `id` | 2 | مفعّل |
| `public.marketplace_reports` | `id`, `listing_id`, `request_id`, `reporter_user_id`, `reason`, `details`, `status`, `created_at`, `reviewed_at`, `reviewed_by` | `id` | 3 | مفعّل |
| `public.marketplace_fee_ledger` | `id`, `listing_id`, `owner_user_id`, `seller_name`, `amount`, `payment_method`, `payment_proof_path`, `verified_at`, `verified_by` | `id` | 1 | مفعّل |
| `public.homepage_ads` | `id`, `slot`, `provider_request_id`, `title`, `subtitle`, `image_url`, `target_phone`, `target_provider_id`, `is_active`, `sort_order`, `created_by`, `created_at`, `updated_at` | `id` | 2 | مفعّل |

## فصل مخطط التربية والتعليم

- يوجد في المشروع نفسه مخطط مستقل باسم `education` ويحتوي 3 جداول: `education.schools`, `education.case_categories`, `education.student_cases`.
- هذه الجداول ليست ضمن ملف أنواع DUGHRY (`public`) ولم تُضمّن في هذا المرجع كجزء من وظائف DUGHRY.
- الفحص أكد أن RLS مفعّل على جداول `education` الثلاثة، وأن `anon` لا يملك USAGE على المخطط ولا SELECT/INSERT على هذه الجداول؛ بينما `authenticated` يملك USAGE/صلاحيات الجدول وتقيّده سياسات RLS التي تستبعد الجلسات المجهولة وتربط السجلات بمالكها.
- لا تحذف أو تنقل أو تعدّل مخطط `education` أو ترحيلاته ضمن عمل DUGHRY. وجوده في نفس مشروع Supabase نقطة فصل بنيوية يجب إبقاؤها واضحة.

## حدود المرجع

- هذا مرجع وصفي للحالة الحية وقت الفحص، وليس ملف migration ولا تعليمات لتطبيق تغييرات.
- لا يتضمن بيانات المستخدمين أو محتوى الطلبات أو كلمات المرور أو المفاتيح السرية.
- لا يُستخدم لإعادة تطبيق الترحيلات القديمة أو لتعديل سجل `supabase_migrations`.
- أي اختلاف بين سجل الترحيلات وملفات GitHub يحتاج مطابقة محتوى/أثر كل ترحيل؛ اختلاف الاسم وحده لا يثبت اختلاف المخطط.

## سجل الترحيلات — لقطة وقت الفحص

- سجل Supabase: 157 ترحيلًا.
- ملفات المستودع: 88 ملف SQL.
- 79 تطابقًا بالاسم بعد توحيد صيغة الاسم؛ 78 سجلًا بلا ملف مطابق بالاسم؛ 9 ملفات بلا سجل مطابق بالاسم.
- لا توجد إعادة تطبيق أو إعادة تسمية أو حذف لسجلات ترحيل.

## مراجعة أمنية مرتبطة بالمخطط

- 49/49 جدولًا في `public` عليه RLS مفعّل.
- يعرض Advisor تنبيه INFO على 44 موردًا بسبب تفعيل anonymous sign-ins؛ هذا لا يعني أن 44 جدولًا مفتوحًا. جلسات العميل المجهولة تستخدم دور `authenticated`، لذلك لا يجوز تعطيلها أو إضافة شرط `is_anonymous=false` بصورة شاملة. تفاصيل مراجعة 155 سياسة موجودة في `docs/security-review-2026-12-23.md`.
- دوال `SECURITY DEFINER` غير النقل التي فُحصت: `create_customer_order` تتحقق من `auth.uid()` وملف العميل؛ ودوال السوق تتحقق من هوية المشتري/البائع أو الطرفين. صلاحية `anon` على RPCs السوق مغلقة، و`authenticated` فقط مسموح له وفق قواعد الملكية داخل الدوال.
- دوال النقل التي ظهرت في التحذيرات مستثناة من أي تعديل حسب توجيه المالك.
- حماية كلمات المرور المسرّبة غير مفعّلة، وتوثيق Supabase يذكر أنها متاحة على Pro فأعلى؛ لذلك لم يتم تفعيلها أو اقتراح ترقية مدفوعة.

## سلامة التنفيذ

لم تُنفذ أي تغييرات على قاعدة الإنتاج. هذا الملف وملف الأنواع مرجعان فقط على فرع الإصلاحات.