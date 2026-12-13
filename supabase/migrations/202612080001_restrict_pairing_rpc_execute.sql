-- Restrict pairing SECURITY DEFINER RPCs to authenticated clients.
-- PostgreSQL grants EXECUTE to PUBLIC by default when functions are created.

revoke all privileges on function public.register_sync_device(uuid, text, text)
  from public, anon;
grant execute on function public.register_sync_device(uuid, text, text)
  to authenticated;

revoke all privileges on function public.create_pairing_session(uuid)
  from public, anon;
grant execute on function public.create_pairing_session(uuid)
  to authenticated;

revoke all privileges on function public.claim_pairing_session(uuid, text, text, text, text)
  from public, anon;
grant execute on function public.claim_pairing_session(uuid, text, text, text, text)
  to authenticated;

revoke all privileges on function public.list_paired_devices(uuid)
  from public, anon;
grant execute on function public.list_paired_devices(uuid)
  to authenticated;

revoke all privileges on function public.rename_paired_device(uuid, uuid, text)
  from public, anon;
grant execute on function public.rename_paired_device(uuid, uuid, text)
  to authenticated;

revoke all privileges on function public.remove_paired_device(uuid, uuid)
  from public, anon;
grant execute on function public.remove_paired_device(uuid, uuid)
  to authenticated;
