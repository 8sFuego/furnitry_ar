# Address Management Migration Instructions

## Overview
The system now supports multiple addresses per user with the ability to set a default address. This replaces the single address fields in the users table.

## SQL Scripts to Run

Run these scripts in Supabase SQL Editor in order:

### 1. Create Addresses Table
Run `create_addresses_table.sql` to create the addresses table with:
- Multiple addresses per user
- Default address support (only one default per user)
- RLS policies for security
- Triggers to ensure data integrity

### 2. Migrate Existing Address Data
Run `migrate_addresses_from_users.sql` to:
- Move existing address data from users table to addresses table
- Set migrated addresses as default
- Preserve all existing address information

## Features

### Address Management
- ✅ Add multiple addresses
- ✅ Edit addresses
- ✅ Delete addresses
- ✅ Set default address
- ✅ Label addresses (Home, Work, etc.)

### Address Service
The `AddressService` provides:
- `getUserAddresses()` - Get all addresses for current user
- `getDefaultAddress()` - Get the default address
- `getAddressById()` - Get specific address
- `addAddress()` - Add new address
- `updateAddress()` - Update existing address
- `deleteAddress()` - Delete address (auto-sets new default if needed)
- `setDefaultAddress()` - Set address as default

### UI Screens
- `AddressesListScreen` - List all addresses with options to edit/delete/set default
- `AddressFormScreen` - Add or edit address form

### Navigation
Access address management from:
- Home Screen → "Manage Addresses" card
- Profile Screen → "Manage Addresses" button

## Migration Notes

### Data Preservation
- All existing address data is preserved
- Addresses are migrated as "Home" labeled addresses
- Migrated addresses are set as default

### Backward Compatibility
- The users table still has address fields for backward compatibility
- New addresses should be added through the addresses table
- Old address fields in users table can be removed later if desired

### Order Integration
When creating orders, use the default address or allow users to select from their saved addresses.

## Next Steps

1. Run the SQL scripts in Supabase
2. Test address management features
3. Update checkout flow to use addresses from addresses table
4. (Optional) Remove address fields from users table after confirming everything works

