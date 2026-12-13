-- Preserve the specific expired-invitation result for clients.
-- The scheduled cleanup remains responsible for removing expired rows.
create or replace function public.claim_pairing_session(
  p_device_uuid uuid,
  p_device_name text,
  p_platform text,
  p_token text default null,
  p_pairing_code text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_pairing public.pairing_tokens%rowtype;
  v_current_group uuid;
  v_old_group uuid;
  v_other_devices integer;
begin
  if auth.uid() is null then raise exception 'authentication required'; end if;

  insert into public.pairing_attempts (auth_user_id) values (auth.uid());
  if (
    select count(*) from public.pairing_attempts
    where auth_user_id = auth.uid()
      and attempted_at > now() - interval '5 minutes'
  ) > 8 then
    return jsonb_build_object('error', 'too_many_attempts');
  end if;

  if nullif(trim(coalesce(p_token, '')), '') is not null then
    select * into v_pairing from public.pairing_tokens
    where token_hash = extensions.digest(trim(p_token), 'sha256')
    for update;
  elsif coalesce(p_pairing_code, '') ~ '^[0-9]{6}$' then
    select * into v_pairing from public.pairing_tokens
    where pairing_code = p_pairing_code
    for update;
  else
    return jsonb_build_object('error', 'invalid_pairing');
  end if;

  if v_pairing.token_hash is null then
    return jsonb_build_object('error', 'invalid_pairing');
  end if;
  if v_pairing.expires_at <= now() then
    delete from public.pairing_tokens where token_hash = v_pairing.token_hash;
    return jsonb_build_object('error', 'pairing_expired');
  end if;
  if v_pairing.consumed_at is not null then
    return jsonb_build_object('error', 'invalid_pairing');
  end if;

  select group_uuid into v_current_group
  from public.paired_devices
  where device_uuid = p_device_uuid
    and auth_user_id = auth.uid()
    and removed_at is null;

  if v_current_group = v_pairing.group_uuid then
    return jsonb_build_object('error', 'already_paired');
  end if;

  if v_current_group is not null then
    select count(*) into v_other_devices
    from public.paired_devices
    where group_uuid = v_current_group
      and device_uuid <> p_device_uuid
      and removed_at is null;
    if v_other_devices > 0 then
      return jsonb_build_object('error', 'already_in_shared_group');
    end if;
    v_old_group := v_current_group;
  end if;

  insert into public.paired_devices (
    device_uuid, group_uuid, auth_user_id, device_name, platform, paired_at
  ) values (
    p_device_uuid, v_pairing.group_uuid, auth.uid(), trim(p_device_name),
    trim(p_platform), now()
  )
  on conflict (device_uuid) do update set
    group_uuid = excluded.group_uuid,
    auth_user_id = excluded.auth_user_id,
    device_name = case
      when public.paired_devices.name_is_custom
        then public.paired_devices.device_name
      else excluded.device_name
    end,
    name_is_custom = public.paired_devices.name_is_custom,
    platform = excluded.platform,
    paired_at = excluded.paired_at,
    removed_at = null;

  update public.markers set group_uuid = v_pairing.group_uuid where owner_id = auth.uid();
  update public.measurements set group_uuid = v_pairing.group_uuid where owner_id = auth.uid();
  update public.favorites set group_uuid = v_pairing.group_uuid where owner_id = auth.uid();
  update public.settings set group_uuid = v_pairing.group_uuid where owner_id = auth.uid();

  update public.pairing_tokens
  set consumed_at = now(), consumed_by_device_uuid = p_device_uuid
  where token_hash = v_pairing.token_hash;

  if v_old_group is not null and v_old_group <> v_pairing.group_uuid then
    delete from public.sync_groups where group_uuid = v_old_group;
  end if;

  return public.pairing_group_payload(v_pairing.group_uuid, p_device_uuid);
end;
$$;

grant execute on function public.claim_pairing_session(uuid, text, text, text, text)
  to authenticated;
