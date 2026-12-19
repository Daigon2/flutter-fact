begin;
-- 025 (P70, Befund 3 der Kiosk-Prüfung): pay_level_rewards liest die Regel
-- eines Levels jetzt mit derselben Sperre, die der Claim-Trigger
-- (private.reward_cause_activation_pending) danach verlangt: for share auf
-- private.reward_cause_current.
--
-- Vorher las die Schleife die Regel ohne Sperre. Änderte
-- configure_level_reward_rule die Regel zwischen diesem Lesen und dem Eintrag
-- des Claims, fand der Trigger die gelesene Fassung nicht mehr als aktuelle,
-- und das ganze Sammeln scheiterte mit 23514. Mit der Sperre wartet die
-- Konfiguration auf das Ende der Zahlung, oder die Zahlung liest nach dem
-- Warten die neue Fassung.
--
-- Alles andere ist wortgleich mit 20261219090000_kiosk_level_rewards.sql:
-- security invoker, search_path='', dieselben Rechte. Rückweg: die Funktion
-- aus jener Migration ohne „for share of c“ wieder einspielen.
create or replace function private.pay_level_rewards(p_user uuid) returns bigint language plpgsql security invoker set search_path='' as $$
declare total_xp bigint; lv record; v_source uuid; v_claim uuid; paid bigint:=0;
begin
 if p_user is null then return 0; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('fact.reward.user:'||p_user::text,0));
 select t.xp into total_xp from app.progress_totals t where t.user_id=p_user;
 if not found then return 0; end if;
 for lv in
  select l.level,r.id as rule_id,r.coins from private.levels l
  join private.reward_cause_current c on c.cause_code='level_'||l.level::text
  join private.reward_cause_versions r on r.id=c.rule_version_id and r.active
  where l.level>=2 and l.min_xp<=total_xp
   and not exists(select 1 from private.reward_sources s where s.cause_code='level_'||l.level::text and s.command_actor=p_user)
  order by l.level
  for share of c
 loop
  insert into private.reward_sources(cause_code,source_kind,level,command_name,command_actor)
  values('level_'||lv.level::text,'level',lv.level,'reach_level',p_user) returning id into v_source;
  insert into private.reward_cause_claims(user_id,cause_code,source_id,rule_version_id)
  values(p_user,'level_'||lv.level::text,v_source,lv.rule_id) returning id into v_claim;
  insert into private.wallet_entries(user_id,kind,source_key,cause_claim_id,coin_delta) values(p_user,'reward','level_up:'||lv.level::text,v_claim,lv.coins);
  insert into app.wallet_balances(user_id,coin_balance) values(p_user,lv.coins)
  on conflict(user_id) do update set coin_balance=wallet_balances.coin_balance+excluded.coin_balance,version=wallet_balances.version+1,updated_at=clock_timestamp();
  paid:=paid+lv.coins;
 end loop;
 return paid;
end $$;
revoke execute on function private.pay_level_rewards(uuid) from public,anon,authenticated,service_role;
grant execute on function private.pay_level_rewards(uuid) to fact_runtime;
commit;
