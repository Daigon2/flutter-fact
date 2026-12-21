# P16 Englisch als Grundsprache

> **Seit P91 (22.12.2026) anders gebaut:** keine eigenen Trigger mehr. Die
> Sprachen stehen in `private.app_languages()`, `validate_fact` und
> `validate_puzzle` prüfen sie (J75, D11). Die Meldungen haben sich geändert;
> Stand in `docs/rebuild/p91-einspielbarer-stand.md`, Abschnitt 4.

Stand 16.12.2026. Grundlage ist die Entscheidung E8 vom 15.12.2026: Deutsch und
Englisch sind beide Grundsprachen jedes Fakts. Verhaltensquelle der App-Seite ist
die PWA, HEAD `e24d67d`.

Migration `supabase/migrations/20261216140000_base_languages.sql`, Tests
`supabase/tests/database/80_grundsprachen.test.sql`. Nur lokal ausgespielt.

## 1. Was vorher galt, gemessen

| Stelle | Verhalten |
|---|---|
| `validate_fact` | Verlangt freigegebenes Deutsch samt deutschem Stadt- und Kategorienamen. Gibt es eine freigegebene Übersetzung, muss sie jedes Feld füllen, das Deutsch füllt. **Englisch verlangt es nicht.** |
| `validate_puzzle` | Verlangt irgendeine Sprache und je Sprache eine Lösung. **Weder Deutsch noch Englisch ist Pflicht**, Hinweise prüft es nicht. |
| `publish_fact`, `publish_puzzle`, `approve_new_fact_submission` | Alle drei laufen über diese Prüfungen, zusätzlich rufen die Wächter der Tabellen sie auf. |
| `public.facts` | Deutsch in den Spalten, freigegebene Übersetzungen in `_i18n`, `puzzle_fit` immer deutsch. |
| `get_fact_puzzles(id, sprache)` | Nur die gefragte Sprache, sonst eine leere Liste. Kein Ersatz. |
| `get_fact_text(id, sprache)` | Ersetzt durch Deutsch und sagt es mit `is_language_fallback`. Die App nutzt es nicht. |
| Daily (`20261209120552`) | Verlangt schon beide Sprachen. Vorbild für die Regel hier. |

Bestand: im Seed hatten 10 von 20 Fakten Englisch (Göttingen alle, München
keiner), von 35 Rätseln keins. Im ganzen Altbestand sind es 17 von 710 Fakten und
0 von 828 Rätseln.

## 2. Die Folge, vor der Entscheidung abgewogen

Eine harte Regel lässt sich nicht still einführen. Mit dem alten Seed bricht
`db reset` ab, und vom Altbestand bleiben 17 Fakten ohne Rätsel übrig. Die
Live-Datenbank hat noch keinen einzigen Fakt, dort verschwindet also nichts.

Trotzdem hart, aus zwei Gründen. Veröffentlichtes ist in diesem Schema
unveränderlich, ein fehlendes Englisch ließe sich später nicht nachtragen. Und
eine weiche Regel (Englisch fehlt, Fakt erscheint trotzdem) ist genau der Zustand,
den E8 abschafft.

## 3. Die Regel

Zwei eigene Trigger, einer an `app.facts`, einer an `app.puzzle_versions`. Sie
greifen nur beim Wechsel von Entwurf zu veröffentlicht, auf jedem Weg, auch bei
direktem SQL. Dairens Funktionen sind unverändert, ebenso die View und
`get_fact_puzzles`: was sie liefern, gibt es jetzt immer in beiden Sprachen.

| Meldung (`23514`) | Bedeutung |
|---|---|
| `approved complete English text required` | Englisch fehlt, ist leer oder noch Entwurf |
| `German and English city/category names required` | Stadt oder Kategorie hat in einer der beiden keinen Namen |
| `German and English puzzle texts required` | Rätsel nicht in beiden Sprachen |
| `every hint requires German and English` | ein Hinweis nur in einer Sprache |
| `approved translation must cover all populated German base fields` | gab es schon: ein Feld nur auf Deutsch |

Weitere Sprachen dürfen dazukommen, ersetzen aber keine der beiden.

**Beim Ausspielen** prüft die Migration zuerst den Bestand und bricht ab, wenn
schon etwas ohne Englisch veröffentlicht ist. Live trifft das heute nichts. Wer
vorher die alte Teststadt einspielt, stößt genau darauf. Zurücknehmen heißt: die
beiden Trigger entfernen, Daten ändern sich nicht.

