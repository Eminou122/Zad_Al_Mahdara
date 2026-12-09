begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(30);

-- now() is fixed inside this transaction, so lock times can be compared exactly.
insert into profiles(display_name,phone_number,phone_masked,pin_hash,is_admin,is_active) values
 ('051 lockout','00000051','00****51',crypt('2468',gen_salt('bf',8)),false,true);

create temporary view t051 as
  select failed_login_count as n, locked_until as lock from profiles where phone_number = '00000051';

create temporary table generic051 as
  select jsonb_build_object('ok', false, 'error', 'INVALID_CREDENTIALS') as v;

-- ─── login_student escalation ───────────────────────────────────────────────
do $$ begin
  perform public.login_student('00000051','1357');
  perform public.login_student('00000051','1357');
  perform public.login_student('00000051','1357');
  perform public.login_student('00000051','1357');
end $$;
select is((select n from t051), 4, 'four failures are counted');
select ok((select lock is null from t051), 'four failures do not lock');

select is(public.login_student('00000051','1357'), (select v from generic051), 'fifth failure stays generic');
select is((select lock from t051), now() + interval '5 minutes', 'fifth failure locks for 5 minutes');

select is(public.login_student('00000051','2468'), (select v from generic051), 'correct PIN during lock stays generic');
select is((select n from t051), 5, 'attempts during an active lock are not counted');
select is((select count(*) from app_sessions s join profiles p on p.id = s.profile_id where p.phone_number = '00000051'),
  0::bigint, 'no session is created while locked');

update profiles set locked_until = now() - interval '1 second' where phone_number = '00000051';
do $$ begin perform public.login_student('00000051','1357'); end $$;
select is((select n from t051), 6, 'expired lock does not reset the counter');
select is((select lock from t051), now() + interval '10 minutes', 'sixth failure locks for 10 minutes');

update profiles set locked_until = now() - interval '1 second' where phone_number = '00000051';
do $$ begin perform public.login_student('00000051','1357'); end $$;
select is((select lock from t051), now() + interval '20 minutes', 'seventh failure locks for 20 minutes');

update profiles set failed_login_count = 12, locked_until = now() - interval '1 second' where phone_number = '00000051';
do $$ begin perform public.login_student('00000051','1357'); end $$;
select is((select lock from t051), now() + interval '1280 minutes', 'thirteenth failure locks for 1280 minutes');

update profiles set failed_login_count = 13, locked_until = now() - interval '1 second' where phone_number = '00000051';
do $$ begin perform public.login_student('00000051','1357'); end $$;
select is((select lock from t051), now() + interval '24 hours', 'fourteenth failure reaches the 24 hour cap');

update profiles set failed_login_count = 100, locked_until = now() - interval '1 second' where phone_number = '00000051';
do $$ begin perform public.login_student('00000051','1357'); end $$;
select is((select lock from t051), now() + interval '24 hours', 'cap holds for large counts');
select is((select n from t051), 101, 'large counts keep counting');

select is(public.login_student('00000051','246800'), (select v from generic051), 'PINs stay exactly 4 digits');

update profiles set locked_until = now() - interval '1 second' where phone_number = '00000051';
create temporary table login051 as select public.login_student('00000051','2468') as r;
select ok((select r ? 'session_token' from login051), 'correct PIN after lock expiry succeeds');
select is((select n from t051), 0, 'successful login clears the counter');
select ok((select lock is null from t051), 'successful login clears the lock');

-- ─── change_my_pin shares the escalation ────────────────────────────────────
do $$ declare t text := (select r->>'session_token' from login051); begin
  perform public.change_my_pin(t,'1357','1111');
  perform public.change_my_pin(t,'1357','1111');
  perform public.change_my_pin(t,'1357','1111');
  perform public.change_my_pin(t,'1357','1111');
end $$;
select is((select n from t051), 4, 'change_my_pin failures share the counter');
select is(public.change_my_pin((select r->>'session_token' from login051),'1357','1111')->>'message',
  'incorrect current pin', 'change_my_pin fifth failure keeps its message');
select is((select lock from t051), now() + interval '5 minutes', 'change_my_pin fifth failure locks for 5 minutes');
select is(public.change_my_pin((select r->>'session_token' from login051),'2468','1111')->>'message',
  'account temporarily locked', 'change_my_pin is blocked while locked');

update profiles set failed_login_count = 13, locked_until = now() - interval '1 second' where phone_number = '00000051';
do $$ begin perform public.change_my_pin((select r->>'session_token' from login051),'1357','1111'); end $$;
select is((select lock from t051), now() + interval '24 hours', 'change_my_pin escalates instead of a flat 5 minutes');

-- ─── completed PIN reset clears the escalation ──────────────────────────────
insert into pin_reset_requests(profile_id,status,code_hash,code_expires_at,issued_at)
  select id,'code_issued',crypt('12345678',gen_salt('bf',8)),now() + interval '5 minutes',now()
  from profiles where phone_number = '00000051';
select is(public.complete_pin_reset(
  (select r.id from pin_reset_requests r join profiles p on p.id = r.profile_id where p.phone_number = '00000051'),
  '12345678','1111','1111')->>'ok', 'true', 'PIN reset succeeds while locked');
select is((select n from t051), 0, 'PIN reset clears the counter');
select ok((select lock is null from t051), 'PIN reset clears the lock');

-- ─── privileges ──────────────────────────────────────────────────────────────
select is(
  (select count(*) from pg_proc p,
     lateral aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) acl
   where p.oid = 'public.record_failed_pin_attempt(uuid)'::regprocedure
     and acl.grantee = 0 and acl.privilege_type = 'EXECUTE'),
  0::bigint, 'PUBLIC cannot execute record_failed_pin_attempt');
select ok(not has_function_privilege('anon','public.record_failed_pin_attempt(uuid)','EXECUTE'),
  'anon cannot execute record_failed_pin_attempt');
select ok(not has_function_privilege('authenticated','public.record_failed_pin_attempt(uuid)','EXECUTE'),
  'authenticated cannot execute record_failed_pin_attempt');
select ok(has_function_privilege('anon','public.change_my_pin(text,text,text)','EXECUTE'),
  'anon can still execute change_my_pin');

select * from finish();
rollback;
