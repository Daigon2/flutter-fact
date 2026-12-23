# P113: Die App gegen einen echten Server

Stand 23.12.2026. Bis hier liefen die Adapter der App nur gegen Attrappen und gegen den Text der
Migrationen. Jetzt laufen sie gegen PostgREST 16.1, GoTrue 2.196 und Postgres 17.6 mit unserem
Schema, alles lokal.

## Ergebnis

Der erste Lauf bestand sofort. In dem, was die Szenarien abdecken, passen Namen, Typen, Zeitstempel,
Fehlercodes und Sprachen zwischen App und Server zusammen.

Drei Funde kamen erst zum Vorschein, als wir nach dem gefragt haben, was die lokale Einstellung oder
der kleine Seed verdeckt:

| Nr. | Schwere | Was passiert | Stand |
|---|---|---|---|
| E-320 | gering | Ein abgelaufenes Token meldet PostgREST als `PGRST303`. Die Fakten-Datenquelle kannte nur `PGRST301` und `PGRST302` und ordnete den Fall als „Anfrage abgelehnt“ ein statt als „nicht angemeldet“. Auf dem Bildschirm macht das heute keinen Unterschied, in der Diagnose schon. | behoben, mit Test |
| E-321 | hoch, sobald Bestätigungsmails an sind | Wer sich mit einer Adresse registriert, zu der es schon ein bestätigtes Konto gibt, bekam „Bestätige deine E-Mail“. Die Mail kommt nie. | behoben, mit Test, siehe J108 |
| E-322 | mittel, erst bei vielen Fakten | Die App lädt alle Fakten seitenweise mit `OFFSET`. Gäste haben 3 Sekunden je Anfrage. Ab rund 8.000 Fakten reißt die letzte Seite das Limit. | offen, siehe J109 |

### Zu E-321

GoTrue verrät bei Bestätigungspflicht nicht mit einer Fehlermeldung, dass es die Adresse schon gibt.
Es antwortet mit einem erfundenen Nutzer, dessen Liste `identities` leer ist, und schickt keine Mail.
Gemessen am 23.12.2026 mit zwei kurz umgestellten Werten in `supabase/config.toml` (danach
zurückgesetzt):

| Adresse | Sitzung | `identities` | Mail |
|---|---|---|---|
| neu | keine | 1 | ja |
| registriert, noch nicht bestätigt | keine | 1 | angenommen, nicht nachgezählt |
| registriert und bestätigt | keine | 0 | nein |

Das gilt nur, wenn auch die SMS-Bestätigung nicht automatisch durchgeht. Mit
`GOTRUE_SMS_AUTOCONFIRM=true`, so steht es in unserer lokalen Einstellung, kommt stattdessen der
Fehler `user_already_exists`, den die App schon kannte. Lokal fällt der Fehler deshalb selbst mit
eingeschalteter Bestätigung nicht auf.

Im selben Durchgang hat der übrige Weg funktioniert: Anmelden vor der Bestätigung wird als
„E-Mail nicht bestätigt“ erkannt, und nach dem Link klappen Anmeldung und Name.

### Zu E-322

Gemessen als `anon` an vervielfachten Seed-Fakten in einer zurückgenommenen Transaktion, 10.010
Fakten, 1.000 je Seite, auf dem Entwicklungsrechner mit 22 Kernen:

| Seite ab | heute, `OFFSET` | ab der letzten Kennung, `id > …` |
|---|---|---|
| Anfang | 0,6 s | 0,6 s |
| 2.000 | 1,4 s | |
| 4.000 | 2,0 s | |
| Mitte | | 0,5 s |
| 8.000 | 3,5 s | |
| Ende | | 0,4 s |

Postgres rechnet auch die übersprungenen Zeilen vollständig aus. Die gehostete Datenbank dürfte
langsamer sein, die Grenze liegt dort also vermutlich früher. Heute ist der Bestand klein und nichts
kaputt.

## Form

`test/server_contract/server_contract.dart` führt alle Abschnitte nacheinander aus. Der Dateiname
endet nicht auf `_test.dart`, deshalb lässt ein normales `flutter test` ihn aus. Ein Tag hätte eine
`dart_test.yaml` gebraucht und sich leichter vergessen lassen. Weil der Ordner unter `test/` liegt,
prüfen Format und Analyzer ihn mit. Ein neues Paket war nicht nötig.

- **Nur lokal.** API, Datenbank und Briefkasten müssen auf `localhost` oder `127.0.0.1` zeigen, sonst
  bricht der Lauf ab, bevor er etwas anlegt. `local_stack_test.dart` prüft den Riegel im normalen
  Testlauf.
