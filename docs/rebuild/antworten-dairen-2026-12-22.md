# Dairens Entscheidungen und Abgleich des ausstehenden SQL-Stands

Stand: 22.12.2026. Grundlage: Janeks Antwort in
`docs/rebuild/antworten-janek-2026-12-21.md`, die aktuelle
`docs/handover/dairen-todo.md`, die Live-Migrationsliste des Projekts
`ulnhwlynoecztcykbqtj` und der GitHub-Hauptzweig `b5553c2`.
Dieses Dokument ist eine Prüfung und Produktantwort, keine Freigabe des
Produktionsdeploys.

## Bestätigte Produktregeln

- Janeks endgültige Sprachregel gilt: Jeder veröffentlichte Fakt, jedes
  spielbare Rätsel und jeder Hinweis muss in allen App-Sprachen vollständig
  vorliegen, derzeit Deutsch und Englisch. Der früher erwogene deutsche
  Rückfall entfällt.
- Ein erstmals gelöstes Rätsel zahlt je Konto 10 Coins ohne Hinweis, danach
  7, 4 oder 1 Coin nach einem, zwei oder mindestens drei aufgedeckten
  Hinweisen. Keine XP und keine Ranglistenpunkte; Hinweise selbst kosten
  keine Coins. Der Lohn wird nur einmal je Konto und Rätsel gebucht.
- Die Level-Boni für Level 2 bis 10 sind 50, 100, 150, 200, 300, 400, 500,
  750 und 1.000 Coins. Das sind zusammen maximal 3.450 Coins zusätzlich zu
  den 50 Coins und 10 XP je bestätigtem Erstfund.
- Die derzeit 28 kaufbaren Kiosk-Teile starten mit den Preisen des
  Repositorys von 100 bis 2.500 Coins. Die Stadtteile bleiben Entwürfe.
  Bereits gebuchte Käufe und Level-Boni werden bei späteren Preisänderungen
  nicht rückwirkend umgeschrieben.

## Verbindliche Vorgabe zu D32: Änderbarkeit der Rätselwerte

Die 10 Coins stammen schon aus einer versionierten Regel. Der Abzug von
3 Coins je Hinweis und die Untergrenze von 1 Coin stehen dagegen derzeit fest
in `private.puzzle_reward_coins` und in der Journalprüfung. Das widerspricht
dem Wunsch, Belohnungswerte später einfach ändern zu können. Dairen hat am
22.12.2026 festgelegt: vor dem
Produktionsdeploy Abzug und Untergrenze ebenfalls als versionierte Parameter
an der für `puzzle_solved` verwendeten Regelfassung speichern. Die
Buchung muss auf genau diese Fassung zeigen; spätere Änderungen gelten nur
für neue Lösungen. Ein Test soll eine Regeländerung zwischen zwei Lösungen
und die unveränderte alte Buchung belegen. Das ist eine eigene geprüfte
SQL-Änderung per PR, keine manuelle Änderung der Produktivdatenbank.

## Freigegebene Grundlage und spätere Empfehlung

- **D33 Redaktionsverträge:** Die vier Grundentscheidungen in P93 sind als
  Startpunkt sinnvoll: Faktkennung je Quelle, bestehender Freigabename mit
  Übersetzungsargument, höchstens zehn Hinweise je Sprache. Eine Einreichung
  in einer nicht unterstützten Sprache soll mit `22023` abgelehnt werden.
  Die Pipeline muss eine stabile `operation_id` für jedes Rätsel wiederverwenden;
  vor einem wiederholbaren Massenimport ist zusätzlich eine externe
  Rätselkennung sinnvoll. Dairen hat diese Grundlage am 22.12.2026 freigegeben;
  die externe Rätselkennung ist eine Empfehlung für die spätere Pipeline.
- **D34 Altersbestätigung:** Kein Geburtsdatum speichern. Fassung und Zeitpunkt
  einer bestätigten Nutzungsbedingung zusammen mit der Alters-Selbstauskunft
  erst einführen, wenn die Bedingungen fertig und versioniert sind. Das ist
  eine Empfehlung, keine neue Freigabe zur Datenerfassung.
- **D35 Melden und Blockieren:** Der vorgeschlagene getrennte Block für
  Spielerkarte/Rangliste und für Geschichten schützt die anonyme
  Autorzuordnung. Die Rollenbegrenzung und Grenzen von zehn Meldungen pro
  24 Stunden und 500 Blocks sind als Startwerte vertretbar. Vor dem Rollout
  die Redaktions-RPCs, RLS und den späteren Kontolöschpfad weiter prüfen;
  P84 legt neue personengebundene Tabellen an. Dairen hat diese Grundlage am
  22.12.2026 freigegeben; das konkrete SQL bleibt vor Deploy zu prüfen.

## Technischer Abgleich

Am 22.12. meldet Supabase **12** installierte Migrationen, zuletzt
`20261212084716_my_submissions_read`. Der GitHub-Hauptzweig enthält **29**
Migrationsdateien. Damit stehen **17** Dateien aus. Die vier zusätzlichen
Pakete seit PR #72 sind Rätsellohn nach Hinweisen, Faktarchivierung,
Redaktionsverträge sowie Melden/Blockieren. Eine read-only-Prüfung der
Live-Datenbank fand die ausstehenden Tabellen und RPCs dort nicht; die
betrachteten Kerninhalte und `auth.users` waren leer.

Der GitHub-Lauf 51082438521 auf `b5553c2` war grün: Neuaufbau aller Migrationen,
Schema-Linter, pgTAP und Laden/Entfernen der Teststadt in der isolierten
CI-Datenbank. Das belegt einen Neuaufbau, keinen Restore-Test oder
vollständigen Vergleich der Live-DDL mit den ersten zwölf Repo-Dateien.

Die vorher gefährliche Löschmigration ist im aktuellen Hauptzweig absichtlich
leer; `fact_eraser`, direkte Löschung in `auth.*` und `delete_my_account()`
werden nicht angelegt. Die App bietet vorübergehend einen E-Mail-Antragsweg.
Die englische Pflicht liegt jetzt in `private.app_languages()` und den
Validatoren. Das entspricht den oben bestätigten Sprachregeln.

Vor Produktionsdeploy bleiben offen: die Ursache der früher ausgebliebenen
GitHub-Deploys, ein vollständiger Export mit erfolgreicher Restore-Probe, die
neue versionierte Rätselanpassung aus D32 und eine finale Prüfung aller 17
Migrationen gegen den dann aktuellen Live-Stand. Der zuletzt gezeigte Schalter
„Deploy to production“ stand auf aus. Er darf erst nach dieser Prüfung wieder
aktiviert werden.
