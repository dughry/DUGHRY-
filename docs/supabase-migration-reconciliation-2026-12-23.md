# تقرير مطابقة ترحيلات Supabase مع مستودع DUGHRY

تاريخ الفحص: 2026-12-23  
المشروع: `spgeybmfbxoswauxlboa`  
الفرع المفحوص: `work/homepage-ad-management-from-884-2026-12-23`  
الأساس المحمي: `baseline/first-complete-build-884-user-approved`

## النتيجة

- سجل Supabase يحتوي على **157** ترحيلًا.
- مجلد المستودع يحتوي على **88** ملف SQL للترحيلات.
- **79** اسم ترحيل له ملف مطابق بالاسم بعد توحيد صيغة الاسم.
- **78** ترحيلًا في سجل Supabase لا يوجد له ملف بنفس الاسم في الفرع.
- **9** ملفًا في المستودع لا يوجد له سجل بنفس الاسم في Supabase.

هذه مطابقة أسماء فقط، وليست إثباتًا لاختلاف الـschema؛ قد تكون بعض التغييرات قد جُمعت أو أعيدت تسميتها أو طُبقت بأسماء مختلفة. لذلك لم يتم تشغيل أو إعادة تطبيق أي ترحيل قديم، ولم يتم تعديل سجل Supabase.

## ترحيلات مسجلة في Supabase بلا ملف مطابق بالاسم

- `20261129233021` — `create_dughry_core_tables`
- `20261129233114` — `secure_admin_review_policies`
- `20261130001744` — `marketplace_listing_images`
- `20261130011228` — `create_in_app_admin_notifications`
- `20261130011237` — `lock_down_notification_trigger_function`
- `20261130174208` — `create_secure_customer_orders`
- `20261130204639` — `customer_cloud_accounts_and_order_details`
- `20261130204926` — `customer_order_audit_history`
- `20261130204939` — `allow_legacy_anonymous_order_insert`
- `20261130205434` — `secure_customer_order_checkout_rpc`
- `20261130205616` — `align_authenticated_order_checkout_policy`
- `20261130205631` — `lock_direct_customer_order_inserts`
- `20261130205634` — `lock_order_items_to_atomic_checkout`
- `20261130205726` — `persist_customer_delivery_addresses_on_checkout`
- `20261130205857` — `tighten_customer_table_privileges`
- `20261201040653` — `fix_customer_order_address_center`
- `20261201040716` — `add_customer_address_upsert_unique_key`
- `20261201050835` — `add_customer_country_and_workplace`
- `20261201073500` — `create_secure_provider_directory`
- `20261201073544` — `tighten_provider_directory_rls_and_index`
- `20261201080157` — `provider_email_auth_identity`
- `20261201080355` — `provider_own_application_read`
- `20261201080550` — `require_real_provider_auth_for_application`
- `20261202084209` — `customer_order_receipt_confirmation`
- `20261202084240` — `grant_customer_receipt_rpc_execution`
- `20261203110027` — `fix_generated_order_line_total`
- `20261203110526` — `allow_admin_order_workflow_status_labels`
- `20261204111037` — `lock_admin_to_owner_identity`
- `20261204111229` — `create_provider_financial_ledger`
- `20261204112039` — `keep_provider_finance_history`
- `20261204121221` — `refine_provider_financial_accounts`
- `20261204121330` — `aggregate_provider_financial_reports`
- `20261204121415` — `provider_email_accounts_read_assigned_orders`
- `20261204121439` — `provider_email_read_own_application`
- `20261204121534` — `index_provider_order_history`
- `20261204121644` — `provider_financial_account_totals`
- `20261204121802` — `consolidate_provider_order_read_policies`
- `20261204125929` — `provider_owned_order_workflow`
- `20261204131648` — `allow_assigned_provider_order_workflow_trigger`
- `20261205015708` — `provider_financial_closeouts_and_payment_breakdown`
- `20261205015735` — `lock_financial_closeout_access`
- `20261205015741` — `restrict_provider_financial_report_views`
- `20261205022510` — `provider_profile_change_requests`
- `20261205022806` — `restrict_provider_profile_edits_to_admin_approval`
- `20261205022845` — `require_google_provider_session_for_profile_change_requests`
- `20261205034954` — `provider_email_password_owner_access`
- `20261205035011` — `provider_catalog_public_roles`
- `20261205041221` — `preserve_provider_category_on_profile_edit`
- `20261205054728` — `allow_customer_receipt_confirmation_notification`
- `20261205073457` — `create_fcm_device_tokens`
- `20261205073508` — `create_fcm_device_tokens`
- `20261205073800` — `wire_in_app_notifications_to_fcm`
- `20261205084225` — `lock_down_push_trigger_function_execute`
- `20261206170410` — `fix_transport_period_close_clock_skew_and_idempotency`
- `20261206170928` — `fix_transport_daily_restriction_timestamp_assignment`
- `20261213041303` — `activate_new_restaurant_catalog_items_only`
- `20261213095558` — `supermarket_commission_accounting`
- `20261213095645` — `supermarket_commission_ledger_payment_guard`
- `20261213095659` — `supermarket_commission_ledger_payment_event`
- `20261213095720` — `supermarket_provider_rate_fallback`
- `20261213101544` — `allow_zero_price_supermarket_items`
- `20261213101605` — `allow_supermarket_unavailable_starter_items`
- `20261213101649` — `isolate_supermarket_catalog_category`
- `20261218115237` — `professional_department_lawyer_directory_and_financial_close`
- `20261218115246` — `restrict_professional_department_close_rpc_to_authenticated`
- `20261218115801` — `professional_service_bulk_appointment_schedule`
- `20261218123957` — `marketplace_independent_purchase_requests_and_chat`
- `20261219120119` — `optimize_customer_order_read_rls`
- `20261219120603` — `allow_professional_booking_pending_status`
- `20261219121214` — `complete_professional_booking_status_constraints`
- `20261219121603` — `allow_reviews_for_completed_professional_services`
- `20261219122659` — `include_lawyer_providers_in_professional_financial_flow`
- `20261219150042` — `restore_marketplace_notification_event_types`
- `20261219183329` — `education_initial_school_and_student_case_schema`
- `20261219183441` — `education_exclude_anonymous_auth_sessions`
- `20261219183500` — `education_add_financial_support_category`
- `20261219190056` — `education_allow_guest_sessions`
- `20261219190133` — `education_restore_registered_user_only`

