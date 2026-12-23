# P101 und P104: Tipp-Knopf, gesammelter Ballon, München, eigene Geschichte

Stand 23.12.2026. Entscheidungen: J78 (Tipp-Knopf), J86 (gesammelter Ballon),
J92 (München), E-260 (eigene Geschichte), E-277 (eigene Blocks).

## P101.1 Der Tipp-Knopf sagt, was ein Tipp kostet

**Gemessen.** Der Knopf versprach „(kostenlos)“, dabei senkt jeder Tipp seit
J30 den Lohn des Rätsels. Die App kannte diese Regel gar nicht. Sie steht nur
auf dem Server: `private.puzzle_reward_coins` in `20261222090000` zieht 3 je
Tipp ab und zahlt mindestens 1, der Ausgangswert 10 kommt aus der zuletzt
gesetzten Regel `puzzle_solved` in `20261216150000`.

**Jetzt.** „Tipp anzeigen“, danach „Noch einen Tipp anzeigen“, darunter „Jeder
Tipp senkt deine Belohnung um 3 Münzen.“ Englisch: “Show a tip”, “Show another
tip” und “Each tip lowers your reward by 3 coins.” Die 3 steht an einer Stelle,
in `lib/features/puzzles/domain/puzzle_reward_rule.dart`. Ein Vertragstest
liest Ausgangswert, Abzug und Mindestlohn aus den Migrationen und wird rot,
sobald der Server anders rechnet.

**Am Mindestlohn.** 10, 7, 4, 1: für die ersten drei Tipps stimmt der Satz
genau. Ein vierter kostete nichts mehr, und die Tabelle `private.puzzle_hints`
begrenzt die Zahl der Tipps nicht. Vor einem vierten Tipp fehlt der Satz
deshalb.

Verlangt der Server für einen Tipp eigene Münzen, steht der Preis weiter im
Knopf. Heute verlangt er keine.

## P101.2 Der Ballon eines gesammelten Fakts

**Gemessen, vor der Änderung.** Der Tipp vor Ort öffnete die Akte mit den
Rätseln schon, aber über den ganzen Sammelweg: Münzflug, Jubel der Figur, ein
zweiter Aufruf von `collect_fact` und die Meldung, dass der Fakt schon
gesammelt ist. Münzen gab es keine zweiten, der Server antwortet mit null. Mit
ungenauem GPS oder zu schnell erschien nur die Karte mit Münzen und
„Einsammeln“.

**Jetzt.** `_handleTap` in `fact_collect_overlay.dart` fragt die Sammlung. Ist
der Fakt darin und die Person vor Ort, geht sofort die Akte auf, sonst nichts.
„Vor Ort“ heißt dasselbe wie in der Akte: im Umkreis von 50 m, auch wenn das GPS
zum Buchen zu ungenau oder die Person zu schnell ist. Von fern und ohne Ortung
öffnet weiter nichts.

Die Karte zum Ballon versprach auch an gesammelten Fakten Münzen und
„Einsammeln“. Dort steht jetzt „Schon gesammelt. Vor Ort kannst du die
Geschichte wieder öffnen.“, ohne Münzen, und vor Ort „FAKT ÖFFNEN“. Der
Wortlaut ist ein Vorschlag.

**Angepasster Test.** „nach dem Blatt ist die Sperre wieder offen“ verlangte,
dass ein zweiter Tipp denselben Fakt noch einmal sammelt. Er prüft jetzt, dass
der zweite Tipp durchkommt und die Akte zweimal aufging, gesammelt aber nur
einmal wurde.

## P101.3 München, Karte 1

Die Texte schreibt `tool/generate_curated_data.dart` aus `city-intros.jsx` der
PWA. J92 wollte den Satz dort ändern, `CLAUDE.md` verbietet Änderungen an
diesem Repository. Deshalb steht die Korrektur im Generator, in der Liste
`_introCorrections`: alter Satz, neuer Satz, Grund. Jeder Lauf nennt sie.
Ändert die PWA den Satz selbst, wird der Lauf rot und verlangt, den Eintrag zu
prüfen oder zu löschen.

- Deutsch: „1158 zum ersten Mal erwähnt, groß geworden an der Isar unter 700
  Jahren Wittelsbachern.“
- Englisch: “First mentioned in 1158, it grew big on the river Isar under the
  Wittelsbach dynasty, which ruled for 700 years.”

Die PWA zeigt weiter den alten Text.

## P101.4 E-276 und E-277

**E-277 behoben**, zusammen mit P104. `allFactsProvider` und
`fetchedFactProvider` hängen jetzt am Konto. Nach dem Anmelden verschwinden die
Geschichten blockierter Personen gleich, vorher erst beim nächsten Laden.

Eine zweite Abfrage beim Start kostet das nicht. `supabase_flutter` setzt die
gespeicherte Sitzung während `Supabase.initialize`, also vor dem ersten Lesen,
und ein erneuertes Token ändert die Kennung nicht. Der Test zählt die Abfragen.
Neu ist: ein An- oder Abmelden lädt die Fakten neu.

**E-276 bleibt offen.** Die Kamera fliegt auch bei reduzierter Bewegung. Ein
Sprung nähme die Orientierung, ein kürzerer Flug muss am Gerät ausprobiert
werden. Das ist eine Gestaltungsfrage und kein kleiner Handgriff.

## P104 Die eigene Geschichte

`FactMapper` liest `is_mine`. Fehlt die Spalte, weil P108 noch nicht auf dem
Server liegt, ist der Wert `false` und alles bleibt wie bisher. Die Abfrage
holt `*` und nennt die Spalte nicht, ein alter Server lehnt also nichts ab.

An der eigenen Geschichte fehlen in Akte und Leser **beide** Knöpfe. Sich
selbst zu blockieren lehnt der Server ab. Sich selbst zu melden nimmt er an,
der Redaktion hilft so eine Meldung aber nicht. Überarbeiten lässt sich die
eigene Geschichte im Reisebuch.

**Kontowechsel.** Neu laden allein reicht nicht: Riverpod behält die alten
Fakten, bis die neuen da sind, und ohne Netz auf Dauer. Beim Laden merkt sich
deshalb jeder eigene Fakt in `mineFor` das Konto, für das gefragt wurde.
`Fact.isOwnStoryOf(konto)` ist nur wahr, wenn beides zusammenpasst. Akte und
Reisebuch beobachten das Konto selbst, sonst bauten sie nach dem Wechsel nicht
neu.

## Was offen ist

- Nichts davon lief auf einem Gerät, und `is_mine` kam bisher nur aus
  Testdaten.
- Dass `app_routes.dart` das Konto an Akte und Reisebuch durchreicht, prüft
  kein eigener Test. Getestet ist die Komposition dahinter.
- Meldet sich jemand ohne Netz ab, scheitert das Neuladen. Die alten Fakten
  bleiben dann stehen, auch die Lücken durch die Blocks des alten Kontos, bis
  wieder Netz da ist.
