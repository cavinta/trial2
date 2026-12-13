# RideWise Supabase Setup Guide

## 1. Run the SQL Migrations
1. Open your Supabase project dashboard -> **SQL Editor**.
2. Paste and run [`migrations/001_initial_schema.sql`](migrations/001_initial_schema.sql).
   This creates:
   - `profiles`, `user_roles`, `aspirant_profiles`, `cyclist_profiles`, `bicycle_fitter_profiles`, and `professional_documents`
   - `handle_new_user` trigger (populates profile & role tables on `auth.users` insert)
   - `check_registration_availability`, `increment_login_count`, and `upgrade_user_roles` RPCs
   - Row Level Security (RLS) policies and table `GRANT`s on all tables
   - Private `fitter-documents` storage bucket + folder-scoped RLS policies
3. If you already ran an earlier version of `001_initial_schema.sql` and see `42501 permission denied for table profiles`, run [`migrations/002_grant_table_privileges.sql`](migrations/002_grant_table_privileges.sql) in the **SQL Editor**.

## 2. Configure Email Confirmation & Redirect URLs
RideWise uses Supabase's default **clickable confirmation/reset web links** (`{{ .ConfirmationURL }}`) — no email template edits are required.

1. Go to **Authentication -> Providers -> Email** and make sure **Confirm email** is **ON**.
2. Go to **Authentication -> URL Configuration -> Redirect URLs** and add:
   ```text
   io.ridewise://login-callback
   http://localhost:*/**
   http://127.0.0.1:*/**
   ```
   - `io.ridewise://login-callback` lets Android/iOS return directly into the RideWise app when the user taps the email confirmation or password reset link.
   - `http://localhost:*/**` and `http://127.0.0.1:*/**` allow Flutter Web local dev servers (which use dynamic ports such as `51947`) to receive auth callbacks.

> **Note on `otp_expired` links:** Supabase confirmation links are single-use. If an email security scanner pre-fetches the link or you click the link more than once, the browser URL may show `error_code=otp_expired`. If your account was already confirmed on the first hit, tap **"I've confirmed my email"** or sign in with your email and password in the app.

## 3. Add Your Project URL & Publishable Key Locally
1. Get your **Project URL** and **Publishable key** (`sb_publishable_...`) from **Project Settings -> API Keys**.
2. Copy `.env.example.json` to `../.env.json` in the project root (already gitignored):
   ```json
   {
     "SUPABASE_URL": "https://YOUR_PROJECT_REF.supabase.co",
     "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_YOUR_KEY_HERE"
   }
   ```
3. Fetch packages and run the app:
   ```bash
   flutter pub get
   flutter run --dart-define-from-file=.env.json
   ```
