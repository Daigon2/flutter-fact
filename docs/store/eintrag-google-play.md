# Store-Eintrag Google Play (P86)

Stand 22.12.2026. **Entwurf für Janek**, nichts davon ist in der Play Console
eingetragen. Freigabe der Texte: J85 in `docs/rebuild/fragen.md`. Die Antworten
zu Datensicherheit und Altersfreigabe sind aus Code, Migrationen und
`docs/legal/README.md` abgeleitet und müssen zu den Rechtstexten in
`docs/legal/` passen; was nicht passt, steht als Befund E-256 bis E-258 in
`REBUILD_STATUS.md`. Der Eintrag für Apple steht in `eintrag-app-store.md`.

Die Zeichenzahlen hat ein Python-Skript gezählt, das jeden
`text`-Block unter einer Feldmarke liest (Unicode-Zeichen, Zeilenumbrüche
mitgezählt). Stellen mit `[PRÜFEN: …]` stehen immer außerhalb der Blöcke, damit
der Block genau so in die Console kopiert werden kann.

## 1. Texte

### Titel (höchstens 30 Zeichen)

Deutsch, **22 Zeichen**:

<!-- feld: gp.de.titel max=30 -->
```text
FACT: Stadtgeschichten
```

Englisch, **18 Zeichen**:

<!-- feld: gp.en.titel max=30 -->
```text
FACT: City Stories
```

„City stories“ ist der Name der PWA (`manifest.json`: „FACT · City stories“).
Der Titel nennt bewusst keine Stadt, weil weitere dazukommen sollen; München
steht im Text. [PRÜFEN: ob „FACT“ allein als Marke frei ist; eine Markenprüfung
hat niemand gemacht]

### Kurzbeschreibung (höchstens 80 Zeichen)

Deutsch, **68 Zeichen**:

<!-- feld: gp.de.kurz max=80 -->
```text
Stadtgeschichten dort, wo sie passiert sind. Geh hin und sammle sie.
```

Englisch, **64 Zeichen**, wortgleich mit `splash.pitch`:

<!-- feld: gp.en.kurz max=80 -->
```text
Stories about the places around you. Walk over and collect them.
```

### Vollständige Beschreibung (höchstens 4000 Zeichen)

Deutsch, **2277 Zeichen**:

<!-- feld: gp.de.lang max=4000 -->
```text
Lenin hat in Schwabing gewohnt. Und an der Alten Pinakothek sieht man bis heute, wo im Krieg die Bomben eingeschlagen haben. Man hat die Lücke mit schlichten Ziegeln geschlossen und den alten Schmuck weggelassen. In München liegt so eine Geschichte fast an jeder Ecke, nur steht selten ein Schild daneben.

FACT zeigt sie dir auf der Karte, an dem Ort, an dem sie passiert sind. Die ganze Geschichte gibt es erst, wenn du wirklich dort stehst: Die App prüft, ob du höchstens 50 Meter entfernt bist.

WAS DU IN FACT MACHEN KANNST

• Geschichten vor Ort sammeln. Über den Orten schweben Ballons auf der Karte. Geh hin, tippe auf Einsammeln, und die Geschichte kommt in dein Reisebuch. Wenn du willst, liest die App sie dir vor, und du kannst dir den Ort ansehen statt das Handy.

• Die Geschichte des Tages. Jeden Tag wartet eine neue Geschichte mit einer Frage. Du kannst mitraten oder einfach nur lesen.

• Rätsel. Zu vielen Orten gibt es ein Rätsel. Wer festhängt, holt sich einen Tipp.

• Schnitzeljagd. Such dir eine Schwierigkeit aus, dann schickt dich FACT mit Hinweisen von Station zu Station durch die Stadt.

• Reisebuch. Alles Gesammelte steht dort in Kapiteln, zum Nachlesen auf dem Sofa.

• Rangliste. Punkte gibt es fürs Sammeln, die Rangliste beginnt für jede Stadt jede Woche neu. Wer nicht darin stehen will, schaltet das im Profil aus.

• Coins und Kiosk. Coins verdienst du beim Spielen. Im Kiosk bekommst du dafür T-Shirts für deine Spielfigur, Einbände fürs Reisebuch und Titel fürs Profil. Mit echtem Geld kann man in FACT nichts kaufen.

• Eigene Geschichten. Du kennst eine, die noch fehlt? Schreib sie auf und reich sie ein. Unser Team liest jede Einreichung, bevor sie erscheint.

OHNE KONTO AUSPROBIEREN

Du kannst gleich loslegen, ohne Anmeldung. Deine Sammlung bleibt dann auf dem Gerät. Legst du später ein Konto an, nimmt die App sie mit.

DEUTSCH UND ENGLISCH

Jede Geschichte gibt es auf Deutsch und auf Englisch. Die Sprache stellst du in der App um, unabhängig von der Sprache deines Telefons.

GUT ZU WISSEN

• Zum Start gibt es FACT in München.
• Den Standort nutzt FACT nur, solange die App geöffnet ist, nie im Hintergrund.
• Keine Werbung, kein Tracking.
• FACT ist für Menschen ab 16 Jahren.
• Fragen oder Probleme: support@fact-guide.com
```

