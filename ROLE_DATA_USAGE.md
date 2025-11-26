# Using role_data JSONB for Organizational Roles

## Overview

Instead of separate columns, organizational roles are stored in the `role_data` JSONB column. This is more flexible and keeps all role-specific data in one place.

## Structure

For users with `role='production_team'`, the `role_data` JSONB can contain:

```json
{
  "production_role": "head_carpenter",
  "supervisor_id": "uuid-as-text",
  "specialization": "woodworking",
  "department": "woodworking"
}
```

## Valid production_role Values

- `'head_carpenter'` - Head Carpenter
- `'carpenter'` - Carpenter
- `'carver'` - Carver
- `'head_polisher'` - Head Polisher
- `'polisher'` - Polisher
- `'sander'` - Sander
- `'general'` - General production team member (default)

## How to Use

### Assign Production Role

```sql
-- Method 1: Using jsonb_build_object
UPDATE public.users 
SET role_data = COALESCE(role_data, '{}'::jsonb) || 
    jsonb_build_object(
        'production_role', 'head_carpenter',
        'specialization', 'woodworking',
        'department', 'woodworking'
    )
WHERE id = 'user-id-here';

-- Method 2: Using JSON string
UPDATE public.users 
SET role_data = COALESCE(role_data, '{}'::jsonb) || 
    '{"production_role": "carpenter", "specialization": "woodworking"}'::jsonb
WHERE id = 'user-id-here';

-- Method 3: Using helper function
SELECT set_production_role('user-id-here', 'head_carpenter');
```

### Assign Supervisor

```sql
-- Set supervisor_id (stored as text UUID)
UPDATE public.users 
SET role_data = COALESCE(role_data, '{}'::jsonb) || 
    jsonb_build_object('supervisor_id', 'supervisor-user-id'::text)
WHERE id = 'user-id-here';

-- Or using helper function
SELECT set_supervisor_id('user-id-here', 'supervisor-user-id'::uuid);
```

### Query Users by Production Role

```sql
-- Get all Head Carpenters
SELECT * FROM public.users 
WHERE role = 'production_team' 
  AND role_data->>'production_role' = 'head_carpenter';

-- Get all Carpenters supervised by a specific Head Carpenter
SELECT * FROM public.users 
WHERE role = 'production_team'
  AND role_data->>'production_role' = 'carpenter'
  AND role_data->>'supervisor_id' = 'head-carpenter-user-id';
```

### Query with Supervisor Info

```sql
-- Get production team members with their supervisor names
SELECT 
    u.id,
    u.full_name,
    u.role_data->>'production_role' as production_role,
    u.role_data->>'specialization' as specialization,
    supervisor.full_name as supervisor_name
FROM public.users u
LEFT JOIN public.users supervisor 
    ON (u.role_data->>'supervisor_id')::uuid = supervisor.id
WHERE u.role = 'production_team';
```

### Update Multiple Fields at Once

```sql
UPDATE public.users 
SET role_data = COALESCE(role_data, '{}'::jsonb) || 
    jsonb_build_object(
        'production_role', 'carpenter',
        'supervisor_id', 'head-carpenter-id'::text,
        'specialization', 'woodworking',
        'department', 'woodworking'
    )
WHERE id = 'user-id-here';
```

## Advantages

✅ **Flexible** - Easy to add new fields without schema changes  
✅ **Consolidated** - All role data in one place  
✅ **No schema changes** - Works with existing `role_data` column  
✅ **Indexed** - GIN index for efficient JSONB queries  

## Notes

⚠️ **No Foreign Key** - `supervisor_id` is stored as text, so no referential integrity  
⚠️ **Type Safety** - Need to cast UUID strings when joining  
⚠️ **Query Syntax** - Use `role_data->>'field'` for text values, `role_data->'field'` for JSONB

## Migration from Separate Columns

If you have existing `production_role`, `supervisor_id`, `specialization`, `department` columns and want to migrate to `role_data`, uncomment the migration section in the SQL file.

