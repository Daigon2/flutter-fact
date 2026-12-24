# P23 Medaillen mit vier Stufen

Stand 18.12.2026. Quelle in der PWA (Stand `e24d67d`, 25.10.2026):
`medals.jsx` aus `daf6dc0`, Anzeige `ProfMedalBoard` in
`screen-profil.jsx:880-1064`, Einbau im Profil `:1819-1828` und im Reisebuch
`screen-wallet.jsx:812-816`, `:908-911`, `:1169-1175`, Zähler in
`app.jsx:739` und `:1479`.

## Was gebaut ist

**Server**, Migration `20261218100000_medal_tiers.sql`, keine neue Tabelle:

- `medal_definitions` bekommt `metric`, `thresholds` (vier steigende Werte)
  und `display_order`, `user_medals` bekommt `tier` (0 bis 3) und
  `tier_reached_at`. Beides nur dazu.
- Die sieben Medaillen der PWA mit ihren Schwellen. Fußgänger und Teamspieler
  stehen als Entwurf da, weil der Server weder Kilometer noch Gruppenrunden
  kennt (J42).
- Vergeben wird in `private.sync_medals`, angestoßen von Triggern auf
  `collected_facts` und `puzzle_attempts`, nur für das Konto, das gerade
  selbst handelt. Gezählt wird nur, was der Server weiß: bestätigte
  Sammlungen, richtige Rätselversuche, gekaufte Hinweise. Eine Stufe steigt
  nur. Münzen gibt es keine, die PWA zahlt für Medaillen nichts.
- `get_my_medals()` nur mit Konto: aktive und schon verdiente Medaillen mit
  Zähler und Stufe, dazu der Stadtkenner je Stadt mit veröffentlichten Fakten
  (10, 25, 50, 80 Prozent, ab 80 das Stadtsiegel). Den Stadtkenner rechnet der
  Server bei jedem Lesen frisch, wie die PWA.
- Andere Konten: unverändert nur die Vitrine auf der Spielerkarte.
- `supabase/teststadt/entfernen.sql` rechnet beim Entfernen die Medaillen der
  betroffenen Konten genau nach, damit keine Medaille aus der Teststadt bleibt.

**App**, Feature `progression`:

- `MedalSection` im Reisebuch unter den Gemerkten, mit „Medaillen x / y“,
  und im Profil als aufklappbarer Bereich mit Einleitung. Karten mit Stufe,
  Balken und „12 / 50 Geschichten“, Blatt mit den vier Stufen, Stadtkenner
  aufklappbar, unberührte Städte erst auf Wunsch.
- Der Chip in der Kopfkarte zählt Medaillen statt Trophäen. Die Trophäenzeile
  ist weg, wie in der Quelle (E-95).
- Je Konto geführt (E-100); der Adapter verwirft eine Antwort, die nach einem
  Kontowechsel ankommt. Neu gelesen wird, wenn sich Münzen, XP oder Punkte
  ändern. Laden, Fehler mit „Nochmal“ und Gast haben je einen eigenen Zustand.

## Abweichungen von der PWA

| PWA | Hier | Grund |
|---|---|---|
| Rechnet alles am Gerät, auch für Gäste | nur der Server, nur mit Konto | E-147 |
| Früh und spät nach der Uhr des Geräts | Bestätigungszeit in der Zeitzone der Stadt | E-147 |
| Rätselfuchs zählt jede saubere Lösung in der Jagd, auch dasselbe Rätsel wieder | jedes Rätsel einmal, auch in der Akte | E-146 |
| Haken im Blatt nach dem Zähler (`open.value >= s`) | nach der vergebenen Stufe | eine Stufe fällt nicht (E-149) |
| Alle sieben Medaillen sichtbar | nur verdienbare und schon verdiente | E-95, E-148, J42 |

## Nicht gebaut

Vitrine (`set_showcase_medal` gibt es schon), Profilrahmen in Medaillenfarbe,
Hinweis beim Aufstieg (`medal.toast`), Sticker im Reisebuch. Am Gerät nicht
angesehen: eine Medaille braucht zehn Sammlungen oder eine Sammlung vor 8 Uhr.
Die Trophäen der PWA sind ganz weg: die Liste seit P131, Katalog, Stufen und
erzeugte Daten seit dem 24.12.2026 (E-842).

## Prüfungen

pgTAP `97_medaillen` (Schwellen an den Grenzen, Rechte, nie doppelt, nie
abwärts, fremdes Konto, Zeitzone, Hinweise, Lesen, genaues Nachrechnen, Konto
löschen), `teststadt/pruefen.sql` um eine Medaille erweitert. Mutationsproben
von Hand: acht im SQL (eine davon in `entfernen.sql`) und fünf in der App
machen Tests rot. Eine überlebt und ist gleichwertig: ohne den Kontofilter im
Trigger rechnet `sync_medals` trotzdem nur für das handelnde Konto.