## ملفات موجودة في المستودع بلا سجل مطابق بالاسم

- `202612020006_demo_marketplace_seed.sql`
- `20261203170000_allow_customer_cash_payment_confirmation.sql`
- `20261213090000_preserve_restaurant_commission_snapshot.sql`
- `20261214230000_product_department_commission_and_order_workflows.sql`
- `20261214231000_preserve_new_department_order_commissions_and_store_names.sql`
- `20261214232000_harden_product_department_commission_policies.sql`
- `20261217120000_product_department_close_without_admin_order_approval.sql`
- `202612180002_marketplace_purchase_requests_chat.sql`
- `20261218133000_professional_service_bulk_schedule.sql`

## ملاحظات الاسترداد

- شجرة الأساس Build 884 تحتوي على 84 ملف ترحيل، والفرع الحالي يحتوي على 88 ملفات بعد إضافات العمل الحالي.
- تاريخ GitHub المتاح لا يحتوي على ملفات مصدر محفوظة لكل الترحيلات القديمة؛ بعض التغييرات القديمة لا يمكن استعادتها بأمان من سجل المستودع وحده.
- يجب عدم إعادة تطبيق أي ملف أو تغيير أرقام/أسماء الترحيلات لمجرد جعل الأعداد متساوية؛ قد يؤدي ذلك إلى تكرار DDL أو تغيير سلوك أقسام مكتملة.
- الاستكمال الآمن يتطلب استخراج schema الحالية ومقارنتها بمحتوى كل migration متاح، ثم إنشاء baseline موثق للمستقبل. لا يُنفذ أي dump أو reset أو تعديل إنتاجي ضمن هذا التقرير.

## القرار الحالي

**المطابقة غير مكتملة — لا تغييرات إنتاجية.** تظل قاعدة البيانات الحالية كما هي، ويُحفظ هذا التقرير لتوجيه الاستكمال دون المخاطرة ببيانات أو أقسام دوجري المكتملة.


## ملحق مطابقة المخطط الحي — 2026-12-23

- أُنشئ مرجع وصفي للمخطط الحي في `docs/database-schema-reference-2026-12-23.md`، وملف أنواع عام مولّد من مخطط `public` في `supabase/database.types.ts`.
- المرجع يثبت وجود 49 جدولًا في `public` مع تفعيل RLS عليها جميعًا، وثلاثة جداول منفصلة في مخطط `education` (`schools`, `case_categories`, `student_cases`).
- مخطط `education` في نفس مشروع Supabase لكنه مفصول باسم schema مستقل؛ لا يُضمّن في أنواع DUGHRY ولا يُعدّل ضمن هذا العمل. `anon` لا يملك USAGE عليه، وسياساته تستبعد الجلسات المجهولة وتقيّد الصفوف بمالكها.
- تمت مراجعة دوال السوق الثلاث ودالة إنشاء طلب العميل قراءةً فقط؛ تحققات الهوية والملكية موجودة، وصلاحية `anon` على RPCs السوق مغلقة. دوال النقل مستثناة من التعديل.
- حماية كلمات المرور المسرّبة تتطلب خطة Pro أو أعلى حسب وثائق Supabase؛ لم يتم تفعيل أي خدمة أو ترقية مدفوعة.
- لم يتم تشغيل أي SQL تغييري على قاعدة الإنتاج، ولم يتم تعديل سجل الترحيلات.

