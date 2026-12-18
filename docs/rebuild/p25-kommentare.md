# P25 Kommentar-Abbau

Stand 18.12.2026. Nur Kommentare geändert, kein Code.

## Die Regel

Ein Kommentar sagt, warum der Code heute so ist. Grundlage sind
`docs/engineering/flutter.md` (Abschnitt 11, „Comments explain why“) und
`docs/engineering/documentation.md` („Document local why“).

Bleibt im Code:

- der Grund einer Regel, eine Einschränkung, ein Zielkonflikt;
- ein Messwert, der eine Konstante begründet (Wert und Grund, ohne Datum);
- kurze Zeiger wie `siehe E-154`, `ADR-007`, `P31`, `D-17`;
- Quellverweise in die PWA, wenn sie Verhaltensgleichheit belegen, samt dem
  Stand der Quelle (`PWA-Stand 25.10.2026`, Commit `316af1c`). Das ist eine
  Herkunftsangabe, keine Geschichte.

Geht in die Doku oder fällt weg:

- Datumsangaben zu Entscheidungen und Änderungen;
- „früher“, „bisher“, „seit P…“, „bis Schritt …“, „P23 hat … geändert“;
- Review-Erzählungen und wer wann was entschieden hat;
- überholte Aussagen („gibt es in diesem Schritt nicht“, „noch nicht gebaut“),
  die heute schlicht falsch waren. Sie sind auf den heutigen Stand umformuliert.

`///`-Kommentare beschreiben weiter das Verhalten der öffentlichen API.
In `test/` blieb die Absicht eines Tests stehen; gekürzt wurde nur
Geschichte. SQL-Kommentare in Migrationen sind nicht angefasst.

## Zahlen

Gezählt mit `grep -rnE "//.*[0-9]{1,2}\.[0-9]{1,2}\.20[0-9]{2}"`:

| Bereich | vorher | nachher |
|---|---|---|
| `lib/` und `tool/`, Zeilen mit Datum | 145 in 81 Dateien | 7 in 7 Dateien |
| `test/`, Zeilen mit Datum | 93 | 14 in 12 Dateien |

Die übrigen Daten sind Herkunftsangaben: Stand der PWA-Quelle
(`fact_glyph`, `launch_veil`, `splash_pin_field`, `fact_collect_overlay`),
Abrufdatum des Kartenstils (`bake_map_style`), das Altbackup
(`import_legacy_facts`) und der Backfill hinter `library_city_key`. In
`test/` belegen sie, woher Messungen und Testdaten stammen.

Eine breitere Suche (zusätzlich „früher“, „vorher“, „bisher“, „seit P“,
„Review“, „damals“ und Ähnliches) fand vorher 310 Kommentarblöcke in `lib/`
und `tool/` und 178 in `test/`, nachher 142 und 47. Der Rest sind Wörter
in heutiger Bedeutung („vorher prüfen“) oder zitierte Kommentare der PWA.

Diff: 194 Dateien, 1.206 Zeilen hinzu, 1.666 weg. Geprüft: jede geänderte
Zeile in `lib/`, `tool/` und `test/` ist nach dem Einrücken leer oder beginnt
mit `//`. Kein Kommentar hinter einer Codezeile wurde angefasst.

## Wohin der Inhalt ging

Fast alles, was wegfiel, stand schon in `REBUILD_STATUS.md`, in den
Paketberichten unter `docs/rebuild/` oder in den ADRs. Vier Dinge standen nur
im Code und sind umgezogen:

- `group.join.title` und die leere Liste `_knownMissingSourceKeys`:
  Register E-63 in `REBUILD_STATUS.md`.
- Der frühere Rückfall „Fun-Fact“ für einen fehlenden Kategorienamen:
  Register E-112.
- Der Lebenslauf einzelner Ergänzungsschlüssel:
  `docs/rebuild/p16-englisch.md`.
- Die Zeichenzahl der Figur-Datei je Paket: `docs/rebuild/p31-figur.md`.

## Beim Lesen aufgefallen

- `lib/features/identity/presentation/notifiers/auth_providers.dart` sagt,
  beim Abmelden werde nichts verworfen, weil „für Schritt 9“ noch nichts
  kontobezogen sei. Inzwischen gibt es kontobezogene Daten (die Jagd wird je
  Konto gespeichert). Ob diese Provider sich selbst an die Sitzung hängen oder
  nach dem Abmelden Daten des vorigen Kontos zeigen, ist nicht geprüft. Der
  Kommentar ist unverändert, damit die Frage sichtbar bleibt; sie gehört als
  eigenes Paket geprüft.
- An einigen Stellen ist der Kommentar jetzt auf den heutigen Stand gebracht,
  statt nur gekürzt: `map_camera_host` (Sky-Fall wartet über
  `_deliverPendingSkyFall`), `map_camera_gate`, `fact_collect_overlay`
  (Buchung läuft über den Server), `map_camera_intents` (sieben Anlässe,
  nicht sechs), `first_launch_store`, `collection_page`,
  `anchor_registry` (`BranchCrossFade` statt `Offstage`). Das sind die
  Stellen, die ein Review inhaltlich gegenlesen sollte.
