begin;
-- P121 (E-695): Namen wie „redaktion“, „fact“ und „fact_app“ waren frei. Wer so
-- heißt, sieht in der Rangliste und an einer Geschichte aus wie das Team.
--
-- Nur neue Zeilen in der Liste aus 20261222120000. Vergebene Namen bleiben; an
-- einer Geschichte erscheinen sie wie jeder gesperrte Name nicht mehr.
--
-- whole_word: „fact“ trifft als eigener Teil des Namens (fact, fact_1, f_a_c_t,
-- auch fun_fact), nicht mitten im Wort (artifact, factory).
--
-- Rückweg: delete from private.username_blocked_terms where term in ('redaktion',
-- 'redakteur','editor','editorial','moderation','fact','factapp','factcity');
insert into private.username_blocked_terms(term,whole_word) values
 ('redaktion',false),('redakteur',false),('editor',true),('editorial',true),('moderation',false),
 ('fact',true),('factapp',true),('factcity',false)
on conflict (term) do nothing;
commit;
