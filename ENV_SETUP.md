# Environment Variables Setup

## Quick Start

1. **Copy the example file:**
   ```bash
   # On Windows (PowerShell)
   Copy-Item .env.example .env
   
   # On Mac/Linux
   cp .env.example .env
   ```

2. **Edit `.env` file** and add your actual Supabase credentials:
   ```env
   SUPABASE_URL=https://your-project-id.supabase.co
   SUPABASE_ANON_KEY=your_anon_key_here
   ```

3. **Important Security Notes:**
   - ✅ The `.env` file is already in `.gitignore` - it will NOT be committed
   - ✅ Never commit your actual API keys to version control
   - ✅ The `.env.example` file is safe to commit (it only has placeholders)
   - ✅ Each developer should create their own `.env` file from `.env.example`

## How It Works

- The app loads environment variables from `.env` file using `flutter_dotenv`
- Values are accessed through `SupabaseConfig` class
- If values are missing or invalid, the app will show a clear error message

## Troubleshooting

If you see an error about missing environment variables:
1. Make sure `.env` file exists in the project root
2. Check that the variable names match exactly: `SUPABASE_URL` and `SUPABASE_ANON_KEY`
3. Ensure there are no extra spaces around the `=` sign
4. Make sure values are not wrapped in quotes (unless the value itself contains spaces)