Englisch, **2129 Zeichen**:

<!-- feld: gp.en.lang max=4000 -->
```text
Lenin lived in Schwabing. And on the Alte Pinakothek you can still see where the wartime bombs hit. The gap was closed with plain bricks, and the old ornament was simply left off. Munich has a story like that on almost every corner, but there is rarely a sign next to it.

FACT puts them on the map, at the spot where they happened. For the whole story, you have to actually be there: the app checks that you are within 50 metres.

WHAT YOU CAN DO IN FACT

• Collect stories on location. Balloons float above the places on the map. Walk over, tap Collect, and the story goes into your travel book. If you like, the app reads it out loud, so you can look at the place instead of your phone.

• Story of the day. Every day there is a new story with a question. Guess along, or just read.

• Riddles. Many places come with a riddle. Stuck? Get a hint.

• Scavenger hunt. Pick a difficulty, and FACT sends you through the city from one stop to the next, with clues along the way.

• Travel book. Everything you have collected is there in chapters, to read again on the sofa.

• Leaderboard. You score points for collecting, and each city gets a fresh leaderboard every week. If you would rather not appear on it, switch that off in your profile.

• Coins and shop. You earn coins by playing. In the shop you swap them for T-shirts for your character, covers for your travel book and titles for your profile. Nothing in FACT can be bought with real money.

• Your own stories. Know one that is missing? Write it down and submit it. Our team reads every submission before it goes live.

TRY IT WITHOUT AN ACCOUNT

You can start right away, no sign-up needed. Your collection then stays on your device. If you create an account later, the app brings it along.

GERMAN AND ENGLISH

Every story is available in German and in English. You choose the language in the app, whatever language your phone is set to.

GOOD TO KNOW

• FACT starts in Munich.
• FACT only uses your location while the app is open, never in the background.
• No ads, no tracking.
• FACT is for people aged 16 and over.
• Questions or problems: support@fact-guide.com
```

Prüfstellen zu den Texten:

- [PRÜFEN: Lenin in Schwabing und die Alte Pinakothek müssen zum Start als
  Fakten in der Live-Datenbank stehen und dort dasselbe erzählen; die
  Live-Datenbank ist heute leer. Vorlage in der PWA: `muenchen-data*.jsx`,
  „Lenin lebte in München …“ und „Die Alte Pinakothek hat Einschusslöcher …“.
  Der Satz über die Ziegel folgt dem bekannten Wiederaufbau durch Hans
  Döllgast, nicht dem Titel des PWA-Fakts, der von Einschusslöchern spricht.
  Fakt und Store-Text müssen dasselbe sagen, bevor der Text online geht]
- [PRÜFEN: Schnitzeljagd mit Schwierigkeit und der Kiosk mit genau diesen drei
  Gruppen sind gebaut (Schritte 34 bis 39, P59, `kiosk.group*`); zum Start
  brauchen beide Inhalte in der Live-Datenbank]
