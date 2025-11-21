# Customer Features - Database Schema Documentation

This document maps each customer use case to its corresponding database tables and SQL queries.

## Feature Mapping

### ✅ 9. REGISTER
**Status:** Already implemented
- **Table:** `customers` (from initial migration)
- **Trigger:** Auto-creates customer profile on signup

### ✅ 10. MANAGE PROFILE
**Status:** Already implemented
- **Table:** `customers`
- **Additional Tables:**
  - `user_preferences` - Stores user settings including obstacle detection toggle

### ✅ 11. BROWSE AND SEARCH FURNITURE CATALOG
**Tables:**
- `categories` - Furniture categories
- `furniture` - Product catalog with searchable fields
- **Indexes:** Full-text search on name and description

### ✅ 12. VIEW FURNITURE DETAILS
**Table:** `furniture`
- Contains all product details: price, dimensions, materials, images, etc.

### ✅ 13. VIEW FURNITURE USING AUGMENTED REALITY (AR)
**Table:** `furniture`
- `ar_model_url` - URL to AR model file (GLB/GLTF)
- `ar_scale` - JSONB for AR scaling {x, y, z}
- `ar_position_offset` - JSONB for AR positioning {x, y, z}

### ✅ 14. TOGGLE OBSTACLE DETECTION FEATURE (ON/OFF)
**Table:** `user_preferences`
- `obstacle_detection_enabled` - Boolean flag
- Auto-created when customer profile is created

### ✅ 15. SUBMIT CUSTOM FURNITURE DESIGN
**Table:** `custom_designs`
- Stores custom design submissions
- Status tracking: pending, reviewing, approved, rejected, etc.
- Links to customer and stores design files

### ✅ 16. REQUEST IF DESIRED FURNITURE IS OUT OF STOCK
**Table:** `stock_requests`
- Links customer to furniture item
- Tracks request status and quantity needed
- Admin can update status when stock arrives

### ✅ 17. MANAGE CART
**Tables:**
- `cart` - One per customer (auto-created)
- `cart_items` - Items in the cart
- Supports add, update, remove operations

### ✅ 18. MANAGE CHECK OUT
**Tables:**
- `orders` - Order header with shipping/billing info
- `order_items` - Individual items in the order
- Auto-generates unique order numbers
- Tracks order status and payment status

### ✅ 19. TRACK ORDER AND PAYMENTS
**Tables:**
- `orders` - Order tracking with status, tracking number, delivery dates
- `order_items` - Individual items in order
- `payments` - Payment records linked to orders
- Payment status: pending, paid, failed, refunded

### ✅ 20. CHAT WITH SHOP OWNER
**Tables:**
- `conversations` - Conversation threads
- `messages` - Individual messages in conversations
- Supports attachments and read/unread status
- Auto-updates last_message_at timestamp

### ✅ 21. REQUEST RETURN/REFUND
**Tables:**
- `returns` - Return request header
- `return_items` - Items being returned
- `refunds` - Refund processing records
- Tracks return status and refund status separately

### ✅ 22. RATE AND REVIEW PRODUCTS
**Table:** `reviews`
- Links customer, furniture, and optionally order_item
- Rating (1-5 stars) and review text
- Supports review images
- Tracks verified purchases
- Admin approval system

### ✅ 23. LOGOUT
**Status:** Already implemented (handled by auth service)

---

## Key Database Features

### Row Level Security (RLS)
All tables have RLS enabled with policies ensuring:
- Customers can only access their own data
- Public read access where appropriate (categories, active furniture, approved reviews)
- Secure write operations

### Automatic Features
1. **Auto-create cart** when customer is created
2. **Auto-create preferences** when customer is created
3. **Auto-generate order numbers** (format: ORD-YYYYMMDD-XXXX)
4. **Auto-update timestamps** on all tables
5. **Auto-update conversation** last_message_at when new message is added

### Indexes
Comprehensive indexing for:
- Foreign keys
- Search fields (full-text search on furniture)
- Status fields
- Customer lookups
- Order tracking

### Data Integrity
- Check constraints on prices, quantities, ratings
- Foreign key constraints with appropriate CASCADE/SET NULL
- Unique constraints where needed
- Default values for common fields

---

## Usage Examples

### Get Customer Cart
```sql
SELECT 
    ci.*,
    f.name,
    f.price,
    f.image_urls[1] as image_url
FROM cart_items ci
JOIN furniture f ON f.id = ci.furniture_id
WHERE ci.cart_id = (SELECT id FROM cart WHERE customer_id = auth.uid());
```

### Get Customer Orders
```sql
SELECT 
    o.*,
    COUNT(oi.id) as item_count
FROM orders o
LEFT JOIN order_items oi ON oi.order_id = o.id
WHERE o.customer_id = auth.uid()
GROUP BY o.id
ORDER BY o.created_at DESC;
```

### Get Furniture with Reviews
```sql
SELECT 
    f.*,
    AVG(r.rating) as average_rating,
    COUNT(r.id) as review_count
FROM furniture f
LEFT JOIN reviews r ON r.furniture_id = f.id AND r.is_approved = true
WHERE f.is_active = true
GROUP BY f.id;
```

### Search Furniture
```sql
SELECT *
FROM furniture
WHERE 
    is_active = true
    AND (
        to_tsvector('english', name) @@ plainto_tsquery('english', 'sofa')
        OR to_tsvector('english', description) @@ plainto_tsquery('english', 'sofa')
    )
ORDER BY is_featured DESC, created_at DESC;
```

---

## Next Steps

1. Run the migration in Supabase SQL Editor
2. Test RLS policies
3. Create Flutter services for each feature
4. Build UI screens for each use case
5. Implement AR integration for furniture viewing

