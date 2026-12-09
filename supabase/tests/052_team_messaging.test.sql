begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions, pgtap;
select plan(9);

insert into profiles(display_name,phone_number,phone_masked,pin_hash,is_admin,is_active) values
 ('052 leader','00000521','00****21',crypt('2468',gen_salt('bf',8)),false,true),
 ('052 member','00000522','00****22',crypt('2468',gen_salt('bf',8)),false,true),
 ('052 newcomer','00000523','00****23',crypt('2468',gen_salt('bf',8)),false,true);
insert into app_sessions(profile_id,token_hash,expires_at)
 select id,encode(digest('052-' || split_part(display_name,' ',2),'sha256'),'hex'),now()+interval '1 day'
 from profiles where display_name like '052 %';

insert into teams(name,team_type,leader_id,is_public,status)
 select '052 team','dinner',id,true,'open' from profiles where display_name='052 leader';
insert into team_members(team_id,profile_id,position,role)
 select t.id,p.id,1,'leader' from teams t join profiles p on p.display_name='052 leader' where t.name='052 team';
insert into team_members(team_id,profile_id,position,role)
 select t.id,p.id,2,'member' from teams t join profiles p on p.display_name='052 member' where t.name='052 team';

-- Member -> leader: this path failed with 'column reference "name" is ambiguous'.
select is((public.send_team_leader_message('052-member',(select id from teams where name='052 team'),'hello leader')->'message'->>'body'),'hello leader','member can message the team leader');
select ok((select body like '%052 team%' from notifications where type='team_message' and recipient_profile_id=(select id from profiles where display_name='052 leader')),'leader notification names the team');

-- Leader -> member reply: same clash.
select is((public.leader_reply_team_message('052-leader',(select c.id from team_conversations c join profiles p on p.id=c.member_profile_id where p.display_name='052 member'),'hello member')->'message'->>'sender_role'),'leader','leader can reply to a member');
select ok((select body like '%052 team%' from notifications where type='team_message_reply' and recipient_profile_id=(select id from profiles where display_name='052 member')),'member reply notification names the team');
select throws_like($$select public.leader_reply_team_message('052-member',(select c.id from team_conversations c join profiles p on p.id=c.member_profile_id where p.display_name='052 member'),'not mine')$$,'القائد الحالي فقط%','a member cannot reply as leader');

-- Join request: newcomer contacts, follows up, leader replies.
select ok((public.contact_available_team_leader('052-newcomer',(select id from teams where name='052 team'),'may I join?')->>'conversation_id') is not null,'newcomer can contact the leader');
select is((public.send_team_leader_message('052-newcomer',(select id from teams where name='052 team'),'still interested')->'message'->>'body'),'still interested','newcomer can follow up');
select is((public.leader_reply_team_message('052-leader',(select c.id from team_conversations c join profiles p on p.id=c.member_profile_id where p.display_name='052 newcomer'),'welcome')->'message'->>'body'),'welcome','leader can reply to a join request');
select is((select count(*) from team_messages m join team_conversations c on c.id=m.conversation_id join teams t on t.id=c.team_id where t.name='052 team'),5::bigint,'all messages were stored');

select * from finish(); rollback;