- [PRÜFEN: „Unser Team liest jede Einreichung“ stimmt erst mit der Seite für die
  Redaktion (P141)]
- „Den Anfang liest du von überall“ ist gestrichen: Erst ein Teil der
  Geschichten hat einen Anfang (J127, E-732). Haben ihn alle, darf der Satz
  zurück.
- Großbuchstaben in Zwischenzeilen sind in Google Play üblich, weil der Text
  kein Markdown kennt. Emojis und Wörter wie „beste“ oder „Nr. 1“ verbietet die
  Richtlinie für Metadaten; der Text hat keine.

## 2. Einordnung und Kontakt

| Feld | Antwort | Begründung |
|---|---|---|
| App oder Spiel | App | Kern ist der Stadtführer; Punkte und Rangliste sind Beiwerk. Als Spiel stünde FACT neben reinen Spielen und müsste dort bestehen. |
| Kategorie | **Reisen & Lokales** (Travel & Local) | Inhalte hängen an Orten einer Stadt. Ausweichkategorie: Bildung. |
| Tags | Stadtführer, Sehenswürdigkeiten, Geschichte [PRÜFEN: Auswahl, die Play Console bietet nur eine feste Liste] | |
| E-Mail | support@fact-guide.com | J70, J71; dieselbe Adresse wie in Impressum und Hilfe |
| Website | https://www.fact-guide.com | J71 |
| Telefon | leer lassen [PRÜFEN: Pflicht nur für die öffentlichen Händlerangaben, nicht für den Eintrag] | |
| Datenschutzerklärung | [PRÜFEN: Adresse auf www.fact-guide.com, J81] | Entwurf `docs/legal/datenschutz.de.md`, `privacy.en.md` |
| Werbung | Nein | kein Werbe-SDK in `pubspec.yaml` |
| In-App-Käufe | Nein | keine Bezahl-Abhängigkeit in `pubspec.yaml`; der Kiosk kauft mit Coins (`buy_cosmetic_item`), Coins gibt es nur fürs Spielen |
| App-Zugriff | Teile brauchen ein Konto; Prüferkonto und Anleitung in `prueferpaket.md` (Abschnitte 2.3 und 3) | Zugangsdaten nur in der Play Console, nie im Repository |

## 3. Datensicherheit

Grundlage: Code und Migrationen, wie in `docs/legal/README.md` belegt.
Supabase, der Mailanbieter und Hostinger arbeiten in unserem Auftrag und gelten
bei Google deshalb nicht als „Weitergabe“.

### Allgemeine Fragen

| Frage | Antwort | Beleg |
|---|---|---|
| Erhebt oder teilt die App Nutzerdaten der Pflichtkategorien? | Ja | Konto, Sammlung, Standort beim Sammeln und als voreingestellter Ort einer eingereichten Geschichte |
| Werden alle Daten bei der Übertragung verschlüsselt? | Ja | Supabase nur über HTTPS; Karte über `https://tiles.openfreemap.org` (`assets/map/fact_map_style.json`); kein `http://` in `lib/`, kein `usesCleartextTraffic`, kein `NSAllowsArbitraryLoads` |
| Können Nutzer verlangen, dass ihre Daten gelöscht werden? | Ja | heute per E-Mail an support@fact-guide.com, innerhalb eines Monats (J67, J72, P73) |
| Können Nutzer in der App ein Konto anlegen? | Ja, mit E-Mail und Passwort („Nutzername und Passwort“) | `signUpWithPassword`; keine Anmeldung über Google, Apple oder andere |
| Adresse zum Löschen des Kontos | [PRÜFEN: Adresse auf www.fact-guide.com (J81); Text `docs/legal/konto-loeschen.de.md`] | |
| Unabhängige Sicherheitsprüfung | Nein | |
| Families-Richtlinie | nicht zutreffend, Zielgruppe ab 16 | J69 |

**Löschweg, ehrlich gesagt:** Die Anfrage per E-Mail ist für Google ein
zulässiger Weg. Erledigen kann das Team sie heute aber nicht, weil sich ein
fremdes Konto nicht löschen lässt (E-209). Solange P79 nicht live ist, wäre
„Ja“ eine Zusage ohne Ablauf. [PRÜFEN: vor dem Einreichen muss der Ablauf aus
D10 stehen]

