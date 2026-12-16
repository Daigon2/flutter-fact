# P21 Rätsel in der App

Stand 16.12.2026. Die App löst Rätsel jetzt gegen den Server aus P13 und P15, an der
Fakt-Akte und in der Schnitzeljagd. Ausprobiert am virtuellen Pixel 8 gegen eine
lokale Datenbank. Die echte war nicht beteiligt: dort fehlen die Migrationen noch
(D2), bis dahin bleibt der Abschnitt in der Akte leer.

## 1. Was der Nutzer sieht

**An der Akte.** Unter einem gesammelten Fakt steht „Rätsel zu diesem Ort“ mit Art und
Schwierigkeit, von leicht nach schwer. Die Frage steht erst auf der Seite des Rätsels.
Hat ein Fakt keine Rätsel in der Sprache der App, fehlt der Abschnitt (J39).

**Beantworten.** Es gibt vier Eingaben, mehr kennt die Datenbank nicht: Auswahl, freier
Text (auch für Zahlen), Himmelsrichtung und Zähler zum Antippen. Foto-Rätsel lassen sich
nicht veröffentlichen, ein Rätsel zum Ordnen gibt es nicht.

| Lage | Was dasteht |
|---|---|
| richtig | „Richtig!“, die gebuchten Coins, die Erklärung |
| schon früher gelöst | dasselbe ohne Coins, dafür „Coins gibt es dafür nur einmal“ |
| falsch, ein Versuch übrig | „Nicht ganz. Du hast noch einen Versuch.“, die Eingabe bleibt |
| falsch, kein Versuch übrig | ab wann es wieder geht, mit Uhrzeit |
| kein Netz oder keine Antwort | „Keine Antwort vom Server“, die Eingabe bleibt |
| das Rätsel wurde gerade geändert | die neue Fassung und der Satz, dass der Versuch nicht zählt |
| als Gast | die Frage und der Knopf „Anmelden“, danach geht es auf derselben Seite weiter |
| Rätsel fehlt auf Englisch | das steht da, in der Jagd mit „Station überspringen“ |

**Tipps** (P15, J30). Der erste Tipp auf den Knopf holt die Liste. Kostet der nächste
nichts, steht er gleich da. Kostet er etwas, erscheint zuerst der Preis, gekauft wird
beim zweiten Antippen. Gäste sehen keine Tipps.

**In der Schnitzeljagd.** Ab 150 m vor der Station (so die PWA) zeigt die Pille „Rätsel
öffnen“. Nach der Antwort sammelt die App den Fakt der Station mit, auch nach einer
falschen. Wer weiter als 50 m weg steht, liest den Grund und kann näher kommen. Danach
geht es zur nächsten Station und am Ende zum Ergebnis: verdiente Coins, gelöst,
verpasst, übersprungen, Dauer.

## 2. Was der Server entscheidet

- **Richtig oder falsch.** Die App kennt die Lösung nicht und hat keinen eigenen
  Vergleich. Solange die Antwort aussteht, steht „Wird geprüft …“ da.
- **Coins.** Kontostand, „+10 Coins“ und die Summe der Jagd kommen aus den Antworten von
  `submit_puzzle_answer` und `collect_fact`. Die Punkte der PWA, die nie jemand
  gutgeschrieben hat (E-44), gibt es nicht mehr.
- **Sperren.** Zwei Versuche bei Texteingabe, einer bei Auswahl und Kompass, je Konto und
  Rätsel in 24 Stunden.

Jede Antwort trägt eine Kennung. Bleibt die Rückmeldung aus, schickt die Wiederholung
derselben Eingabe dieselbe Kennung, und der Server zählt einmal. Eine andere Eingabe ist
ein neuer Versuch.

**Einen Standort prüft der Server bei Rätseln nicht**, auch nicht, ob der Fakt gesammelt
ist. Die Fehler „zu weit weg“, „Messung zu alt“ und „nicht gesammelt“ gibt es deshalb nur
beim Sammeln. Wer die Schnittstelle direkt anspricht, kann ein Rätsel vom Sofa lösen und
bekommt einmalig 10 Coins.

## 3. Entscheidungen

- **Rätsel nur an gesammelten Fakten und nur in der Akte** (J39).
- **Der Stand eines Rätsels gehört zu Konto und Rätsel** (E-100). Nach einem Kontowechsel
  ist vom anderen Konto nichts zu sehen, und eine späte Antwort landet bei dem, der
  gefragt hat.
- **Die Station gilt als erledigt, sobald der Server geantwortet hat**, nicht erst beim
  Weitertippen. Wer die Seite vorher schließt, verliert nichts.
