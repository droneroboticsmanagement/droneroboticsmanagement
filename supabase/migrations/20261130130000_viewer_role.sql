insert into public.roles (org_id, code, name)
select id, 'viewer', 'Solo lectura'
from public.organizations
on conflict (org_id, code) do nothing;

delete from public.role_permissions rp
using public.roles r
where rp.org_id = r.org_id
  and rp.role_id = r.id
  and r.code = 'viewer';

insert into public.role_permissions (org_id, role_id, permission_code)
select r.org_id, r.id, p.code
from public.roles r
join public.permissions p
  on p.code in (
    'assets.read',
    'operations.read',
    'maintenance.read',
    'inventory.read',
    'reports.read'
  )
where r.code = 'viewer'
on conflict do nothing;
