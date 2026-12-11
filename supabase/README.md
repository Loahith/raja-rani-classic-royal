# Supabase Configuration Guide — RAJA RANI : CLASSIC ROYAL (Stage 5)

This guide documents the Supabase authentication and database setup for Stage 5 player profiles.

---

## 1. Prerequisites
1. Create a project at [supabase.com](https://supabase.com).
2. Note your **Project URL** (`https://<project-ref>.supabase.co`) and **anon/public key** from **Project Settings -> API**.
3. **Never expose the service_role secret key in the mobile/web app.**

---

## 2. Database Migration
Run the SQL migration located in `supabase/migrations/20261130000001_create_profiles.sql` either:
- In the Supabase Dashboard: Go to **SQL Editor**, paste the SQL script, and click **Run**.
- Or via Supabase CLI:
  ```bash
  supabase db push
  ```

### What this migration creates:
- **`public.profiles` table:**
  - `id` (UUID, primary key referencing `auth.users(id)` ON DELETE CASCADE)
  - `username` (Text, unique, 3-24 characters, alphanumeric + underscore)
  - `display_name` (Text, 1-32 characters)
  - `avatar_id` (Text, references avatar ID e.g. `'raja'`, `'tom'`, etc.)
  - `created_at` (Timestamptz with UTC default)
  - `updated_at` (Timestamptz, automatically refreshed on UPDATE)
- **Row Level Security (RLS) Policies:**
  - `SELECT`: Publicly readable by all players.
  - `INSERT`: Only allowed if `auth.uid() = id`.
  - `UPDATE`: Only allowed if `auth.uid() = id`.
- **Database Triggers:**
  - `on_auth_user_created`: Automatically creates a initial profile row when a user signs up.
  - `on_profiles_updated_at`: Automatically updates `updated_at` on every row modification.

---

## 3. Flutter Configuration
Configure the Supabase credentials via:
1. Compile-time environment flags:
   ```bash
   flutter run --dart-define=SUPABASE_URL=https://your-project.supabase.co --dart-define=SUPABASE_ANON_KEY=your-anon-key
   ```
2. Or by configuring `lib/core/config/supabase_config.dart`.

If credentials are not yet configured or if the device is offline:
- The app operates gracefully in **Offline Guest Mode**.
- Local Pass & Play and all Stage 1–4 gameplay remains 100% accessible without needing network access or account creation.
