begin;
-- 018 (P16): Deutsch und Englisch sind Grundsprachen (E8). Ab hier lässt sich
-- nur veröffentlichen, was es in beiden gibt. Einzelheiten und Folgen:
-- docs/rebuild/p16-englisch.md.
--
-- Rein additiv: validate_fact, validate_puzzle und die Wächter bleiben, wie sie
-- sind. Zwei eigene Trigger prüfen danach, was dort fehlt. Sie greifen bei jedem
-- Weg zur Veröffentlichung, also publish_fact, publish_puzzle,
-- approve_new_fact_submission und direktem SQL.

-- Veröffentlichtes ist unveränderlich, ein fehlender Text ließe sich also nie
-- nachtragen. Gibt es so einen Bestand, muss ihn vorher jemand ansehen.
do $$ begin
 if exists(select 1 from app.facts f where f.status='published' and not exists(select 1 from app.fact_texts t where t.fact_id=f.id and t.language_code='en' and t.translation_status='approved'))
 or exists(select 1 from app.puzzles p where p.current_version_id is not null and p.archived_at is null and not exists(select 1 from app.puzzle_texts t where t.puzzle_version_id=p.current_version_id and t.language_code='en')) then
  raise exception 'published content without English exists; archive it before this migration';
 end if;
end $$;

create function private.require_fact_languages() returns trigger language plpgsql security definer set search_path='' as $$
begin
 -- Deutsch prüft validate_fact, ebenso dass eine freigegebene Übersetzung jedes
 -- Feld füllt, das der deutsche Text füllt.
 if not exists(select 1 from app.fact_texts t where t.fact_id=new.id and t.language_code='en' and t.translation_status='approved' and btrim(t.title)<>'' and btrim(t.body)<>'') then
  raise exception using errcode='23514',message='approved complete English text required'; end if;
 if (select count(*) from app.city_texts t where t.city_id=new.city_id and t.language_code in ('de','en'))<2 or
 (select count(*) from app.category_texts t where t.category_id=new.category_id and t.language_code in ('de','en'))<2 then
  raise exception using errcode='23514',message='German and English city/category names required'; end if;
 return new;
end $$;
create trigger fact_languages before update on app.facts for each row when (old.status='draft' and new.status='published') execute function private.require_fact_languages();

create function private.require_puzzle_languages() returns trigger language plpgsql security definer set search_path='' as $$
begin
 -- Dass jede vorhandene Sprache eine Lösung hat, prüft validate_puzzle.
 if (select count(*) from app.puzzle_texts t where t.puzzle_version_id=new.id and t.language_code in ('de','en'))<2 then
  raise exception using errcode='23514',message='German and English puzzle texts required'; end if;
 if exists(select 1 from private.puzzle_hints h where h.puzzle_version_id=new.id and h.language_code in ('de','en') group by h.hint_index having count(*)<2) then
  raise exception using errcode='23514',message='every hint requires German and English'; end if;
 return new;
end $$;
create trigger puzzle_version_languages before update on app.puzzle_versions for each row when (old.state='draft' and new.state='published') execute function private.require_puzzle_languages();

revoke execute on function private.require_fact_languages(),private.require_puzzle_languages() from public,anon,authenticated,service_role;
grant create on schema private to fact_runtime;
alter function private.require_fact_languages() owner to fact_runtime;
alter function private.require_puzzle_languages() owner to fact_runtime;
revoke create on schema private from fact_runtime;
commit;