- **Keine Schlüssel im Repository.** Adresse und Schlüssel kommen bei jedem Lauf aus
  `supabase status`, Kennwörter entstehen zufällig.
- **Wiederholbar, aber nicht spurlos.** Belege und erschienene Inhalte sind auf dem Server
  unveränderlich, Aufräumen geht nicht. Jeder Lauf nimmt eigene Konten mit einem zufälligen Kürzel.
  Vor `supabase test db` einmal `supabase db reset`.
- **Daten.** `supabase/seed.sql` reicht: 10 veröffentlichte Fakten in Göttingen mit Rätseln in zwei
  Sprachen. Die Rolle `editor` und die Geschichten des Tages legt der Lauf selbst an.

```text
npx supabase@2.116.0 start
flutter test test/server_contract/server_contract.dart
```

Dauer lokal rund 30 Sekunden, dazu das Starten der Supabase.

In der CI ist das Gate 5e, am Ende des Jobs `schema`. Geschätzt kommen gut zwei Minuten dazu (Flutter
holen, Dienste starten, übersetzen, laufen). Auf GitHub gelaufen ist es noch nicht.

## Was geprüft wird

61 Szenarien:

| Abschnitt | Zahl | Inhalt |
|---|---|---|
| Gast | 12 | Städte, Fakten, Texte, Rätsel, Rangliste, Kiosk im Gerät gleich dem auf dem Server; alles Persönliche mit dem erwarteten Fehler abgelehnt |
| Konto | 10 | Registrieren, Anmelden, Abmelden, falsches Kennwort, Name prüfen und setzen, Heimatstadt, Passwort-Mail samt Link |
| Sammeln | 11 | nah, zu weit, ungenau, alt, doppelt, offline; Münzen, XP, Level, Merken, Kiosk, Medaillen, Vitrine, Rangliste; zweites Konto sieht nichts |
| Rätsel | 8 | 10, 7, 4 und 1 Münzen, einmal belohnt, Sperre, Reihenfolge und Preis der Hinweise |
| Geschichte des Tages | 7 | raten, antworten, Verlauf, Zeitzone, Ablehnungen |
| Eigene Geschichten | 13 | speichern bis Freigabe, eine Überarbeitung, zurückziehen, 50 Münzen, Name an und aus, melden, blockieren, archivieren, mehr als eine Seite |

Dass der Vertrag auch rot werden kann, ist belegt: ein falscher Feldname beim Sammeln, ein falscher
Fehlertext bei den Hinweisen, ein falscher Parameter bei der Zeitzone und je eine offene
Leseberechtigung auf Sammlung, Merkliste und Profile wurden alle sechs erkannt.

## Nicht geprüft

- Die Einstellungen des gehosteten Projekts: Bestätigungspflicht, Mailversand, Redirect-Adressen,
  Anfragelimits. Ob die Fassungen von PostgREST und GoTrue dort dieselben sind, wissen wir nicht.
- Die Bestätigungspflicht im wiederholbaren Lauf. Sie wurde einmal von Hand gemessen, der Vertrag
  läuft mit der lokalen Einstellung ohne sie.
- Bildschirme und Notifier. Geprüft ist die Datenschicht, kein Widget.
- Die Edge Functions für Fußweg und Ortssuche, die Karte, echtes GPS, echte Geräte.
- Konto löschen: die Funktion fehlt auf dem Server noch (P79). Geprüft ist nur, dass die App die
  Ablehnung erkennt.
- Die Sperre von 24 Stunden bis zu ihrem Ende, der Wochenwechsel der Rangliste und Medaillen, die von
  der Uhrzeit abhängen.

## Fragen

**J108 (Janek): Darf die App sagen, dass es zu einer Adresse schon ein Konto gibt?** Supabase
versteckt das absichtlich, damit niemand fremde Adressen durchprobieren kann. Die App zeigt den Satz
„schon registriert“ aber längst, sobald der Server den Fehler meldet, und die leere Liste steht für
jeden lesbar in der Antwort. Die Korrektur verrät also nichts Neues. Empfehlung: so lassen. Ohne sie
wartet jemand auf eine Mail, die nie kommt.

**J109 (Janek, Dairen zur Kenntnis): Seitenweises Laden vor dem großen Ausbau umstellen?**
Empfehlung: ja, als eigenes kleines Paket, bevor der Bestand 2.000 Fakten erreicht. Statt „überspringe
4.000“ fragt die App dann „alles nach Kennung X“. Am Server ändert sich nichts.