## مطابقة أثر الملفات التسعة غير المطابقة بالاسم — 2026-12-23

تمت قراءة الملفات التسعة ومقارنة آثارها مع المخطط الحي وسجل Supabase. هذه مطابقة للأثر الحالي وليست إثباتًا أن ملف SQL نفسه هو الذي نُفّذ؛ لا يجوز إنشاء سجل تاريخي مصطنع أو إعادة تشغيل الملف لمجرد وجود الأثر.

| الملف المحلي بلا سجل مطابق بالاسم | دليل الأثر في قاعدة البيانات | النتيجة الآمنة |
|---|---|---|
| `202612020006_demo_marketplace_seed.sql` | ملف seed يتضمن بيانات تجريبية؛ لا يُعاد تشغيله على الإنتاج | مستبعد من إعادة التطبيق |
| `20261203170000_allow_customer_cash_payment_confirmation.sql` | دوال/مشغلات سجل الطلبات وتأكيد الدفع موجودة في المخطط الحالي | الأثر موجود؛ مصدر التنفيذ التاريخي غير محسوم |
| `20261213090000_preserve_restaurant_commission_snapshot.sql` | الدالة `snapshot_provider_commission_rate` ومشغل `customer_order_snapshot_provider_commission` موجودان | الأثر موجود؛ لا إعادة تطبيق |
| `20261214230000_product_department_commission_and_order_workflows.sql` | جداول عمولات الأجهزة وقطع الغيار والأدوات المنزلية ودوال الإدارة/الإغلاق موجودة | الأثر موجود؛ لا إعادة تطبيق |
| `20261214231000_preserve_new_department_order_commissions_and_store_names.sql` | عمود `registration_requests.store_name` ودالة snapshot ومشغل الطلب موجودة | الأثر موجود؛ لا إعادة تطبيق |
| `20261214232000_harden_product_department_commission_policies.sql` | RLS مفعّل وسياسات إدارة مقيّدة موجودة على جداول عمولات الأقسام | الأثر ظاهر؛ لا ندّعي تطابق نص SQL حرفيًا |
| `20261217120000_product_department_close_without_admin_order_approval.sql` | دوال إغلاق الفترات للأجهزة وقطع الغيار والأدوات المنزلية موجودة | الأثر موجود؛ لا إعادة تطبيق |
| `202612180002_marketplace_purchase_requests_chat.sql` | يقابله في سجل Supabase `20261218123957 marketplace_independent_purchase_requests_and_chat`، والجداول والدوال موجودة | تطابق وظيفي قوي باسم/توقيت مختلف |
| `20261218133000_professional_service_bulk_schedule.sql` | يقابله `20261218115801 professional_service_bulk_appointment_schedule`، ودالة `set_customer_orders_service_schedule` موجودة | تطابق وظيفي قوي باسم/توقيت مختلف |

### ما بقي غير قابل للإثبات

- 78 سجلًا في Supabase ما زال بلا ملف مصدر مطابق في GitHub. سجل الترحيلات يحتفظ بالنسخة والاسم ولا يوفر نص SQL التاريخي.
- وجود أثر حالي لا يثبت وحده أي ترحيل أنشأه؛ قد تكون تغييرات قديمة نُفذت يدويًا أو عبر ملف آخر.
- يلزم استرداد ملفات المصدر من نسخة تاريخية موثوقة أو الحصول على schema-only dump/DDL كامل موثوق قبل إنشاء baseline تاريخي أو سد الفجوات.
- لا نغيّر أرقام الإصدارات ولا نضيف ملفات بديلة إلى سجل الترحيلات ولا نعيد تطبيق أي ملف قديم.

**القرار:** مطابقة الأثر الحالية اكتملت للملفات التسعة من حيث الموجود/غير الآمن لإعادة التطبيق؛ مطابقة المصدر التاريخي للـ78 سجلًا ما زالت غير مكتملة. لا توجد تغييرات على الإنتاج.
