-- Per-definition totals are returned by the existing history RPC so the
-- client never derives financial aggregates from occurrence rows.
create or replace function public.get_recurring_purchase_history(p_session_token text,p_recurring_purchase_id uuid default null,p_limit integer default 50,p_offset integer default 0)
returns jsonb language plpgsql security definer set search_path = 'public', 'extensions' as $$
declare v_profile_id uuid; v_limit int:=greatest(1,least(coalesce(p_limit,50),100)); v_offset int:=greatest(0,coalesce(p_offset,0)); v_items jsonb; v_total int; v_summaries jsonb;
begin
  v_profile_id:=public.current_profile_id_from_session(p_session_token);
  if p_recurring_purchase_id is not null and not exists(select 1 from public.recurring_purchases where id=p_recurring_purchase_id and profile_id=v_profile_id) then raise exception 'recurring purchase not found'; end if;
  select count(*) into v_total from public.recurring_purchase_occurrences o where o.profile_id=v_profile_id and (p_recurring_purchase_id is null or o.recurring_purchase_id=p_recurring_purchase_id);
  select coalesce(jsonb_agg(jsonb_build_object('occurrence_id',o.id,'recurring_purchase_id',o.recurring_purchase_id,'name',o.expected_name,'price',o.expected_price,'occurrence_date',o.occurrence_date,'status',o.status,'is_voided',o.voided_at is not null,'void_reason',o.void_reason,'voided_at',o.voided_at,'expense_id',o.expense_id,'definition_removed',rp.removed_at is not null) order by o.occurrence_date desc,o.created_at desc),'[]'::jsonb) into v_items from (select * from public.recurring_purchase_occurrences where profile_id=v_profile_id and (p_recurring_purchase_id is null or recurring_purchase_id=p_recurring_purchase_id) order by occurrence_date desc,created_at desc limit v_limit offset v_offset) o join public.recurring_purchases rp on rp.id=o.recurring_purchase_id;
  select coalesce(jsonb_object_agg(recurring_purchase_id::text,summary),'{}'::jsonb) into v_summaries from (
    select recurring_purchase_id,jsonb_build_object('completed_count',count(*),'completed_total',coalesce(sum(expected_price),0),'latest_purchase_date',max(occurrence_date)) summary
    from public.recurring_purchase_occurrences
    where profile_id=v_profile_id and status='purchased' and voided_at is null and (p_recurring_purchase_id is null or recurring_purchase_id=p_recurring_purchase_id)
    group by recurring_purchase_id
  ) s;
  return jsonb_build_object('items',v_items,'total',v_total,'limit',v_limit,'offset',v_offset,'summaries',v_summaries);
end $$;

drop function public.delete_recurring_purchase_occurrences(text,uuid[]);
create function public.delete_recurring_purchase_occurrences(p_session_token text, p_ids uuid[])
returns jsonb language plpgsql security definer set search_path='public','extensions' as $$
declare me uuid; wanted int;
begin
  me:=public.current_profile_id_from_session(p_session_token); wanted:=cardinality(p_ids); if wanted is null or wanted=0 then raise exception 'no items selected'; end if;
  if (select count(*) from public.recurring_purchase_occurrences where id=any(p_ids) and profile_id=me)<>wanted then raise exception 'purchase not found'; end if;
  delete from public.expenses e using public.recurring_purchase_occurrences o where o.id=any(p_ids) and o.profile_id=me and e.id=o.expense_id;
  delete from public.recurring_purchase_occurrences where id=any(p_ids) and profile_id=me;
  return jsonb_build_object('budget_overview',public.get_budget_overview(p_session_token),'history',public.get_recurring_purchase_history(p_session_token,null,100,0));
end $$;
revoke all on function public.delete_recurring_purchase_occurrences(text,uuid[]) from public,authenticated;
grant execute on function public.delete_recurring_purchase_occurrences(text,uuid[]) to anon;
