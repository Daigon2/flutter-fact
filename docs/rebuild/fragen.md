# Offene Fragen

Jede Frage trägt ihren Zusammenhang selbst, damit sie ohne Repo beantwortbar
ist (auch per Codex). Beantwortete Fragen wandern mit Antwort und Datum nach
unten in „Beantwortet".

## An Dairen

### D1 Testprojekt wieder starten?
**Lage:** Die Produktionsdatenbank (`ulnhwlynoecztcykbqtj`) ist absichtlich
leer, Janek generiert die Fakten später neu. Zum Testen auf dem Handy braucht
die App aber Daten. Janek hat entschieden: Testdaten nicht in die Produktion.
**Frage:** Kannst du das pausierte Projekt „FACT disposable database tests"
wieder starten und Janek als Owner eintragen? Dann spielen wir dort die zwölf
Migrationen plus einen Seed (eine Teststadt, Fakten aus dem Altbackup) ein.
**Wenn nein:** eine Teststadt in der Produktion, die sich mit einem Befehl
wieder entfernen lässt.

### D2 Deployt die GitHub-Integration `main` automatisch?
**Lage:** Im Supabase-Dashboard ist ein Projekt mit `Daigon2/flutter-fact`
verbunden. Ab jetzt kommen Datenbankänderungen als Migration per PR nach
`main` (Janek merged).
**Frage:** Welches Projekt ist verbunden (Ref), und ist „Deploy to
production" an? Wenn ja, landet jede gemergte Migration sofort live, und wir
behandeln Datenbank-PRs entsprechend vorsichtig.

## An Janek

### J1 Sehen Gäste im Münzflug „+50 🪙“?
**Lage:** Seit P08c bucht nur ein angemeldetes Konto Münzen auf dem Server
(Runde 2: Gäste sammeln lokal). Der Münzflug läuft aber für alle und zeigt
„+50 🪙“, auch für Gäste, die nichts gutgeschrieben bekommen.
**Empfehlung, so gebaut:** vorerst unverändert lassen. Der Flug ist das
Belohnungsgefühl des Sammelns, und die Münzen sind ein Anreiz, ein Konto
anzulegen.
**Alternative:** für Gäste der Flug ohne Zahl, oder mit dem Hinweis
„Mit Konto: +50 🪙“. Das wäre ein kleiner Umbau am Münzflug.

### J2 Was wird aus der Gast-Sammlung beim Anmelden?
**Lage:** Seit P09b hat jedes Konto auf dem Handy seine eigene Liste. Wer
als Gast sammelt und dann ein Konto anlegt, hätte sonst plötzlich eine
leere Sammlung.
**Empfehlung, so gebaut:** Die Gast-Funde gehen beim ersten Anmelden ins
Konto über, als „offline gesammelt“, also ohne Münzen (so will es Dairens
Schema). Danach ist die Gast-Liste leer, damit ein zweites Konto auf
demselben Handy sie nicht noch einmal bekommt.
**Alternative:** Gast-Funde bleiben beim Gast und gehen nicht mit.

## Beantwortet

- 15.12.2026, Janek: Runde 1 und 2 nach Empfehlung, siehe
  `docs/rebuild/queue.md`, Abschnitt „Entscheidungen".