- **An der Akte gelöst, dann in der Jagd wieder dran:** die Station zählt als gelöst, die
  Coins von vorher zählen nicht zur Jagd.
- **Nur ein Weg-Hinweis je Station, kostenlos.** Für die Hinweise zu 20 und 30 Münzen gibt
  es auf dem Server weder Preis noch Abzug (D17). Der Satz „Pro Station kannst du
  Hinweise kaufen“ ist beim Einstellen der Jagd deshalb weg. Den kostenlosen liefert seit
  P52 der Server, in der Sprache der App oder gar nicht.
- **Gelöst und gesperrt kommen vom Server** (P52), beim Start, nach dem Anmelden und bei
  jedem Kontowechsel. Scheitert das, gilt der Stand als unbekannt: alles bleibt spielbar,
  und beim Start einer Jagd steht ein Satz dazu. Was die App selbst gerade erfahren hat,
  nimmt eine späte Antwort nicht zurück.
- **In die Jagd kommt nur, was offen ist und was es in der Sprache der App gibt** (P52).
  Bleibt nichts übrig, nennt die App den Grund: Stadt, Themen, Sprache oder alles erledigt.
- **Der Hinweis gilt dem Ort, den man gerade sucht.** So macht es die PWA seit Oktober,
  E-60 ist damit erledigt.
- **Ohne passende Themen keine Jagd** (P51). Früher fiel die Auswahl still weg. „Geschichte“
  nimmt auch `dark` mit, „Architektur“ auch `kirche`, „Kurioses“ auch `kul`.

## 4. Am Emulator gesehen

| Schritt | Ergebnis |
|---|---|
| Gast öffnet ein Rätsel und meldet sich an | kommt zum Rätsel zurück |
| Tipp 1 | sofort da, kostenlos |
| Antwort ohne Netz | Meldung, „Paul“ bleibt stehen, 0 Zeilen in `app.puzzle_attempts` |
| dieselbe Antwort mit Netz | falsch, 1 Zeile, „noch einen Versuch“ |
| richtige Antwort | „+10 Coins“; App 10, `app.wallet_balances` 10 |
| Thema „Natur“ (in Göttingen keins) | „Zu deinen Themen gibt es hier noch keine Rätsel.“ |
| Thema „Persönlichkeit“, 5 Stationen, zu Ende gespielt | 3 gelöst, 1 verpasst, 1 übersprungen; 120 Coins im Ergebnis, Konto 10 → 130 in App und Datenbank |
| Englisch: Thema, Auswahl-Rätsel, Tipp, Ergebnis | alles englisch, 60 Coins, Konto 190 |
| Fakt-Text auf Deutsch | linksbündig, keine Lücken |

Am selben Abend mit P52 und P09c:

| Schritt | Ergebnis |
|---|---|
| ein Rätsel gelöst, eins gesperrt, App beendet und neu gestartet | „Gelöst!“ in der Liste und am Rätsel, beim zweiten die Sperre mit Uhrzeit |
| alles gelöst außer an zwei Fakten (Zeilen von Hand angelegt) | Jagd mit genau 2 Stationen und dem Satz dazu |
| alles gelöst | „Hier ist gerade kein Rätsel für dich offen“, die Auswahl bleibt stehen |
| als Gast gemerkt, dann angemeldet | Zeile in `app.saved_facts`, nach dem Neustart unter „Gemerkt“ |
| Merken zurücknehmen ohne Netz | Zeichen springt zurück, Meldung, Zeile unverändert |

Dabei aufgefallen und gleich behoben: in der Jagd stand bei einem vorher gelösten Rätsel
noch einmal „+10 Coins“, die Rätsel waren ungeordnet, und der Satz vom Hinweiskauf stand
noch da.

## 5. Was fehlt

- **P21b:** eine Jagd überlebt keinen Neustart (E-65), und die Weg-Hinweise zum Kaufen.
- Nach einem Neustart steht an einem gelösten Rätsel „Gelöst“, aber nicht mehr die
  Erklärung (E-140, D18).
- Sammelt jemand den Fakt während der Jagd über die Karte statt am Rätsel, stehen diese
  Coins im Konto, aber nicht in der Summe der Jagd.

## 6. Was ein echtes Telefon braucht

- Laufen mit echtem GPS: geht „Rätsel öffnen“ bei 150 m zuverlässig auf, und kommt die
  Ortung am Rätsel unter 30 m Genauigkeit?
- Funkloch mitten in der Antwort, also abgeschickt und dann weg. Am Emulator war das Netz
  schon vorher aus.
- Tastatur, TalkBack und VoiceOver, dazu iOS überhaupt.
- Sonne auf dem Bildschirm: sind die blassen Auswahlfelder draußen gut genug zu sehen?
