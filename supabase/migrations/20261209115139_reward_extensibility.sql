begin;
-- 007: separate provenance branch. Existing fact rules/claims/engine remain authoritative.
-- No causes, rules, claims or product bonuses are seeded or activated.
create table private.reward_causes (
 code text primary key check(code ~ '^[a-z][a-z0-9_]{2,63}$' and code not in ('discover','find')),
 source_kind text not null check(source_kind='submission'),
 command_name text not null check(command_name in ('save_submission','transition_submission','approve_new_fact_submission')),
 description text not null check(length(btrim(description)) between 1 and 2000),
 enabled boolean not null default false check(not enabled),
 unique(code,source_kind), unique(code,command_name)
);
-- First concrete non-fact source type has a real FK. Future domain types require their
-- actual FK/validator in a reviewed extension; arbitrary UUID/text is never proof.
create table private.reward_sources (
 id uuid primary key default gen_random_uuid(), cause_code text not null,
 source_kind text not null check(source_kind='submission'), submission_id uuid not null references app.fact_submissions on delete restrict,
 command_name text not null, command_actor uuid not null, command_operation uuid not null,
 created_at timestamptz not null default clock_timestamp(),
 foreign key(cause_code,source_kind) references private.reward_causes(code,source_kind) on delete restrict,
 foreign key(cause_code,command_name) references private.reward_causes(code,command_name) on delete restrict,
 foreign key(command_actor,command_operation) references private.command_receipts(actor_id,operation_id) on delete restrict,
 unique(cause_code,submission_id), unique(cause_code,id), unique(cause_code,command_actor,command_operation)
);
create table private.reward_cause_versions (
 id uuid primary key default gen_random_uuid(), cause_code text not null references private.reward_causes on delete restrict,
 version bigint not null check(version>0), coins bigint not null check(coins>=0), xp bigint not null check(xp>=0), score bigint not null check(score>=0),
 active boolean not null default false check(not active), created_at timestamptz not null default clock_timestamp(),
 unique(cause_code,version), unique(cause_code,id)
);
create table private.reward_cause_claims (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references app.profiles on delete restrict,
 cause_code text not null, source_id uuid not null, rule_version_id uuid not null,
 created_at timestamptz not null default clock_timestamp(),
 foreign key(cause_code,source_id) references private.reward_sources(cause_code,id) on delete restrict,
 foreign key(cause_code,rule_version_id) references private.reward_cause_versions(cause_code,id) on delete restrict,
 unique(user_id,cause_code,source_id), unique(user_id,id)
);
create function private.validate_reward_source() returns trigger language plpgsql security invoker set search_path='' as $$
declare receipt private.command_receipts;
begin
 if current_user<>'postgres' then raise exception using errcode='42501',message='trusted source registration only'; end if;
 select * into receipt from private.command_receipts where actor_id=new.command_actor and operation_id=new.command_operation;
 if not found or receipt.command is distinct from new.command_name or
 receipt.result->'data'->>'submission_id' is distinct from new.submission_id::text then
  raise exception using errcode='23514',message='source must match a server receipt and concrete submission';
 end if;
 new.created_at:=clock_timestamp(); return new;
end $$;
create function private.reward_cause_activation_pending() returns trigger language plpgsql security invoker set search_path='' as $$
begin raise exception using errcode='0A000',message='new reward causes require an explicitly approved domain validator and activation'; end $$;
revoke execute on function private.validate_reward_source(),private.reward_cause_activation_pending() from public,anon,authenticated,service_role,fact_runtime;
create trigger reward_source_validate before insert on private.reward_sources for each row execute function private.validate_reward_source();
create trigger reward_cause_claim_pending before insert on private.reward_cause_claims for each row execute function private.reward_cause_activation_pending();
do $$ declare t text; begin
 foreach t in array array['reward_causes','reward_sources','reward_cause_versions','reward_cause_claims'] loop
  execute format('alter table private.%I enable row level security',t);
  execute format('revoke all on private.%I from public,anon,authenticated,service_role,fact_runtime',t);
  execute format('create trigger %I before update or delete on private.%I for each row execute function private.append_only()',t||'_immutable',t);
 end loop;
end $$;
-- Add an alternative same-user claim FK; do not rewrite any historical fact claim/journal.
alter table private.wallet_entries add column cause_claim_id uuid unique;
alter table private.wallet_entries add constraint wallet_cause_claim_owner foreign key(user_id,cause_claim_id) references private.reward_cause_claims(user_id,id) on delete restrict;
do $$ declare n text; matches int; begin
 select count(*),min(conname) into matches,n from pg_constraint where conrelid='private.wallet_entries'::regclass and contype='c' and pg_get_constraintdef(oid) like '%kind%' and pg_get_constraintdef(oid) like '%claim_id%';
 if matches<>1 then raise exception 'Expected exactly one existing wallet kind/claim check'; end if;
 execute format('alter table private.wallet_entries drop constraint %I',n);
end $$;
alter table private.wallet_entries add constraint wallet_claim_source_kind check(
 (kind='reward' and num_nonnulls(claim_id,cause_claim_id)=1 and coin_delta>0 and reversal_of is null) or
 (kind='purchase' and claim_id is null and cause_claim_id is null and coin_delta<0 and reversal_of is null) or
 (kind='refund' and claim_id is null and cause_claim_id is null and coin_delta>0 and reversal_of is not null and reason is not null) or
 (kind='adjustment' and claim_id is null and cause_claim_id is null and reason is not null));
alter table private.progress_entries alter column claim_id drop not null;
alter table private.progress_entries add column cause_claim_id uuid unique;
alter table private.progress_entries add constraint progress_claim_xor check(num_nonnulls(claim_id,cause_claim_id)=1);
alter table private.progress_entries add constraint progress_cause_claim_owner foreign key(user_id,cause_claim_id) references private.reward_cause_claims(user_id,id) on delete restrict;
-- Generic rows have no writer and no active claims. Existing runtime may not supply the
-- new column through its old table-wide INSERT capability, even if a future fixture exists.
create function private.guard_cause_journal() returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if new.cause_claim_id is not null then raise exception using errcode='0A000',message='generic reward journal writer not activated'; end if;
 return new;
end $$;
revoke execute on function private.guard_cause_journal() from public,anon,authenticated,service_role,fact_runtime;
create trigger wallet_cause_writer_pending before insert on private.wallet_entries for each row execute function private.guard_cause_journal();
create trigger progress_cause_writer_pending before insert on private.progress_entries for each row execute function private.guard_cause_journal();
commit;
