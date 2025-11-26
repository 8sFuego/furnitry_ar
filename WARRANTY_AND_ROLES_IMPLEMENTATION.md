# Warranty System and Organizational Roles Implementation

This document outlines the warranty system and organizational chart roles that have been added to the FurniTry AR application.

## ✅ Completed Features

### 1. Warranty System

#### Database Migrations
- **`warranty_system_migration.sql`** - Creates warranty tracking system:
  - `warranties` table - Tracks warranty information for orders/products
  - `warranty_claims` table - Tracks customer warranty claims
  - Auto-generates warranty claim numbers (format: WC-YYYYMMDD-XXXX)
  - Auto-calculates warranty end dates
  - Row Level Security (RLS) policies for customer and admin access

- **`warranty_claims_storage_bucket_migration.sql`** - Creates storage bucket for warranty claim images

#### Services
- **`lib/services/warranty_service.dart`** - Customer warranty service:
  - Get customer warranties
  - Get warranty by ID
  - Get warranty claims
  - Create warranty claims
  - Update warranty claims (if status is 'submitted')

- **`lib/services/admin_warranty_service.dart`** - Admin warranty service:
  - Get all warranties with filters and search
  - Get all warranty claims with filters
  - Create warranties for orders
  - Update warranty status and information
  - Update warranty claim status and resolution
  - Get warranty statistics

#### Customer Screens
- **`lib/screens/warranties_list_screen.dart`** - View all customer warranties
- **`lib/screens/warranty_detail_screen.dart`** - View warranty details
- **`lib/screens/warranty_claim_form_screen.dart`** - File warranty claims with images

#### Admin Screens
- **`lib/screens/admin/warranties_management_screen.dart`** - Manage warranties and claims:
  - Two tabs: Warranties and Claims
  - Filter by status and claim type
  - Search functionality
  - Statistics dashboard
- **`lib/screens/admin/warranty_claim_detail_screen.dart`** - View and update warranty claims

#### Integration
- Added "My Warranties" menu item to customer home screen
- Added "Warranties" menu item to admin home screen
- Added routing in `main.dart`
- Added warranty claim image upload to `storage_service.dart`

### 2. Organizational Chart Roles

#### Database Migration
- **`organizational_roles_migration.sql`** - Updates production team structure:
  - Adds `role` field to `production_team` table with values:
    - `head_carpenter` - Head Carpenter
    - `carpenter` - Carpenter
    - `carver` - Carver
    - `head_polisher` - Head Polisher
    - `polisher` - Polisher
    - `sander` - Sander
    - `general` - General production team member
  - Adds `supervisor_id` field for hierarchical relationships
  - Adds `specialization` field for additional details
  - Updates `quality_controllers` table with role field

#### Organizational Structure
```
Owner
  └── Manager
      ├── Admin
      ├── Human Resource Personnel
      ├── Driver (delivery_drivers table)
      ├── Head Carpenter (production_team with role='head_carpenter')
      │   ├── Carver (production_team with role='carver', supervisor_id = head_carpenter)
      │   └── Carpenter (production_team with role='carpenter', supervisor_id = head_carpenter)
      ├── Quality Controller (quality_controllers table)
      │   └── Sander (production_team with role='sander', reports to QC via assignment)
      └── Head Polisher (production_team with role='head_polisher')
          └── Polisher (production_team with role='polisher', supervisor_id = head_polisher)
```

## 📋 Migration Order

Run these migrations in Supabase SQL Editor in this order:

1. `warranty_system_migration.sql`
2. `warranty_claims_storage_bucket_migration.sql`
3. `organizational_roles_migration.sql`

## 🎯 Features

### Warranty System Features
- ✅ Automatic warranty creation (can be triggered when order is delivered)
- ✅ Warranty period tracking (default 12 months, configurable)
- ✅ Warranty types: standard, extended, premium
- ✅ Customer can view all their warranties
- ✅ Customer can file warranty claims for:
  - Damage
  - Defects
  - Delivery issues
  - Other issues
- ✅ Image upload support for warranty claims
- ✅ Admin can manage warranties and claims
- ✅ Admin can update claim status and resolution
- ✅ Claim resolution types: repair, replacement, refund, partial refund, denied
- ✅ Statistics dashboard for admins

### Organizational Roles Features
- ✅ Specific roles for production team members
- ✅ Hierarchical structure with supervisor relationships
- ✅ Department and specialization tracking
- ✅ Backward compatible with existing production_team structure

## 🔧 Usage

### For Customers
1. Navigate to "My Warranties" from home screen
2. View all active warranties
3. Click on a warranty to see details
4. File a claim by clicking "File a Warranty Claim"
5. Upload images and provide description
6. Track claim status

### For Admins
1. Navigate to "Warranties" from admin home screen
2. View all warranties and claims
3. Filter by status and type
4. Search by order number, customer name, etc.
5. Click on a claim to view details and update status
6. Set resolution type and costs
7. Add admin notes and resolution notes

## 📝 Notes

- Warranties are automatically created when orders are delivered (implementation needed in order service)
- Warranty claim numbers are auto-generated
- Images are stored in `warranty-claims` storage bucket
- All tables have RLS policies for security
- The organizational roles are backward compatible - existing production_team members will have `role='general'` by default

