# IPROG SMS Integration Setup

This guide explains how to set up IPROG SMS for sending security codes via SMS in the password reset flow.

## Prerequisites

1. **IPROG SMS Account**: Sign up at [https://www.iprogsms.com/](https://www.iprogsms.com/)
2. **API Token**: Get your API token from your IPROG SMS account dashboard

## Setup Steps

### 1. Add API Token to Environment Variables

Add the following to your `.env` file:

```env
IPROGSMS_API_TOKEN=your_api_token_here
IPROGSMS_API_URL=https://sms.iprogtech.com/send
```

**Note**: The API URL is optional and defaults to `https://sms.iprogtech.com/send` if not specified. 
If you encounter 502 Bad Gateway errors, the SMS service may be temporarily down. 
You can still test the password reset flow in debug mode as the code will be displayed on screen.

### 2. Create Database Table

Run the SQL migration file to create the `password_reset_codes` table:

1. Go to your Supabase dashboard
2. Navigate to SQL Editor
3. Run the contents of `supabase_security_codes_migration.sql`

This creates:
- `password_reset_codes` table to store temporary security codes
- Indexes for faster lookups
- Row Level Security policies
- Cleanup function for expired codes

### 3. Install Dependencies

The `http` package has been added to `pubspec.yaml`. Run:

```bash
flutter pub get
```

## How It Works

1. **User requests password reset via security code**:
   - Enters their email address
   - System looks up their phone number from the database

2. **Code generation and storage**:
   - A 6-digit security code is generated
   - Code is stored in the database with 10-minute expiration
   - Code is sent via SMS using IPROG SMS

3. **Code verification**:
   - User enters the code they received
   - System verifies the code against the database
   - Code is deleted after successful verification

4. **Password reset**:
   - After code verification, user can set a new password
   - Currently uses email reset flow as fallback
   - Future: Can be enhanced with direct password update

## Phone Number Format

IPROG SMS expects Philippine phone numbers in the format: `09XXXXXXXXX` (11 digits starting with 0).

The service automatically formats:
- `+639XXXXXXXXX` → `09XXXXXXXXX`
- `639XXXXXXXXX` → `09XXXXXXXXX`
- `9XXXXXXXXX` → `09XXXXXXXXX`

## Important Notes

1. **Phone Number Required**: Users must have a phone number in their profile to use security code reset
2. **Philippine Numbers Only**: IPROG SMS works exclusively with Philippine phone numbers
3. **Code Expiration**: Security codes expire after 10 minutes
4. **One-Time Use**: Codes are deleted after successful verification

## Testing

1. Ensure a user has a phone number in their profile
2. Go to Forgot Password → Reset via Security Code
3. Enter the user's email
4. Click "Generate Security Code"
5. Check the phone for the SMS
6. Enter the code to verify
7. Set new password

## Troubleshooting

- **"SMS service not configured"**: Make sure `IPROGSMS_API_TOKEN` is set in `.env`
- **"Phone number not found"**: User needs to add a phone number to their profile
- **"Invalid phone number format"**: Ensure phone number is in Philippine format (09XXXXXXXXX)
- **"Failed to send SMS"**: Check your IPROG SMS account balance and API token