### Datentypen

„Optional“ heißt bei Google: Wer die App nutzt, kann die Erhebung vermeiden. Bei
FACT ist das Konto freiwillig, Gäste spielen ohne Server-Konto, und der
Standort ist eine Erlaubnis, die man verweigern kann. Darum steht unten überall
„optional“, außer bei den Absturzprotokollen: die lassen sich nicht abwählen
(J87). [PRÜFEN: ob Google „optional“ für Daten akzeptiert, die mit Konto
immer anfallen; sonst bei E-Mail, Nutzer-IDs und Spielaktionen „erforderlich“]

| Kategorie, Datentyp | Erhoben | Geteilt | Zweck | Optional | Was genau, Beleg |
|---|---|---|---|---|---|
| Standort, **genauer Standort** | Ja | Nein | App-Funktionen; Betrugsprävention und Sicherheit | optional | Beim Sammeln Breite, Länge, Genauigkeit, Messzeit an `collect_fact`; gespeichert wird nur eine Prüfsumme, aber die Sammlung zeigt Ort und Zeit (E-238). Beim Einreichen einer Geschichte wird der eingestellte Ort in `app.fact_submissions.draft_payload` gespeichert; voreingestellt ist der eigene Standort, man kann eine Adresse suchen oder eine andere Stelle auf der Karte wählen (P99, P107). Bei „Weg zeigen“ und beim Planen eines Rundgangs (dort der Startpunkt, P142) geht der Standort auf etwa zehn Meter gerundet über unseren Server an openrouteservice (HeiGIT), ohne Konto und IP-Adresse (P41) [PRÜFEN: „geteilt“, falls HeiGIT nicht in unserem Auftrag verarbeitet]. Nur im Vordergrund. Nicht flüchtig, wegen der Geschichten. |
| Standort, ungefährer Standort | Nein | Nein | | | Kein `ACCESS_BACKGROUND_LOCATION`, keine Ableitung aus der IP. Heimatort und Zeitzone siehe unten. |
| Personenbezogene Daten, **E-Mail-Adresse** | Ja | Nein | App-Funktionen; Kontoverwaltung | optional | Anmeldung, Bestätigungs- und Passwort-Mails |
| Personenbezogene Daten, **Nutzer-IDs** | Ja | Nein | App-Funktionen; Kontoverwaltung | optional | Benutzername, zufällige öffentliche Kennung, Konto-ID von Supabase |
| Personenbezogene Daten, Name | Nein | | | | Der Benutzername ist kein bürgerlicher Name; er erlaubt nur `a-z0-9_` |
| Personenbezogene Daten, **sonstige Angaben** | Ja | Nein | App-Funktionen | optional | Heimatort aus der Liste der FACT-Städte (freiwillig); Zeitzone des Geräts für die Geschichte des Tages. [PRÜFEN: ob beides hier hingehört oder gar nicht anzugeben ist; Empfehlung: angeben, schadet nicht] |
| App-Aktivitäten, **App-Interaktionen** | Ja | Nein | App-Funktionen; Betrugsprävention und Sicherheit | optional | Geschichte des Tages gelesen, übersprungen, beantwortet (`app.daily_answers`); Protokoll bestimmter Handlungen (`private.audit_log`); Quittungen je Befehl (`private.command_receipts`) |
| App-Aktivitäten, **sonstige von Nutzern erstellte Inhalte** | Ja | Nein | App-Funktionen | optional | Eingereichte Geschichten (Titel, Text, Kategorie, Quelle, Sprache); Meldungen mit Grund und optionalem Satz bis 500 Zeichen (`app.content_reports`, P84) |
| App-Aktivitäten, **sonstige Aktionen** | Ja | Nein | App-Funktionen | optional | Gesammelte und gemerkte Fakten, Coins, Punkte, Level, Medaillen, Kiosk-Käufe gegen Coins, Rätselantworten und Tipps, Blocks (`app.user_blocks`, P84) |
| App-Aktivitäten, Suchverlauf in der App | [PRÜFEN] | [PRÜFEN] | App-Funktionen | optional | Die Städtesuche läuft auf dem Gerät [PRÜFEN: ob die Städtesuche lokal filtert]. Die Adresssuche beim Einreichen einer Geschichte (P107) schickt den getippten Text, die Sprache und die auf etwa zehn Kilometer gerundete Kartenmitte an Photon der komoot GmbH. Das ist keine Verarbeitung in unserem Auftrag, also eher „geteilt“; ob Google die Suche als vom Nutzer veranlasst ausnimmt, ist offen. **Beim Wechsel des Anbieters vor dem Start neu ausfüllen** (P109) |
| App-Informationen und Leistung, **Absturzprotokolle** | Ja | Nein | App-Funktionen; Analyse | erforderlich | Fehlerberichte an Sentry in der EU, ohne Konto, Gerätekennung, Mail und Koordinaten (P88, `docs/rebuild/p88-absturzberichte.md`). Nicht geteilt, weil Sentry im Auftrag verarbeitet [PRÜFEN: Vertrag zur Auftragsverarbeitung geschlossen]. Gilt für Builds mit `SENTRY_DSN`. |
| App-Informationen und Leistung, Diagnosedaten | Nein | | | | Keine Leistungsmessung, keine Sitzungen, kein Akku- oder Speicherstand |
| Geräte- oder andere IDs | Nein | | | | Keine Werbe-ID, keine Geräte-ID; die Sitzung gehört zum Konto, nicht zum Gerät |
| Finanzdaten, Gesundheit, Nachrichten, Fotos und Videos, Audio, Dateien, Kalender, Kontakte, Web-Browsing, installierte Apps | Nein | | | | Kein Foto im Creator (D23), Sprachausgabe auf dem Gerät, kein Zugriff auf Kontakte oder Kalender |

