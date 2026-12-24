# Store-Eintrag App Store (P86)

Stand 22.12.2026. **Entwurf für Janek**, nichts davon ist in App Store Connect
eingetragen. Freigabe der Texte: J85 in `docs/rebuild/fragen.md`. Der Eintrag
für Google und die Herleitung der Datenangaben stehen in
`eintrag-google-play.md`; hier steht nur, was Apple anders fragt. Die
App-Privacy-Angaben müssen zu `ios/Runner/PrivacyInfo.xcprivacy` passen. Seit
P85 tun sie das für jeden Typ (E-257 behoben), und
`test/app/release_config_test.dart` hält das Manifest fest.

Zeichenzahlen wie bei Google per Skript gezählt. Apple misst die Schlüsselwörter
nach verbreiteter Erfahrung in Bytes, nicht in Zeichen, und ein Umlaut kostet
in UTF-8 zwei Bytes. Deshalb stehen dort beide Zahlen, und die Bytes bleiben
unter 100. [PRÜFEN: ob App Store Connect Zeichen oder Bytes zählt; mit Bytes
unter 100 ist beides erfüllt]

## 1. Texte

### Name (höchstens 30 Zeichen)

Deutsch, **22 Zeichen**:

<!-- feld: as.de.name max=30 -->
```text
FACT: Stadtgeschichten
```

Englisch, **18 Zeichen**:

<!-- feld: as.en.name max=30 -->
```text
FACT: City Stories
```

Gleich wie der Titel bei Google. Der Name muss im App Store einmalig sein.
[PRÜFEN: Verfügbarkeit beim Anlegen in App Store Connect; ausweichen auf
„FACT: Stadtgeschichten vor Ort“ (30) und „FACT: City Stories on Site“ (26)]

### Untertitel (höchstens 30 Zeichen)

Deutsch, **26 Zeichen**:

<!-- feld: as.de.untertitel max=30 -->
```text
Sammle Geschichten vor Ort
```

Englisch, **27 Zeichen**:

<!-- feld: as.en.untertitel max=30 -->
```text
Stories you collect on site
```

Der Untertitel lässt sich nur mit einer neuen Version ändern, der Werbetext
jederzeit. Deshalb steht München im Werbetext und nicht hier.

### Werbetext (höchstens 170 Zeichen)

Deutsch, **156 Zeichen**:

<!-- feld: as.de.werbetext max=170 -->
```text
Zum Start in München: Geh zu den Orten, an denen etwas passiert ist, und sammle ihre Geschichten. Jeden Tag kommt eine neue dazu, mit einer Frage zum Raten.
```

Englisch, **144 Zeichen**:

<!-- feld: as.en.werbetext max=170 -->
```text
Starting in Munich: walk to the places where something happened and collect their stories. Every day brings a new one, with a question to guess.
```

### Beschreibung (höchstens 4000 Zeichen)

**Wortgleich mit der vollständigen Beschreibung bei Google**
(`eintrag-google-play.md`, Felder `gp.de.lang` mit 2332 und `gp.en.lang` mit
2188 Zeichen). Der Text nennt keine andere Plattform und keine Preise, beides
verbietet Apple in Metadaten. Nur eine Fassung zu pflegen verhindert, dass die
beiden Stores Verschiedenes versprechen.

### Schlüsselwörter (höchstens 100, durch Komma getrennt, ohne Leerzeichen danach)

Wörter aus Name und Untertitel wertet Apple ohnehin aus; sie stehen hier nicht
noch einmal. Nichts, was v1 nicht hat (keine Touren, E3).

Deutsch, **94 Zeichen, 99 Bytes**:

<!-- feld: as.de.keywords max=100 bytes=100 -->
```text
München,Stadtführer,Sehenswürdigkeiten,Schnitzeljagd,Rätsel,Stadtspiel,Reiseführer,Bayern,Quiz
```

Englisch, **92 Zeichen, 92 Bytes**:

<!-- feld: as.en.keywords max=100 bytes=100 -->
```text
Munich,guide,sightseeing,scavenger hunt,riddles,trivia,history,landmarks,Bavaria,travel,quiz
```

## 2. Weitere Felder

| Feld | Antwort | Begründung |
|---|---|---|
| Primäre Kategorie | **Reisen** | wie bei Google |
| Sekundäre Kategorie | **Bildung** | „Spiele“ als zweite Kategorie zöge die Unterkategorien für Spiele nach sich |
| Preis | kostenlos | |
| In-App-Käufe | keine | keine Bezahl-Abhängigkeit, Coins nur fürs Spielen |
| Support-URL (Pflicht) | [PRÜFEN: Hilfe-Seite auf www.fact-guide.com, J81; Text `docs/legal/support.de.md`] | |
| Marketing-URL | https://www.fact-guide.com | J71 |
| Datenschutz-URL (Pflicht) | [PRÜFEN: Adresse nach J81] | |
| Copyright | „2027 Janek Postpischil“ [PRÜFEN: Jahr der Veröffentlichung; als Person angemeldet, J70] | |
| Geräte | nur iPhone | `TARGETED_DEVICE_FAMILY = 1` (P82) |
| Anmeldung mit Apple | nicht nötig | Richtlinie 4.8 greift nur bei Anmeldung über Dritte; FACT kennt nur E-Mail und Passwort |
| Verschlüsselung | nur Standard, keine Dokumente nötig | `ITSAppUsesNonExemptEncryption = false` (P82) |

