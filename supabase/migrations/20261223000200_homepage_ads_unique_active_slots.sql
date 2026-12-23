create unique index if not exists homepage_ads_one_active_per_slot_idx
  on public.homepage_ads(slot) where is_active = true;