**Warum „nicht geteilt“, obwohl andere etwas sehen:** In der Rangliste stehen
Benutzername, Punkte und Platz, auf der Spielerkarte die angelegten Sachen und
Medaillen. Eine veröffentlichte Geschichte zeigt ihren Ort. Wer sie geschrieben
hat, steht nur dabei, wenn die Person ihren Benutzernamen dafür selbst
einschaltet (P111); ab Werk ist das aus. Google zählt Daten, die Nutzer bewusst und erkennbar
veröffentlichen, nicht als Weitergabe. Die Rangliste ist allerdings
voreingestellt sichtbar (J22). [PRÜFEN: ob Google eine voreingestellte
Sichtbarkeit noch als „vom Nutzer veranlasst“ ansieht; sonst Benutzername als
„geteilt“ angeben]

**Nicht im Formular, aber in der Erklärung:** OpenFreeMap bekommt beim Laden
der Karte die IP-Adresse, Photon (komoot GmbH) bei der Adresssuche im Creator.
openrouteservice bekommt sie nicht, dort fragt unser Server (P41). Die Bilder der Stadt-Einführungen liegen seit P95 in
der App und werden nicht mehr geladen. Google fragt die
IP-Adresse nicht als eigenen Datentyp ab, solange daraus kein Standort
abgeleitet wird.

## 4. Altersfreigabe (IARC-Fragebogen)

Die Fakten erzählen Stadtgeschichte, auch die dunklen Teile. Unter den
Münchner Fakten der PWA stehen zum Beispiel die NS-Zeit, die NSU-Morde, die
Hinrichtung von Sophie Scholl, die Sendlinger Mordweihnacht, Bier und das
FKK-Gelände im Englischen Garten (Kategorie „Dunkel & Kriminell“, `cat.dark`).
Alles als Text oder Foto eines Ortes, nichts davon als Darstellung.

