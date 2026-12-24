begin;
-- E-805: iPhones tippen ’ statt '. Stand in der Lösung das eine Zeichen und in der
-- Antwort das andere, war eine richtige Antwort falsch. Apostrophe und
-- Anführungszeichen zählen jetzt so wenig wie Punkt und Komma.
--
-- Sonst Wort für Wort die Fassung aus 20261216110000. Rechte und Aufrufer
-- bleiben, gespeichert wird das Ergebnis nirgends.
--
-- Rückweg: dieselbe Funktion mit '[.,;:!?]' noch einmal anlegen.
-- Die Funktion gehört fact_runtime, nur sie darf sie ersetzen.
grant create on schema private to fact_runtime;
set local role fact_runtime;
create or replace function private.puzzle_normalize(p_text text) returns text language sql immutable security invoker set search_path='' as $$
 select coalesce(string_agg(coalesce(
  (array_position(array['null','eins','zwei','drei','vier','fünf','sechs','sieben','acht','neun','zehn','elf','zwölf','dreizehn','vierzehn','fünfzehn','sechzehn','siebzehn','achtzehn','neunzehn','zwanzig'],w.word)-1)::text,
  (array_position(array['zero','one','two','three','four','five','six','seven','eight','nine','ten','eleven','twelve','thirteen','fourteen','fifteen','sixteen','seventeen','eighteen','nineteen','twenty'],w.word)-1)::text,
  case when w.word in ('ein','eine','einen') then '1' when w.word='ja' then 'yes' when w.word='nein' then 'no' end,
  w.word),' ' order by w.position),'')
 from regexp_split_to_table(btrim(regexp_replace(regexp_replace(replace(lower(normalize(p_text,NFC)),chr(160),' '),'[.,;:!?''’‘ʼ´`"„“”«»‚‹›]','','g'),'\s+',' ','g')),' ') with ordinality w(word,position);
$$;
set local role postgres;
revoke create on schema private from fact_runtime;
commit;
