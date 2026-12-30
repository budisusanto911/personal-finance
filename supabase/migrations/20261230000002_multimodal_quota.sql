-- =============================================================================
-- SakuChat — Sprint 3 Migration: Multimodal Scan Quota & Onboarding Flag
-- =============================================================================

alter table public.profiles
  add column if not exists monthly_scan_quota_used integer not null default 0,
  add column if not exists onboarding_completed boolean not null default false;