## 3. App Privacy („Datenschutzangaben“)

| Frage | Antwort |
|---|---|
| Erheben Sie oder Partner Daten aus dieser App? | Ja |
| Tracking (Daten mit fremden Daten verknüpft oder an Datenhändler) | Nein, bei keinem Typ; `NSPrivacyTracking` ist `false`, keine Tracking-Domains |

Jeder Typ unten ist **mit der Identität verknüpft** (Ausnahme: Absturzdaten)
und dient der **App-Funktionalität**. Bei Apple schließt das Betrugsvorbeugung und Sicherheit
ein, also auch die Prüfung „höchstens 50 m“ beim Sammeln.

| Apple-Kategorie, Typ | Angeben | Im Manifest | Was genau |
|---|---|---|---|
| Kontaktinformationen, **E-Mail-Adresse** | Ja | ja (`EmailAddress`) | Anmeldung, Bestätigungs- und Passwort-Mails |
| Standort, **genauer Standort** | Ja | ja (`PreciseLocation`) | Beim Sammeln geprüft (nur Prüfsumme gespeichert), beim Einreichen einer Geschichte wird der eingestellte Ort gespeichert, voreingestellt der eigene Standort, und ist nach Freigabe ihr öffentlicher Ort (P99). Bei „Weg zeigen“ und beim Planen eines Rundgangs (dort der Startpunkt, P142) geht er auf etwa zehn Meter gerundet über unseren Server an openrouteservice (HeiGIT), ohne Konto und IP-Adresse, und wird bei uns nicht gespeichert (P41) |
| Standort, ungefährer Standort | Nein | nein | |
| Identifikatoren, **Benutzer-ID** | Ja | ja (`UserID`) | Benutzername, öffentliche Kennung, Konto-ID |
| Nutzerinhalte, **andere Nutzerinhalte** | Ja | ja (`OtherUserContent`) | Eingereichte Geschichten; Meldungen mit Grund und optionalem Satz (P84) |
| Nutzerinhalte, **Gameplay-Inhalte** | Ja | ja (`GameplayContent`) | Sammlung, Merkliste, Coins, Punkte, Level, Medaillen, Kiosk, Rätselantworten, Tipps, Antworten auf die Geschichte des Tages, Blocks |
| Nutzungsdaten, **Produktinteraktion** | **Ja** | ja (`ProductInteraction`, seit P85) | Gelesen, übersprungen oder beantwortet bei der Geschichte des Tages (`app.daily_answers.action`, gesendet über `submit_daily_action`), Handlungsprotokoll (`private.audit_log`) |
| Sonstige Daten, **andere Datentypen** | **Ja** | ja (`OtherDataTypes`, seit P85) | Heimatort aus der Liste der FACT-Städte, freiwillig bei der Registrierung (`app.account_preferences.hometown_city_id`); Zeitzone des Geräts für die Geschichte des Tages (`set_daily_timezone`, `app.daily_account_settings.timezone`). Nicht als „ungefährer Standort“ geführt, weil keins von beiden eine Ortung ist: die Stadt wählt man aus einer Liste, die Zeitzone ist eine Geräteeinstellung. So steht es auch bei Google („sonstige Angaben“). [PRÜFEN: falls Apple bei der Prüfung „ungefährer Standort“ erwartet, Manifest und Formular gemeinsam umstellen] |
| Nutzerinhalte, Kundensupport | Nein | nein | Die Hilfe öffnet eine vorbereitete Mail in der Mail-App; was dann ankommt, verschickt der Nutzer selbst außerhalb der App. [PRÜFEN: Apple nimmt Daten, die außerhalb der App erhoben werden, aus; die vorbereitete Mail mit App-Version liegt an der Grenze] |
| Diagnose, **Absturzdaten** | **Ja, nicht verknüpft** | ja (`CrashData`, seit P88) | Fehlerberichte an Sentry in der EU, ohne Konto, Gerätekennung, Mail und Koordinaten (`docs/rebuild/p88-absturzberichte.md`). Gilt für Builds mit `SENTRY_DSN`; ohne sendet die App nichts, die Angabe schadet dann nicht |
| Diagnose, Leistungsdaten und andere Diagnosedaten | Nein | nein | Keine Leistungsmessung, keine Sitzungen. [PRÜFEN: Das Manifest von Sentry nennt beide Typen für seinen vollen Umfang; im Privacy Report beim ersten Archiv-Build ansehen] |
| Nutzungsdaten, **Suchverlauf** | [PRÜFEN] | nein | Nur die Adresssuche beim Einreichen einer Geschichte (P107): getippter Text, IP-Adresse und grob gerundete Kartenmitte gehen an Photon der komoot GmbH, nicht an unseren Server, ohne Konto. Apple zählt Daten nicht als erhoben, wenn sie nur für die Antwort gebraucht und danach nicht aufbewahrt werden; ob komoot sie aufbewahrt, ist nicht veröffentlicht. **Beim Wechsel des Anbieters vor dem Start neu ausfüllen** (P109), Manifest und Formular gemeinsam |
| Name, Telefonnummer, Adresse, Kontakte, Fotos, Audio, Browserverlauf, Finanzen, Gesundheit, Käufe, sensible Daten | Nein | nein | Kein Foto im Creator (D23); Kiosk-Käufe sind Spielgeld und zählen als Gameplay, nicht als „Käufe“ |

