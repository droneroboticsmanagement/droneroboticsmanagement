create function public.delete_asset_with_history(p_org_id uuid, p_asset_id uuid)
returns text[]
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  asset_row public.assets%rowtype;
  operation_row record;
  maintenance_ids uuid[];
  document_paths text[];
  operation_paths text[];
begin
  if auth.uid() is null or not public.has_org_permission(p_org_id, 'assets.manage') then
    raise exception 'Not authorized to delete assets for this organization';
  end if;

  select * into asset_row
  from public.assets
  where id = p_asset_id and org_id = p_org_id
  for update;
  if not found then
    raise exception 'Asset was not found';
  end if;

  if exists (
    select 1
    from public.operation_assets
    where asset_id = p_asset_id
      and org_id = p_org_id
      and returned_at is null
  ) then
    raise exception 'Return this asset from its open operation before deleting it';
  end if;

  perform aa.id
  from public.asset_assignments aa
  where aa.org_id = p_org_id
    and (aa.asset_id = p_asset_id or aa.assigned_asset_id = p_asset_id)
  order by aa.id
  for update;

  perform oa.id
  from public.operation_assets oa
  where oa.org_id = p_org_id
    and oa.asset_id = p_asset_id
  order by oa.id
  for update;

  perform mr.id
  from public.maintenance_records mr
  where mr.org_id = p_org_id
    and mr.asset_id = p_asset_id
  order by mr.id
  for update;

  select coalesce(array_agg(mr.id), array[]::uuid[])
  into maintenance_ids
  from public.maintenance_records mr
  where mr.org_id = p_org_id
    and mr.asset_id = p_asset_id;

  select coalesce(array_agg(distinct paths.path), array[]::text[])
  into document_paths
  from (
    select d.storage_path as path
    from public.documents d
    where d.org_id = p_org_id
      and (
        d.asset_id = p_asset_id
        or d.maintenance_record_id = any(maintenance_ids)
      )
    union
    select asset_row.purchase_document_path
    where asset_row.purchase_document_path is not null
  ) paths;

  perform set_config('app.allow_operation_history_delete', 'on', true);

  for operation_row in
    select distinct oa.operation_id
    from public.operation_assets oa
    where oa.org_id = p_org_id
      and oa.asset_id = p_asset_id
      and not exists (
        select 1
        from public.operation_assets other_oa
        where other_oa.org_id = oa.org_id
          and other_oa.operation_id = oa.operation_id
          and other_oa.asset_id <> p_asset_id
      )
    order by oa.operation_id
  loop
    operation_paths := public.delete_operation_with_history(p_org_id, operation_row.operation_id);
    document_paths := document_paths || coalesce(operation_paths, array[]::text[]);
  end loop;

  delete from public.flight_logs
  where org_id = p_org_id and drone_asset_id = p_asset_id;

  delete from public.operation_assets
  where org_id = p_org_id and asset_id = p_asset_id;

  delete from public.asset_assignments
  where org_id = p_org_id
    and (asset_id = p_asset_id or assigned_asset_id = p_asset_id);

  delete from public.documents
  where org_id = p_org_id
    and (
      asset_id = p_asset_id
      or maintenance_record_id = any(maintenance_ids)
    );

  update public.inventory_movements
  set asset_id = case when asset_id = p_asset_id then null else asset_id end,
      maintenance_record_id = case
        when maintenance_record_id = any(maintenance_ids) then null
        else maintenance_record_id
      end
  where org_id = p_org_id
    and (
      asset_id = p_asset_id
      or maintenance_record_id = any(maintenance_ids)
    );

  delete from public.maintenance_records
  where org_id = p_org_id and asset_id = p_asset_id;

  delete from public.drone_details
  where org_id = p_org_id and asset_id = p_asset_id;

  delete from public.battery_details
  where org_id = p_org_id and asset_id = p_asset_id;

  delete from public.assets
  where org_id = p_org_id and id = p_asset_id;

  select coalesce(array_agg(distinct path order by path), array[]::text[])
  into document_paths
  from unnest(document_paths) as paths(path)
  where path is not null;

  return document_paths;
end;
$$;

revoke all on function public.delete_asset_with_history(uuid, uuid) from public, anon, authenticated;
grant execute on function public.delete_asset_with_history(uuid, uuid) to authenticated;
