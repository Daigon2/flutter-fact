-- Eine Zeile je gesicherter Tabelle: Name|Zeilen|Fingerabdruck des Inhalts.
-- Sichern und Zurückspielen benutzen dieselbe Datei, sie liegt mit in der Sicherung.
-- Für auth und storage gibt es keinen Fingerabdruck: Supabase ergänzt dort Spalten.
-- Ausgenommen ist, was Supabase selbst führt und postgres nicht beschreiben darf.
set timezone = 'UTC'; set datestyle = 'ISO'; set intervalstyle = 'postgres';
set extra_float_digits = 1; set bytea_output = 'hex';
select format('select %L, count(*), %s from %I.%I t', n.nspname || '.' || c.relname,
  case when n.nspname in ('auth', 'storage') then '''-'''
       else 'coalesce(sum(hashtextextended(t::text, 0)), 0)' end, n.nspname, c.relname)
from pg_class c join pg_namespace n on n.oid = c.relnamespace
where c.relkind in ('r', 'p') and not c.relispartition
  and n.nspname in ('app', 'private', 'public', 'auth', 'storage')
  and (n.nspname, c.relname) not in (('auth', 'schema_migrations'), ('storage', 'migrations'),
    ('storage', 'buckets_vectors'), ('storage', 'vector_indexes'))
order by n.nspname collate "C", c.relname collate "C" \gexec