| Frage | Antwort | Begründung |
|---|---|---|
| Kategorie des Fragebogens | Referenz, Nachrichten oder Bildung | Kern ist Wissen über Orte. [PRÜFEN: Google ordnet Apps mit Punkten und Rangliste manchmal als Spiel ein; dann den Spiele-Fragebogen nehmen, die Antworten bleiben dieselben] |
| Gewalt | Nein, keine Darstellung; geschichtliche Ereignisse nur als Text | |
| Angst und Horror | Nein | |
| Sexualität, Nacktheit | Nein | FKK nur als Erwähnung eines Ortes |
| Glücksspiel, simuliertes Glücksspiel | Nein | Kiosk verkauft feste Gegenstände zu festem Preis, keine Zufallspakete |
| Grobe Sprache | Nein | Redaktionelle Texte; Geschichten von Nutzern werden vor dem Erscheinen geprüft |
| Drogen, Alkohol, Tabak | Ja, Erwähnung von Alkohol | Brauereien, Hofbräuhaus, Weißbier; keine Aufforderung zum Trinken |
| Anstößige Symbole | Nein | NS-Geschichte nur als Text, keine Symbole [PRÜFEN: Bilder zu Fakten erscheinen heute nie (D4); kommen sie, neu prüfen] |
| Können Nutzer miteinander interagieren oder Inhalte austauschen? | Ja | Eingereichte Geschichten erscheinen nach Prüfung; Benutzernamen stehen in der Rangliste und, wenn die Person es will, an ihrer Geschichte (P111). Kein Chat, keine Kommentare (E3). Melden und Blockieren seit P84 (Server live seit 23.12.2026). |
| Teilt die App den aktuellen Standort mit anderen? | Nein | Der Ort einer eingereichten Geschichte wird erst nach Prüfung öffentlich, mit dem Benutzernamen nur, wenn die Person ihn dafür einschaltet (P111). Man stellt ihn selbst ein, und der Creator sagt vor dem Einreichen, dass ihn danach alle sehen (P99, J84). |
| Digitale Käufe | Nein | |
| Uneingeschränkter Internetzugang | Nein | Links öffnen im Browser des Systems; die WebView zeigt nur die lokale Spielfigur |

## 5. Zielgruppe und Inhalte

| Frage | Antwort |
|---|---|
| Altersgruppen der Zielgruppe | **16 bis 17** und **18 und älter** (J69) |
| Könnte die App unbeabsichtigt Kinder ansprechen? | Nein. Begründung für Google: Die Inhalte sind Stadtgeschichte für Erwachsene, auch Gewaltverbrechen und NS-Zeit; die Registrierung verlangt die Bestätigung „mindestens 16“ (P90). Spielfigur und Coins sind Beiwerk. [PRÜFEN: Google kann trotzdem nachfragen; die Antwort muss zu Screenshots und Icon passen. Die Bilder aus P87 zeigen auf der Karte die gezeichnete Spielfigur, dazu Coins und Medaillen, sonst vor allem Text] |
| Werbung | Nein |
| Nachrichten-App, Gesundheits-App, Finanzfunktionen, Behörden-App | Nein |
| COVID-19-Kontaktverfolgung | Nein |
| Standortzugriff im Hintergrund | Nein, deshalb keine Erklärung nötig |

**Erklärung zum genauen Standort.** Google verlangt sie ab dem 27.01.2027 von jeder App
mit `ACCESS_FINE_LOCATION`, das Formular gibt es seit Dezember 2026. Begründet werden Karte
**und** Sammeln zusammen, denn „Geschichten in der Nähe zeigen“ allein wäre zu wenig.
Ankreuzen: Live tracking, Search nearby, Other (Nachweis vor Ort). Nicht Navigation, solange
der Rundgang ausgeschaltet ist. Text zum Einfügen:

> While the user walks through the city with the app open, the map continuously shows their
> position and the distance to each story. A story can only be collected within 50 metres of
> the place, and the scavenger hunt gives distance clues along the way. Approximate location
> covers about 3 square kilometres, so it cannot show the right street or confirm that the
> user is on site. The location button is meant for one-time requests and expires with the
> app session. Users open and close FACT many times during a walk, and position and distance
> have to update continuously each time. The app uses location only while it is open.

Der letzte Satz ändert sich, sobald sich FACT beim Vorbeilaufen meldet (P147).
