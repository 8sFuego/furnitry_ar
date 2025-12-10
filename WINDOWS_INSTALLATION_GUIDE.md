# Supabase CLI Installation Guide for Windows

## ⚠️ Important

Supabase CLI **cannot** be installed via `npm install -g supabase`. The error message you saw is expected. Use one of the methods below instead.

## Installation Methods

### Method 1: Using npx (Easiest - No Installation) ⭐ **Recommended**

This method doesn't require installing anything. Just use `npx` to run commands:

```powershell
# Login
npx supabase@latest login

# Link project
npx supabase@latest link --project-ref YOUR_PROJECT_REF

# Deploy function
npx supabase@latest functions deploy proxy-model
```

**Pros:**
- ✅ No installation needed
- ✅ Always uses latest version
- ✅ Works immediately

**Cons:**
- ⚠️ Slightly slower (downloads on first use)
- ⚠️ Need to type `npx supabase@latest` each time

---

### Method 2: Using Scoop (Best for Windows)

Scoop is a package manager for Windows. Install it once, then use it for many tools.

#### Step 1: Install Scoop

Open PowerShell and run:

```powershell
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
irm get.scoop.sh | iex
```

#### Step 2: Add Supabase Bucket

```powershell
scoop bucket add supabase https://github.com/supabase/scoop-bucket.git
```

#### Step 3: Install Supabase CLI

```powershell
scoop install supabase
```

#### Step 4: Verify Installation

```powershell
supabase --version
```

**Pros:**
- ✅ Clean installation
- ✅ Easy updates: `scoop update supabase`
- ✅ Works like any other CLI tool

**Cons:**
- ⚠️ Requires installing Scoop first

---

### Method 3: Using Chocolatey

If you already have Chocolatey installed, this is straightforward.

#### Install (Run PowerShell as Administrator)

```powershell
choco install supabase
```

#### Verify Installation

```powershell
supabase --version
```

**Pros:**
- ✅ Simple if you already use Chocolatey
- ✅ Easy updates: `choco upgrade supabase`

**Cons:**
- ⚠️ Requires Administrator privileges
- ⚠️ Requires Chocolatey to be installed

---

### Method 4: Direct Download

Download the binary directly from GitHub.

1. Go to: https://github.com/supabase/cli/releases
2. Download the Windows binary (`.exe` file)
3. Extract and add to your PATH
4. Or place in a folder and use full path

**Pros:**
- ✅ No package manager needed
- ✅ Full control

**Cons:**
- ⚠️ Manual updates required
- ⚠️ Need to manage PATH yourself

---

## Quick Start (Using npx - Recommended)

Since you're on Windows and got the npm error, the easiest solution is to use `npx`:

```powershell
# 1. Login to Supabase
npx supabase@latest login

# 2. Link your project (get project ref from Dashboard → Settings → General)
npx supabase@latest link --project-ref YOUR_PROJECT_REF

# 3. Deploy the Edge Function
npx supabase@latest functions deploy proxy-model
```

That's it! No installation needed.

## Troubleshooting

### "npx: command not found"

Make sure Node.js is installed:
```powershell
node --version
npm --version
```

If not installed, download from: https://nodejs.org/

### "Execution Policy" Error (Scoop)

If you get an execution policy error when installing Scoop:

```powershell
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
```

### "Access Denied" Error (Chocolatey)

Run PowerShell as Administrator when using Chocolatey.

## Recommendation

For your use case, **Method 1 (npx)** is the easiest:
- No installation needed
- Works immediately
- Always uses latest version
- Just prefix commands with `npx supabase@latest`

If you plan to use Supabase CLI frequently, consider **Method 2 (Scoop)** for a permanent installation.

