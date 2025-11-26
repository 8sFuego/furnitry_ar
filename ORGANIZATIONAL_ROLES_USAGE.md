# Organizational Roles Usage Guide

## Overview

The organizational roles migration adds fields to your existing `users` table. You **do NOT need to create new accounts**. You just need to update existing users to assign them specific production roles.

## How It Works

### Current Structure
- Your `users` table has a `role` column with values like: `'customer'`, `'admin'`, `'production_team'`, `'quality_controller'`, `'delivery_driver'`
- The migration adds a `production_role` column for users with `role='production_team'`

### Organizational Roles (production_role field)

For users who already have `role='production_team'`, you can now assign them a specific `production_role`:

- `'head_carpenter'` - Head Carpenter
- `'carpenter'` - Carpenter  
- `'carver'` - Carver
- `'head_polisher'` - Head Polisher
- `'polisher'` - Polisher
- `'sander'` - Sander
- `'general'` - General production team member (default)

## How to Assign Roles

### Option 1: Update via SQL

```sql
-- Assign a user as Head Carpenter
UPDATE public.users 
SET production_role = 'head_carpenter',
    specialization = 'woodworking'
WHERE id = 'user-uuid-here';

-- Assign a user as Carpenter and set their supervisor (Head Carpenter)
UPDATE public.users 
SET production_role = 'carpenter',
    supervisor_id = 'head-carpenter-user-uuid-here',
    specialization = 'woodworking'
WHERE id = 'carpenter-user-uuid-here';

-- Assign a user as Carver under Head Carpenter
UPDATE public.users 
SET production_role = 'carver',
    supervisor_id = 'head-carpenter-user-uuid-here',
    specialization = 'carving'
WHERE id = 'carver-user-uuid-here';

-- Assign a user as Head Polisher
UPDATE public.users 
SET production_role = 'head_polisher',
    specialization = 'finishing'
WHERE id = 'head-polisher-user-uuid-here';

-- Assign a user as Polisher under Head Polisher
UPDATE public.users 
SET production_role = 'polisher',
    supervisor_id = 'head-polisher-user-uuid-here',
    specialization = 'polishing'
WHERE id = 'polisher-user-uuid-here';

-- Assign a user as Sander (reports to Quality Controller)
UPDATE public.users 
SET production_role = 'sander',
    specialization = 'sanding'
WHERE id = 'sander-user-uuid-here';
```

### Option 2: Update via Admin UI

You can add a UI in your admin panel to:
1. Select a user with `role='production_team'`
2. Assign them a `production_role` from a dropdown
3. Optionally assign a `supervisor_id` (another user)
4. Set their `specialization` and `department`

## Example Organizational Structure

```
User 1: role='admin' (Manager/Owner)
  ├── User 2: role='admin', production_role=NULL (Admin)
  ├── User 3: role='delivery_driver' (Driver)
  ├── User 4: role='production_team', production_role='head_carpenter', specialization='woodworking'
  │   ├── User 5: role='production_team', production_role='carpenter', supervisor_id=User4, specialization='woodworking'
  │   └── User 6: role='production_team', production_role='carver', supervisor_id=User4, specialization='carving'
  ├── User 7: role='quality_controller' (Quality Controller)
  │   └── User 8: role='production_team', production_role='sander', specialization='sanding' (reports via assignments)
  └── User 9: role='production_team', production_role='head_polisher', specialization='finishing'
      └── User 10: role='production_team', production_role='polisher', supervisor_id=User9, specialization='polishing'
```

## Querying Users by Organizational Role

```sql
-- Get all Head Carpenters
SELECT * FROM public.users 
WHERE role = 'production_team' AND production_role = 'head_carpenter';

-- Get all Carpenters supervised by a specific Head Carpenter
SELECT * FROM public.users 
WHERE role = 'production_team' 
  AND production_role = 'carpenter'
  AND supervisor_id = 'head-carpenter-user-id';

-- Get all production team members with their supervisors
SELECT 
    u.id,
    u.full_name,
    u.production_role,
    u.specialization,
    supervisor.full_name as supervisor_name
FROM public.users u
LEFT JOIN public.users supervisor ON u.supervisor_id = supervisor.id
WHERE u.role = 'production_team';
```

## Summary

- ✅ **No new accounts needed** - Just update existing users
- ✅ **Adds fields** to existing `users` table
- ✅ **Assign roles** by updating `production_role` field
- ✅ **Set hierarchy** using `supervisor_id` field
- ✅ **Track specialization** using `specialization` field

The migration is **non-destructive** - it only adds optional fields. Existing users will continue to work, and you can gradually assign organizational roles as needed.

