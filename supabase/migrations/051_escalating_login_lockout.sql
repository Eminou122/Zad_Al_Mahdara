-- Gate AUTH-F3: escalating PIN lockout. PINs stay 4 digits.
--
-- Before: an expired lock restarted the failure window, so an attacker got
-- 5 guesses every 5 minutes forever (all 10,000 PINs in about 7 days).
-- Now: failed_login_count is cleared only by a successful login, PIN change,
-- PIN reset, or admin reactivation. From the 5th failure on, every failure
-- locks the account again, doubling the lock each time up to 24 hours:
--   failure 5 → 5 min, 6 → 10 min, 7 → 20 min … 14+ → 24 h.

create or replace function public.record_failed_pin_attempt(
  p_profile_id uuid
) returns void
language sql
security definer
set search_path = 'public', 'extensions'
as $$
  -- Right-hand side reads the pre-update row, so the count and the lock agree.
  update profiles
  set failed_login_count = failed_login_count + 1,
      locked_until = case
        when failed_login_count + 1 >= 5 then now() + least(
          interval '24 hours',
          interval '5 minutes' * (2 ^ least(failed_login_count + 1 - 5, 9))
        )
        else null
      end,
      updated_at = now()
  where id = p_profile_id;
$$;

revoke all on function public.record_failed_pin_attempt(uuid) from public, anon, authenticated;

-- login_student: identical to 038 except the wrong-PIN branch.
create or replace function public.login_student(
  p_phone_number text,
  p_pin          text
) returns jsonb
language plpgsql
security definer
set search_path = 'public', 'extensions'
as $$
declare
  v_profile      profiles%rowtype;
  v_pin_valid    boolean;
  v_token_raw    text;
  v_token_hash   text;
  -- Precomputed dummy bcrypt target. It avoids an obvious fast path for
  -- unknown accounts without looking up a real fallback identity.
  v_dummy_hash constant text := '$2a$08$engwxH0HSF5JQ7NYXnYXc.CoANat2VMLRR71aiRn8hvdSbvS3YXPy';
  v_failure constant jsonb := jsonb_build_object(
    'ok', false,
    'error', 'INVALID_CREDENTIALS'
  );
begin
  if p_phone_number !~ '^[0-9]{8}$' or p_pin !~ '^[0-9]{4}$' then
    return v_failure;
  end if;

  select * into v_profile
  from profiles
  where phone_number = p_phone_number
  for update;

  if not found then
    perform crypt(p_pin, v_dummy_hash);
    return v_failure;
  end if;

  -- Verify before the active/lock checks to reduce obvious response-time
  -- differences. This is timing mitigation, not a constant-time guarantee.
  v_pin_valid := crypt(p_pin, v_profile.pin_hash) = v_profile.pin_hash;

  if not v_profile.is_active then
    return v_failure;
  end if;

  if v_profile.locked_until is not null and v_profile.locked_until > now() then
    return v_failure;
  end if;

  if not v_pin_valid then
    perform record_failed_pin_attempt(v_profile.id);
    return v_failure;
  end if;

  update profiles
  set failed_login_count = 0,
      locked_until       = null,
      last_login_at      = now(),
      updated_at         = now()
  where id = v_profile.id;

  v_token_raw  := encode(gen_random_bytes(32), 'hex');
  v_token_hash := encode(digest(v_token_raw, 'sha256'), 'hex');

  insert into app_sessions (profile_id, token_hash, expires_at)
  values (v_profile.id, v_token_hash, now() + interval '30 days');

  return jsonb_build_object(
    'session_token', v_token_raw,
    'profile', jsonb_build_object(
      'id',           v_profile.id,
      'display_name', v_profile.display_name,
      'phone_masked', v_profile.phone_masked,
      'is_admin',     v_profile.is_admin,
      'is_active',    v_profile.is_active
    )
  );
end;
$$;

revoke execute on function public.login_student(text, text) from public;
revoke execute on function public.login_student(text, text) from authenticated;
grant execute on function public.login_student(text, text) to anon;

-- change_my_pin: identical to 018 except the wrong-current-PIN branch, which
-- now shares the escalation instead of a flat 5-minute lock that could
-- shorten an escalated one.
create or replace function public.change_my_pin(
  p_session_token text,
  p_current_pin   text,
  p_new_pin       text
) returns jsonb
language plpgsql
security definer
set search_path = 'public', 'extensions'
as $$
declare
  v_profile_id uuid;
  v_profile    profiles%rowtype;
  v_token_hash text;
begin
  v_profile_id := current_profile_id_from_session(p_session_token);

  select * into v_profile from profiles where id = v_profile_id;

  -- current_profile_id_from_session does not check locked_until, so a still-valid
  -- session on a locked account must be blocked here explicitly.
  if v_profile.locked_until is not null and v_profile.locked_until > now() then
    return jsonb_build_object('ok', false, 'message', 'account temporarily locked');
  end if;

  if p_current_pin !~ '^[0-9]{4}$' or p_new_pin !~ '^[0-9]{4}$' then
    return jsonb_build_object('ok', false, 'message', 'pin must be exactly 4 digits');
  end if;

  if crypt(p_current_pin, v_profile.pin_hash) <> v_profile.pin_hash then
    -- Must return (not raise) here: an uncaught exception rolls back this
    -- entire statement, including the counter update, which would silently
    -- defeat the lockout.
    perform record_failed_pin_attempt(v_profile.id);
    return jsonb_build_object('ok', false, 'message', 'incorrect current pin');
  end if;

  v_token_hash := encode(digest(p_session_token, 'sha256'), 'hex');

  update profiles
  set pin_hash            = crypt(p_new_pin, gen_salt('bf', 8)),
      failed_login_count  = 0,
      locked_until        = null,
      updated_at          = now()
  where id = v_profile.id;

  -- Keep the calling session alive; revoke every other session for this profile.
  update app_sessions
  set revoked_at = now()
  where profile_id = v_profile.id
    and revoked_at is null
    and token_hash <> v_token_hash;

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.change_my_pin(text, text, text) from public, authenticated;
grant execute on function public.change_my_pin(text, text, text) to anon;