**Konto löschen.** Apple verlangt, dass eine App, in der man ein Konto anlegt,
das Löschen in der App selbst anbietet (Richtlinie 5.1.1(v)). Heute öffnet
„Konto löschen“ nur eine vorbereitete Mail (P73). Das reicht für die Prüfung
nach heutigem Stand nicht (E-258). [PRÜFEN: Wortlaut der Richtlinie und der
Seite „Offering account deletion in your app“ vor dem Einreichen nachlesen]

## 4. Altersfreigabe

Apples Fragebogen hat seit 2025 die Stufen 4+, 9+, 13+, 16+ und 18+. Was die
Münchner Fakten erzählen, steht in `eintrag-google-play.md`, Abschnitt 4.

| Frage | Antwort | Begründung |
|---|---|---|
| Jugendschutzeinstellungen in der App | Nein | |
| Altersprüfung | Nein | Die Bestätigung „mindestens 16“ (P90) ist eine Selbstauskunft, keine Prüfung |
| Uneingeschränkter Webzugang | Nein | Links öffnen im System-Browser, die WebView zeigt nur die lokale Spielfigur |
| Nutzergenerierte Inhalte | **Ja** | Geschichten nach Prüfung durch das Team, Benutzernamen in der Rangliste und auf Wunsch an der eigenen Geschichte (P111); Melden und Blockieren (P84) |
| Nachrichten und Chat | Nein | keine Kommentare, kein Chat (E3) |
| Werbung | Nein | |
| Obszöne Sprache oder derber Humor | Keine | |
| Horror- oder Angstthemen | Keine | Die Kategorie „Dunkel & Kriminell“ erzählt Kriminalfälle sachlich [PRÜFEN: Stichprobe der Startfakten] |
| Alkohol, Tabak oder Drogen, Konsum oder Erwähnung | **Selten oder schwach** | Brauereien, Hofbräuhaus, Weißbier |
| Medizinische Inhalte | Keine | |
| Anzügliche oder nicht jugendfreie Themen | **Selten oder schwach** | NS-Zeit, NSU-Morde, Hinrichtung der Geschwister Scholl |
| Sexuelle Inhalte oder Nacktheit | Keine | FKK im Englischen Garten nur als Erwähnung |
| Zeichentrick- oder Fantasy-Gewalt | Keine | |
| Realistische Gewalt | **Selten oder schwach** | geschichtliche Gewalt nur als Text, ohne Darstellung |
| Anhaltende grafische Gewalt | Keine | |
| Waffen | Keine | |
| Simuliertes Glücksspiel, Glücksspiel, Wettbewerbe, Lootboxen | Nein | Kiosk mit festen Preisen, keine Zufallspakete, keine Preise zu gewinnen |

Aus diesen Antworten ergibt sich voraussichtlich 13+. Die Zielgruppe ist ab 16
(J69). [PRÜFEN: ob App Store Connect erlaubt, die Freigabe von Hand auf 16+ zu
heben; sonst bleibt 13+ und die Altersgrenze steht in den Bedingungen und bei
der Registrierung]

## 5. Kontakt für die Prüfung

| Feld | Eintrag |
|---|---|
| Vorname, Nachname | Janek Postpischil |
| Telefon | [PRÜFEN: Nummer, unter der jemand während der Prüfung erreichbar ist] |
| E-Mail | support@fact-guide.com |
| Anmeldung erforderlich | Ja, für Sammeln mit Konto, Rätsel mit Coins, Kiosk und Einreichen |
| Prüferkonto, Benutzer und Passwort | [PRÜFERKONTO: direkt in App Store Connect eintragen, nie in dieses Repository]; Aufbau in `prueferpaket.md` Abschnitt 3 |
| Notizen für die Prüfung | englischer Text aus `prueferpaket.md` Abschnitt 2.2, mit dem Link zum Video (Abschnitt 4) |
