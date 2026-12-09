-- Fix: team messaging failed with 'column reference "name" is ambiguous'.
--
-- send_team_leader_message (member -> leader) and leader_reply_team_message
-- declare a PL/pgSQL variable `name`, so the unqualified
-- `select name into team_name from public.teams` clashed with teams.name.
-- Bodies are copied from 047 unchanged except that lookup, now `t.name`.
-- CREATE OR REPLACE keeps the existing owner and grants from 047.

create or replace function public.send_team_leader_message(p_session_token text,p_team_id uuid,p_body text)
returns jsonb language plpgsql security definer set search_path='public','extensions' as $$
declare me uuid:=public.current_profile_id_from_session(p_session_token); leader uuid; body text:=nullif(trim(coalesce(p_body,'')), ''); c public.team_conversations%rowtype; m public.team_messages%rowtype; name text; team_name text;
begin
  if body is null or length(body)>2000 then raise exception 'لا يمكن إرسال رسالة فارغة'; end if;
  select * into c from public.team_conversations where team_id=p_team_id and member_profile_id=me and origin='join_request' and archived_at is null;
  if found then
    insert into public.team_messages(conversation_id,sender_profile_id,body) values(c.id,me,body) returning * into m; update public.team_conversations set updated_at=m.created_at where id=c.id; select display_name into name from public.profiles where id=me;
    perform public.create_notification_internal(p_recipient_profile_id=>c.join_leader_profile_id,p_type=>'team_message',p_title=>'طلب انضمام إلى الفريق',p_body=>coalesce(name,'متقدم')||' أرسل رسالة جديدة',p_team_id=>p_team_id,p_action_type=>'open_team_conversation',p_action_payload=>jsonb_build_object('team_id',p_team_id,'conversation_id',c.id),p_dedupe_key=>'team_message:'||m.id::text);
    return jsonb_build_object('conversation',jsonb_build_object('id',c.id,'team_id',p_team_id,'member_profile_id',me),'message',jsonb_build_object('id',m.id,'conversation_id',c.id,'sender_profile_id',me,'sender_name',name,'sender_role','member','body',m.body,'created_at',m.created_at,'is_read',true));
  end if;
  if not exists(select 1 from public.teams where id=p_team_id and is_active=true) then raise exception 'team not found'; end if;
  if not exists(select 1 from public.team_members where team_id=p_team_id and profile_id=me and is_active=true and removed_at is null) then raise exception 'ليست لديك عضوية فعالة في هذا الفريق'; end if;
  leader:=public.current_team_leader_profile_id(p_team_id); if leader is null then raise exception 'لا يوجد قائد حالي لهذا الفريق'; end if; if me=leader then raise exception 'قائد الفريق لا يمكنه استخدام هذه الوظيفة؛ استخدم الرد على رسائل الأعضاء'; end if;
  insert into public.team_conversations(team_id,member_profile_id) values(p_team_id,me) on conflict(team_id,member_profile_id) do update set updated_at=now() returning * into c;
  insert into public.team_messages(conversation_id,sender_profile_id,body) values(c.id,me,body) returning * into m; update public.team_conversations set updated_at=m.created_at where id=c.id; select display_name into name from public.profiles where id=me; select t.name into team_name from public.teams t where t.id=p_team_id;
  if exists(select 1 from public.profiles where id=leader and is_active=true) then perform public.create_notification_internal(p_recipient_profile_id=>leader,p_type=>'team_message',p_title=>'رسالة جديدة من عضو الفريق',p_body=>coalesce(name,'أحد الأعضاء')||' أرسل رسالة في فريق '||team_name,p_team_id=>p_team_id,p_action_type=>'open_team_conversation',p_action_payload=>jsonb_build_object('team_id',p_team_id,'conversation_id',c.id),p_dedupe_key=>'team_message:'||m.id::text); end if;
  return jsonb_build_object('conversation',jsonb_build_object('id',c.id,'team_id',p_team_id,'member_profile_id',me),'message',jsonb_build_object('id',m.id,'conversation_id',c.id,'sender_profile_id',me,'sender_name',name,'sender_role','member','body',m.body,'created_at',m.created_at,'is_read',true));
end $$;

create or replace function public.leader_reply_team_message(p_session_token text,p_conversation_id uuid,p_body text)
returns jsonb language plpgsql security definer set search_path='public','extensions' as $$
declare me uuid:=public.current_profile_id_from_session(p_session_token); body text:=nullif(trim(coalesce(p_body,'')), ''); c public.team_conversations%rowtype; m public.team_messages%rowtype; name text; team_name text;
begin
  select * into c from public.team_conversations where id=p_conversation_id and archived_at is null; if not found then raise exception 'conversation not found'; end if;
  if body is null or length(body)>2000 then raise exception 'لا يمكن إرسال رسالة فارغة'; end if;
  if c.origin='join_request' then
    if c.join_leader_profile_id is distinct from me then raise exception 'القائد المعيّن فقط يمكنه الرد على هذه المحادثة'; end if;
  else
    if not exists(select 1 from public.teams where id=c.team_id and is_active=true) then raise exception 'team not found'; end if;
    if public.current_team_leader_profile_id(c.team_id) is distinct from me then raise exception 'القائد الحالي فقط يمكنه الرد على هذه المحادثة'; end if;
    if not exists(select 1 from public.team_members where team_id=c.team_id and profile_id=c.member_profile_id and is_active=true and removed_at is null) then raise exception 'العضو لم يعد ضمن الفريق؛ لا يمكن إرسال رد جديد'; end if;
  end if;
  insert into public.team_messages(conversation_id,sender_profile_id,body) values(c.id,me,body) returning * into m; update public.team_conversations set updated_at=m.created_at where id=c.id; select display_name into name from public.profiles where id=me; select t.name into team_name from public.teams t where t.id=c.team_id;
  perform public.create_notification_internal(p_recipient_profile_id=>c.member_profile_id,p_type=>'team_message_reply',p_title=>case when c.origin='join_request' then 'رد على طلب الانضمام' else 'رد جديد من قائد الفريق' end,p_body=>coalesce(name,'قائد الفريق')||' رد عليك في فريق '||team_name,p_team_id=>c.team_id,p_action_type=>'open_team_conversation',p_action_payload=>jsonb_build_object('team_id',c.team_id,'conversation_id',c.id),p_dedupe_key=>'team_message:'||m.id::text);
  return jsonb_build_object('conversation',jsonb_build_object('id',c.id,'team_id',c.team_id,'member_profile_id',c.member_profile_id),'message',jsonb_build_object('id',m.id,'conversation_id',c.id,'sender_profile_id',me,'sender_name',name,'sender_role','leader','body',m.body,'created_at',m.created_at,'is_read',true));
end $$;
