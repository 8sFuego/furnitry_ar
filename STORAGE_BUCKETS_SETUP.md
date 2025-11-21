# Supabase Storage Buckets Setup Guide

This document lists all the storage buckets required for the customer features in the FurniTry AR application.

## Required Storage Buckets

### 1. **payment-proofs**
- **Purpose**: Store payment proof images uploaded by customers during checkout
- **Used in**: Checkout Screen (Feature #18: MANAGE CHECK OUT)
- **Folder structure**: `proofs/`
- **File naming**: `{timestamp}_{filename}`
- **Access**: Private (only authenticated users can upload, admins can view)
- **Setup**:
  ```sql
  -- In Supabase Dashboard > Storage:
  -- 1. Create bucket named "payment-proofs"
  -- 2. Set to Private
  -- 3. Add policy: Allow authenticated users to upload
  -- 4. Add policy: Allow admins to read
  ```

### 2. **return-images**
- **Purpose**: Store images uploaded by customers when requesting returns/refunds
- **Used in**: Return Request Screen (Feature #21: REQUEST RETURN/REFUND)
- **Folder structure**: `returns/`
- **File naming**: `{timestamp}_{filename}`
- **Access**: Private (only authenticated users can upload, admins can view)
- **Setup**:
  ```sql
  -- In Supabase Dashboard > Storage:
  -- 1. Create bucket named "return-images"
  -- 2. Set to Private
  -- 3. Add policy: Allow authenticated users to upload
  -- 4. Add policy: Allow admins to read
  ```

### 3. **review-images**
- **Purpose**: Store images uploaded by customers in product reviews
- **Used in**: Review Form Screen (Feature #22: RATE AND REVIEW PRODUCTS)
- **Folder structure**: `reviews/`
- **File naming**: `{timestamp}_{filename}`
- **Access**: Public (approved reviews should be viewable by everyone)
- **Setup**:
  ```sql
  -- In Supabase Dashboard > Storage:
  -- 1. Create bucket named "review-images"
  -- 2. Set to Public (or Private with public read policy)
  -- 3. Add policy: Allow authenticated users to upload
  -- 4. Add policy: Allow public read access
  ```

### 4. **custom-designs**
- **Purpose**: Store design files/images uploaded by customers for custom furniture designs
- **Used in**: Custom Design Form Screen (Feature #15: SUBMIT CUSTOM FURNITURE DESIGN)
- **Folder structure**: `designs/`
- **File naming**: `{timestamp}_{filename}`
- **Access**: Private (only customer and admins can view)
- **Setup**:
  ```sql
  -- In Supabase Dashboard > Storage:
  -- 1. Create bucket named "custom-designs"
  -- 2. Set to Private
  -- 3. Add policy: Allow authenticated users to upload
  -- 4. Add policy: Allow users to view their own files
  -- 5. Add policy: Allow admins to view all files
  ```

## Optional Storage Buckets (Future Use)

### 5. **furniture-images** (Optional - if not using external CDN)
- **Purpose**: Store furniture product images
- **Used in**: Admin features (MANAGE FURNITURE CATALOG)
- **Access**: Public
- **Note**: Currently, furniture images are stored as URLs in the database. If you want to upload directly to Supabase, you'll need this bucket.

### 6. **profile-avatars** (Optional - if implementing avatar uploads)
- **Purpose**: Store customer profile pictures
- **Used in**: Profile Screen (Feature #10: MANAGE PROFILE)
- **Access**: Public (or Private with public read)
- **Note**: Currently not implemented, but can be added later.

### 7. **chat-attachments** (Optional - if implementing file attachments in chat)
- **Purpose**: Store file attachments in chat messages
- **Used in**: Chat Screen (Feature #20: CHAT WITH SHOP OWNER)
- **Access**: Private
- **Note**: Currently, chat only supports text messages. If you want to add file attachments, you'll need this bucket.

## Storage Bucket Setup Instructions

### Step 1: Create Buckets in Supabase Dashboard

1. Go to your Supabase project dashboard
2. Navigate to **Storage** in the left sidebar
3. Click **"New bucket"** for each bucket listed above
4. Enter the bucket name exactly as specified
5. Choose **Public** or **Private** based on the access requirements above

### Step 2: Set Up Storage Policies

For each bucket, you'll need to set up Row Level Security (RLS) policies. Here are example policies:

#### For Private Buckets (payment-proofs, return-images, custom-designs):

```sql
-- Allow authenticated users to upload files
CREATE POLICY "Users can upload files"
ON storage.objects FOR INSERT
TO authenticated
WITH CHECK (bucket_id = 'bucket-name' AND auth.uid()::text = (storage.foldername(name))[1]);

-- Allow users to view their own files
CREATE POLICY "Users can view own files"
ON storage.objects FOR SELECT
TO authenticated
USING (bucket_id = 'bucket-name' AND auth.uid()::text = (storage.foldername(name))[1]);

-- Allow admins to view all files (adjust role check as needed)
CREATE POLICY "Admins can view all files"
ON storage.objects FOR SELECT
TO authenticated
USING (bucket_id = 'bucket-name' AND EXISTS (
  SELECT 1 FROM public.admins WHERE id = auth.uid()
));
```

#### For Public Buckets (review-images):

```sql
-- Allow authenticated users to upload
CREATE POLICY "Users can upload review images"
ON storage.objects FOR INSERT
TO authenticated
WITH CHECK (bucket_id = 'review-images');

-- Allow public read access
CREATE POLICY "Public can view review images"
ON storage.objects FOR SELECT
TO public
USING (bucket_id = 'review-images');
```

### Step 3: Verify Bucket Access

After creating buckets and policies, test that:
1. Authenticated users can upload files
2. Files are accessible via the public URLs returned
3. Private buckets restrict access appropriately

## File Size Limits

Consider setting file size limits for each bucket:
- **payment-proofs**: Max 5MB per file
- **return-images**: Max 5MB per file
- **review-images**: Max 3MB per file
- **custom-designs**: Max 10MB per file (designs may be larger)

## Summary

**Required Buckets (4):**
1. ✅ `payment-proofs` - Payment proof images
2. ✅ `return-images` - Return request images
3. ✅ `review-images` - Product review images
4. ✅ `custom-designs` - Custom design files

**Optional Buckets (3):**
- `furniture-images` - Product images (if not using external CDN)
- `profile-avatars` - User profile pictures
- `chat-attachments` - Chat file attachments

---

**Note**: Make sure to create these buckets before testing the features that use them, otherwise image uploads will fail.

