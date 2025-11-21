# Supabase Setup Guide

## Step 1: Create a Supabase Project

1. Go to [https://supabase.com](https://supabase.com)
2. Sign up or log in
3. Create a new project
4. Wait for the project to be fully provisioned

## Step 2: Run the SQL Migration

1. In your Supabase dashboard, go to the SQL Editor
2. Copy the contents of `supabase_migration.sql`
3. Paste and run the SQL in the SQL Editor
4. This will create:
   - `customers` table
   - Row Level Security (RLS) policies
   - Triggers for automatic profile creation
   - Indexes for performance

## Step 3: Get Your Supabase Credentials

1. In your Supabase dashboard, go to **Settings** → **API**
2. Copy your **Project URL** (looks like: `https://xxxxx.supabase.co`)
3. Copy your **anon/public key** (starts with `eyJ...`)

## Step 4: Configure Environment Variables

**Important:** For security, sensitive API keys are stored in a `.env` file that is not committed to version control.

1. Copy the example environment file:
   ```bash
   cp .env.example .env
   ```

2. Open the `.env` file and replace the placeholder values:
   ```env
   SUPABASE_URL=https://xxxxx.supabase.co
   SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
   ```

3. **Important:** The `.env` file is already in `.gitignore` and will not be committed to version control. Never commit your actual API keys!

## Step 5: Install Dependencies

Run the following command in your project directory:

```bash
flutter pub get
```

This will install all required packages including:
- `supabase_flutter` - Supabase client
- `email_validator` - Email validation
- `flutter_dotenv` - Environment variable management

## Step 6: Run the App

```bash
flutter run
```

## Features Included

✅ User registration with email and password
✅ User login with email and password
✅ Automatic customer profile creation on signup
✅ Row Level Security (RLS) for data protection
✅ Form validation
✅ Beautiful, modern UI optimized for Android

## Database Schema

The `customers` table includes:
- `id` (UUID, references auth.users)
- `email` (unique)
- `full_name`
- `phone_number`
- `address`, `city`, `state`, `postal_code`, `country`
- `avatar_url`
- `created_at`, `updated_at`

## Next Steps

After setting up authentication, you can:
1. Create a home screen for logged-in users
2. Add AR features for furniture visualization
3. Implement product browsing and shopping cart
4. Add profile management features

