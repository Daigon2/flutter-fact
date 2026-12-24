-- P144 (J203 = A, Janek, 24.12.2026): drei Teile im Kiosk werden erreichbar.
-- Eine Stadt bringt höchstens Level 5, zwei bringen Level 6. Goldschnitt
-- (Level 7) und „Lebende Legende“ (Level 9) konnte deshalb niemand kaufen,
-- die goldene Spur nur, wer beide Städte leer gesammelt hat. Preise bleiben.
-- Rechnung: docs/rebuild/p121-vorschlag-coins-und-level.md, Möglichkeit A.
do $$
declare n integer;
begin
 update private.cosmetic_prices p set min_level=v.level,changed_at=clock_timestamp()
  from (values ('trail_gold',5::smallint),('cover_gilded',5::smallint),('title_legende',6::smallint)) v(key,level)
  join app.cosmetic_items i on i.key=v.key
  where p.item_id=i.id;
 get diagnostics n=row_count;
 if n<>3 then raise exception 'P144: 3 Teile erwartet, % gefunden',n; end if;
end $$;
