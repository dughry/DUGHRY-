-- Expand owner-managed homepage advertising beyond the initial three slots.
-- Keep one active ad per slot; do not alter existing ad rows.
alter table public.homepage_ads
  drop constraint if exists homepage_ads_slot_check;
alter table public.homepage_ads
  add constraint homepage_ads_slot_check check (slot >= 1);
