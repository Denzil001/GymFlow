-- Configurable Demo Dataset for GYMFLOW
-- Replace or re-run against any test Supabase project to reset demo records anytime.
-- Note: Demo owner UUID should match a real auth.users / profiles row when seeding live.

-- Example configurable demo seed template (parameterized by :owner_id in Edge Function or manual SQL):
-- Gyms:
--   1. Downtown Iron Club (default_monthly_fee: 65.00)
--   2. Zen Club Westside (default_monthly_fee: 65.00)
-- Overdue Members:
--   - Marcus Vance (+919845012890, Iron Elite, 65.00, 41d overdue)
--   - Chloe Bennett (+919731284091, Olympic Conditioning, 65.00, 14d overdue)
--   - Devon Miller (+919916400231, Standard Barbell Access, 45.00, 7d overdue)
--   - Aisha Patel (+919880177342, Olympic Conditioning, 65.00, 3d overdue)
--   - Julian Cruz (+919820144510, Monthly Standard, 65.00, 1d overdue)
-- Active Members (sorted by days left):
--   - Aaron Brooks (+919811123456, Barbell Pro, 85.00, expires in 4d)
--   - Diana Prince (+919811123457, Monthly Standard, 65.00, expires in 12d)
--   - Beatrice Wong (+919811123458, Strength Basic, 65.00, expires in 14d)
--   - Carlos Mendez (+919811123459, Personal Elite, 120.00, expires in 20d)
--   - Ethan Hunt (+919811123460, Monthly Standard, 65.00, expires in 22d)

select 'Demo seed template ready. Use lib/core/data/demo_seed.json or reset-demo-data Edge Function to customize anytime.' as info;