## 4. Seed und Testdaten

`tool/import_legacy_facts.dart` legt alles ohne Englisch als Entwurf an. Stand des
kleinen Seeds:

| | veröffentlicht | Entwurf |
|---|---|---|
| Göttingen, Fakten | 10 | 0 |
| München, Fakten | 0 | 10 |
| Rätsel | 28 | 7 |

Damit lokal überhaupt Rätsel spielbar sind, liegt in `tool/seed_puzzles_en.json`
eine **Testübersetzung** für 28 Göttinger Rätsel samt Lösungen und Hinweisen. Die
habe ich geschrieben, die Redaktion hat sie nicht gesehen. Das 29. ist „Wie viele
Gleise hat der Bahnhof“: seine Lösung ist die Notiz „offene Antwort (vor Ort
zählen)“, es ist auch auf Deutsch unlösbar und bleibt Entwurf (E-79).

Beim Übersetzen aufgefallen: beim Haus von Oppenheimers Dissertation ist die
Lösung 3 Stockwerke, der Hinweis zählt das Erdgeschoss mit, die Erklärung nicht.

Die 6 Rätsel mit der Lösung im Fragetext (E-101) sind alle aus München. Im kleinen
Seed kann sie damit niemand mehr lesen.

**Wer lokal München auf der Karte erwartet, sieht dort jetzt nichts.** Die Stadt
selbst ist weiter freigeschaltet.

## 5. Die App

Englische Nutzer bekommen deutschen Inhalt nie unbemerkt. So steht es je Stelle:

| Stelle | Verhalten |
|---|---|
| Akte, Lesemodus, Ballon-Tipp | `Fact.contentFor(sprache)`, Englisch aus `_i18n` |
| Jagd-Pille und Pause-Liste | zeigten den deutschen Titel, **behoben** (E-105). Die PWA nimmt ihn in der Sprache der App (`screen-challenge.jsx:82`). |
| Stadt- und Kategorienamen | je Sprache |
| Anreißer ohne Englisch | bleibt weg, wird nicht ersetzt |
| `contentFor` ohne Übersetzung | nimmt Deutsch, ohne Hinweis. Mit der Regel aus Abschnitt 3 nicht mehr erreichbar. |

Ein sichtbares „nur auf Deutsch“ habe ich deshalb nicht gebaut. Es wird nötig,
sobald eine dritte Sprache dazukommt (OD-013, offen).

Noch nicht sichtbar, aber vorgemerkt für P21: die Schnitzeljagd nimmt ihre Rätsel
aus `puzzle_fit`, und das ist immer deutsch. Das Rätsel-Blatt öffnet heute noch
niemand. P21 muss `get_fact_puzzles` mit der Sprache der App nehmen.

## 6. Folgen für andere Pakete

- **P45 Teststadt:** nur aus Fakten mit Englisch. Göttingen geht, München nicht.
  Vorher sollte jemand die Testübersetzungen gegenlesen. Gebaut, siehe
  `docs/rebuild/p45-teststadt.md`.
- **Neue Fakten:** die Pipeline muss beide Sprachen liefern, samt Rätseln und
  Hinweisen. J31.
- **Einreichungen von Nutzern:** wer nur auf Deutsch schreibt, kann eingereicht
  werden, aber nicht freigegeben. Die Einreichung bleibt liegen. Es fehlt ein Weg,
  Englisch dazuzuschreiben (D11).

## Lebenslauf einzelner Ergänzungsschlüssel

Aus dem Kopfkommentar von `app_strings_supplement_test.dart` übernommen (P25):

- `map.teaser.locationUnknown` kam mit Schritt 20 (02.09.2026) und ging mit
  P27b (15.12.2026): die Karte im Aussehen von `NextFactBadge` hat keine
  Entfernungszeile mehr.
- `map.teaser.metersToCollect` kam mit P08b und ging am selben Tag mit P27b;
  die Entfernung steht seitdem in der Handlung der Karte.
- `audio.dialog.volumeHint`, `fact.sourceMissing`, `cat.kult` und `cat.dark`
  kamen mit P37 (15.12.2026) in die PWA und sind aus der Ergänzung gelöscht.
- `username.hintOnce` (P06) ersetzt `username.hint`, dessen „später änderbar“
  seit der Entscheidung „Name einmal setzen“ falsch ist.

## 7. Offen

- D11 an Dairen, J31 an Janek.
- Ersatzsprache für eine dritte Sprache (OD-013).
