# Datenschutzerklärung für die App FACT

> **Entwurf (P89), Stand 22.12.2026.** Zur rechtlichen Prüfung durch Janek
> Postpischil, nicht veröffentlichen. Jede Stelle mit `[PRÜFEN: …]` ist im Code
> nicht belegt oder hängt an einer offenen Entscheidung. Woher jede Aussage
> stammt, steht in `docs/legal/README.md`.

Stand dieser Erklärung: [DATUM DER VERÖFFENTLICHUNG]

## 1. Verantwortlicher

Janek Postpischil
Deisenhofener Straße 47
81539 München
Deutschland
E-Mail: support@fact-guide.com

Einen Datenschutzbeauftragten haben wir nicht benannt, weil keine Pflicht dazu
besteht. [PRÜFEN: § 38 BDSG, weniger als 20 Personen ständig mit der
Verarbeitung befasst]

## 2. Ohne Konto nutzen

Du kannst FACT als Gast benutzen. Dann legen wir auf unserem Server kein Konto
für dich an. Deine Sammlung, deine Merkliste, deine Antworten auf die Geschichte
des Tages, eine angefangene Schnitzeljagd und deine Einstellungen bleiben auf
deinem Gerät (Abschnitt 10).

Auch als Gast lädt die App Inhalte aus dem Netz: Städte, Fakten und Rätsel von
unserem Server (Abschnitt 9.1) und Kartenkacheln von OpenFreeMap (9.4). Die
Bilder der Stadt-Einführungen sind Teil der App (9.5). Dabei erhält der jeweilige
Server, wie bei jedem Abruf im Internet, deine IP-Adresse und technische
Angaben zur Anfrage. Als Gast sammelst du nur auf dem Gerät; dein Standort geht
dabei nicht an uns. Lässt du dir einen Weg zeigen, geht er auch ohne Konto hinaus
(Abschnitt 4). Legst du später ein Konto an oder meldest dich an, übernimmt
die App deine Gast-Sammlung einmal in dein Konto. Dabei gehen nur die Nummern
der Fakten an uns, kein Standort.

## 3. Dein Konto

Für ein Konto brauchen wir deine E-Mail-Adresse, ein Passwort und einen
Benutzernamen. Freiwillig kannst du einen Heimatort aus der Liste der
FACT-Städte wählen. Bei der Registrierung bestätigst du, dass du mindestens 16
Jahre alt bist (Abschnitt 13). Wir speichern dazu weder dein Alter noch dein
Geburtsdatum. [PRÜFEN: Bestätigung seit P90 in der App, Nachweis auf dem Server
offen (D34)]

Mit Konto speichern wir auf unserem Server:

| Was | Wozu |
|---|---|
| E-Mail-Adresse, Passwort (nur als Hash, nie im Klartext), Zeitpunkte der Anmeldung, aktive Sitzungen | Anmeldung, Bestätigungs- und Passwort-Mails |
| Anmeldeprotokoll des Anmeldedienstes mit E-Mail-Adresse und IP-Adresse | Sicherheit, Missbrauch erkennen [PRÜFEN: Inhalt und Frist bei Supabase Auth] |
| Benutzername, eine zufällige öffentliche Kennung, ob du in der Rangliste erscheinen willst | Spielerkarte und Rangliste, der Benutzername auf Wunsch auch an deinen Geschichten (Abschnitt 6) |
| Heimatort (falls gewählt), Sprache der Inhalte | Einstellungen |
| Zeitzone deines Geräts (zum Beispiel „Europe/Berlin“) | damit „heute“ bei der Geschichte des Tages dein Tag ist |
| Gesammelte Fakten mit Zeitpunkt und Art (vor Ort gesammelt oder ohne Netz notiert), gemerkte Fakten mit Zeitpunkt | Sammlung, Reisebuch, Stadtfortschritt |
| Coins, Erfahrungspunkte, Punkte und der Verlauf, wie du sie bekommen und ausgegeben hast | Spielstand, Level, Rangliste |
| Im Kiosk gegen Coins gekaufte und angelegte Gegenstände, Aussehen deiner Figur, Medaillen und die Medaillen auf deiner Karte | Spielerkarte, Figur |
| Antworten auf Rätsel (richtig oder falsch, Sprache, Zeitpunkt) und aufgedeckte Tipps | Rätsel, Belohnung |
| Deine Aktion bei der Geschichte des Tages (gelesen, übersprungen, beantwortet), deine Antwort, ob sie stimmte, Zeitpunkt und Zeitzone | Geschichte des Tages |
| Eingereichte Geschichten (Abschnitt 6) | Einreichen und Prüfen |
| Quittungen für jede Aktion, die etwas ändert: Art der Aktion, Zeitpunkt, Ergebnis und eine Prüfsumme der gesendeten Daten | damit eine wiederholte Anfrage (etwa nach Verbindungsabbruch) nichts doppelt bucht |
| Protokoll bestimmter Handlungen (etwa geänderte Einstellungen, eingereichte Geschichten) | Nachvollziehbarkeit, Missbrauch erkennen |

Coins und Gegenstände sind Spielgeld. FACT verkauft nichts gegen echtes Geld
und verarbeitet keine Zahlungsdaten.

Rechtsgrundlage ist Art. 6 Abs. 1 lit. b DSGVO: Wir brauchen diese Daten, um
dir das Spiel nach den Nutzungsbedingungen bereitzustellen. Anmeldeprotokolle,
Quittungen und das Handlungsprotokoll stützen wir zusätzlich auf Art. 6 Abs. 1
lit. f DSGVO; unser berechtigtes Interesse ist ein sicherer, nachvollziehbarer
Betrieb ohne doppelte Buchungen.

Bei der Registrierung speichert der Anmeldedienst deinen gewünschten
Benutzernamen und den gewählten Heimatort zunächst als Zusatzangabe am Login.
Der Heimatort wird dort nach dem Übernehmen wieder entfernt, der Benutzername
bleibt dort stehen, bis du dein Konto löschst.

## 4. Dein Standort

Die App fragt nach dem Standort, damit sie dir zeigt, was um dich herum
passiert ist, und damit du Fakten nur vor Ort sammeln kannst. Ohne Erlaubnis
kannst du die Karte trotzdem ansehen, aber nichts in deiner Nähe sammeln. Die
Erlaubnis kannst du jederzeit in den Einstellungen deines Telefons entziehen.
Die App fragt den Standort nur ab, solange sie geöffnet ist, nie im
Hintergrund.

Auf deinem Gerät nutzt die App den Standort für die Karte, die Entfernung zu
Fakten, die Schnitzeljagd und den Kompass. Dafür geht er nicht an uns.

**An uns geht ein Standort in genau vier Fällen:**

1. **Beim Sammeln mit Konto.** Die App schickt Breite, Länge, die Genauigkeit
   der Messung, den Zeitpunkt der Messung und die Nummer des Fakts. Der Server
   prüft damit, ob du höchstens 50 Meter entfernt bist. Die Koordinaten
   speichert er nicht; er behält nur eine Prüfsumme der Anfrage, um
   Wiederholungen zu erkennen. Gespeichert wird aber, **dass** du diesen Fakt zu
   diesem Zeitpunkt gesammelt hast. Weil jeder Fakt einen festen Ort hat, zeigt
   deine Sammlung damit, wann du ungefähr wo warst. Diese Sammlung sehen nur du
   und, soweit für den Betrieb nötig, wir. Ohne Netz notiert die App einen Fakt
   und schickt später nur dessen Nummer, ohne Standort.
2. **Beim Einreichen einer Geschichte.** Jede Geschichte hat einen Ort.
   Voreingestellt ist dein eigener genauer Standort. Du kannst stattdessen eine
   Adresse suchen oder eine andere Stelle auf der Karte wählen. Die App schickt
   nur den Ort, den du eingestellt hast. Er wird mit der Geschichte gespeichert und
   wird, wenn wir sie veröffentlichen, zu ihrem öffentlichen Ort auf der Karte
   (Abschnitt 6). Wählst du eine andere Stelle, erfahren wir nicht, wo du selbst
   bist. Was bei der Suche nach einer Adresse passiert, steht in Abschnitt 9.8.
3. **Wenn du auf „Weg zeigen“ tippst.** Die App schickt deinen Standort, auf
   ungefähr zehn Meter gerundet, und den Ort des Fakts an unseren Server. Auf dem
   Rückweg eines Rundgangs ist das Ziel dein Startpunkt, ebenso gerundet. Der Server fragt
   damit beim Dienst openrouteservice nach dem Fußweg (Abschnitt 9.9). Solange du
   dir den Weg zeigen lässt und die Karte zu sehen ist, schickt die App deinen
   aktuellen Standort erneut: wenn du vom Weg abkommst, oder wenn noch kein Weg
   gekommen ist und du mindestens 100 Meter weitergegangen bist. Insgesamt sind das
   höchstens zehn Anfragen, bis du den Weg ausblendest oder ein anderes Ziel wählst.
   Angaben zu deinem Konto schickt sie dabei nicht mit, auch wenn du angemeldet
   bist. Wir speichern weder deinen Standort noch den Weg. Bei Zielen, die mehr als
   zehn Kilometer entfernt sind, fragt die App nicht.
4. **Wenn du einen Rundgang planst.** Steht der Vorschlag, schickt die App den
   Startpunkt, auf ungefähr zehn Meter gerundet, und die Orte der Stopps an unseren
   Server. Der Startpunkt ist dein Standort, wenn du keinen anderen wählst. Der Server
   fragt damit bei openrouteservice nach dem Fußweg über alle Stopps (Abschnitt 9.9).
   Änderst du den Rundgang, fragt die App neu, höchstens zehnmal, bis du das Planen
   schließt. Angaben zu deinem Konto schickt sie nicht mit, und wir speichern weder den
   Startpunkt noch den Weg. [PRÜFEN: Dieser Fall und der Satz zum Rückweg in Fall 3
   gelten erst, wenn der Schalter `walking-tour` an ist]

Dieselben vier Fälle nennt die App vor der Standortabfrage, auf der Erklärkarte hinter
dem Link „Was mit deinem Standort passiert“.

Rechtsgrundlage ist Art. 6 Abs. 1 lit. b DSGVO. Den Zugriff auf den Standort am
Gerät erlaubst du über die Abfrage deines Betriebssystems.

## 5. Was andere sehen

**Rangliste und Spielerkarte.** Sobald du einen Benutzernamen hast, erscheinst
du in den Ranglisten. Dort stehen dein Benutzername, deine Punkte und dein
Platz, auch in der Wochenrangliste einer Stadt. Wer in der Rangliste einer Stadt
steht, hat in dieser Woche dort gesammelt oder ein Rätsel zu einem Fakt dieser
Stadt gelöst. Auf deiner Spielerkarte sieht man
zusätzlich deine angelegten Gegenstände und die Medaillen, die du ausgewählt
hast. Deine E-Mail-Adresse, deinen Heimatort und deine Sammlung sieht niemand.

Im Profil kannst du „In der Rangliste zeigen“ ausschalten. Dann erscheinst du in
keiner Rangliste mehr, und deine Spielerkarte ist für andere nicht mehr
abrufbar.

Die Ranglisten sind technisch auch ohne Konto abrufbar.

Rechtsgrundlage ist Art. 6 Abs. 1 lit. b DSGVO, weil die Rangliste Teil des
Spiels ist, und für die Grundeinstellung „sichtbar“ Art. 6 Abs. 1 lit. f DSGVO.
[PRÜFEN: ob die Grundeinstellung „sichtbar“ so tragfähig ist (J22)]

**Melden und Blockieren.** Mit Konto kannst du eine veröffentlichte Geschichte
oder eine Person aus der Rangliste melden. Wir speichern dann, wer gemeldet hat, was gemeldet
wurde, den Grund aus der Liste, deinen freiwilligen Satz (höchstens 500
Zeichen), den Zeitpunkt und später, wie unsere Moderation entschieden hat und
mit welcher Notiz. Die Meldung sieht nur unsere Moderation, und auch sie sieht
in ihrer Liste nicht, wer gemeldet hat; die gemeldete Person erfährt es nie.
Blockierst du jemanden, speichern wir, wer wen blockiert und ob es um die
Rangliste oder um Geschichten geht, bei Geschichten auch, an welcher es
geschah. Die blockierte Person erfährt davon nichts. Du kannst jeden Block im
Profil wieder aufheben, dann löschen wir ihn. Löschst du dein Konto,
löschen wir deine Meldungen, die Meldungen anderer über dich als Person und jeden
Block, den du gesetzt hast oder der dich betrifft. Rechtsgrundlage ist Art. 6 Abs. 1 lit. f DSGVO; unser berechtigtes
Interesse ist, dich und andere vor rechtswidrigen oder verletzenden Inhalten zu
schützen. [PRÜFEN: erst veröffentlichen, wenn Melden und Blockieren auf dem
Server live sind (D35)]

## 6. Eingereichte Geschichten

Wenn du eine Geschichte einreichst, speichern wir Titel, Text, Kategorie,
Quelle, Sprache, Stadt, den Ort, den du eingestellt hast (Abschnitt 4), den
Bearbeitungsstand und eine Notiz der Redaktion zur Entscheidung. Bevor du
einreichst, liegt dein Entwurf nur auf deinem Gerät.

Unsere Redaktion liest jede Geschichte, bevor sie erscheint. Bitte schreib keine
Angaben über andere Personen in deine Geschichte, die nicht ohnehin öffentlich
bekannt sind.

**Dein Name an der Geschichte.** Veröffentlicht wird eine Geschichte ohne deinen
Benutzernamen, außer du schaltest ihn vor dem Abschicken ein. Dann können ihn
alle lesen, die die Geschichte öffnen, auch ohne Konto. Der Schalter gilt für
jede Geschichte einzeln und hängt nicht davon ab, ob du in der Rangliste
erscheinst. Wir speichern deine Wahl mit der Einreichung und nach der
Veröffentlichung, seit wann der Name an der Geschichte steht. Schaltest du ihn
an einer erschienenen Geschichte ein oder aus, steht das auch in der Quittung zu
dieser Aktion (Abschnitt 3), beim Einschalten mit deinem Benutzernamen.

Solange die Redaktion prüft, ist weder die Geschichte noch dein Name öffentlich,
und die Wahl lässt sich in der App nicht ändern. Willst du sie vorher ändern,
schreib uns an support@fact-guide.com, dann geben wir dir die Geschichte zum
Überarbeiten zurück. Ist sie erschienen, geht es jederzeit in der App: Reisebuch,
„Meine Geschichten“, Geschichte öffnen, Schalter umlegen. Schaltest du den Namen
aus, liefert unser Server ihn nicht mehr aus. Auf Geräten, die die Geschichte
schon geladen haben, kann er bis zum nächsten Laden stehen bleiben.

Blockiert dich jemand an einer Geschichte, sieht diese Person keine deiner
Geschichten mehr, auch nicht die ohne Namen. Stand an der blockierten Geschichte
dein Name, kann sie daraus schließen, welche der anderen von dir sind.

Rechtsgrundlage ist Art. 6 Abs. 1 lit. b DSGVO, für deinen Namen an der
Geschichte deine Einwilligung nach Art. 6 Abs. 1 lit. a DSGVO. Du kannst sie mit
dem Schalter jederzeit für die Zukunft widerrufen. [PRÜFEN: Einwilligung oder
Vertrag als Grundlage; ob der Text am Schalter als Information genügt]

## 7. E-Mails

Wir schicken E-Mails nur, wenn du sie auslöst: zur Bestätigung deiner Adresse
und zum Zurücksetzen des Passworts. Newsletter oder Werbung schicken wir nicht.
Versendet werden die Mails über [MAILANBIETER] (Abschnitt 9.2).

Schreibst du uns an support@fact-guide.com, verarbeiten wir deine Nachricht und
deine Adresse, um dir zu antworten (Art. 6 Abs. 1 lit. b oder f DSGVO). Das
Postfach liegt bei Hostinger (Abschnitt 9.3).

## 8. Konto löschen

Du kannst dein Konto jederzeit in der App löschen, unter **Profil**, **Rechtliches &
Konto**, **Konto löschen**. Es ist dann sofort geschlossen, und alles Übrige löschen
wir in der Regel innerhalb einer Stunde, spätestens innerhalb eines Monats. Ohne die
App geht es per E-Mail an support@fact-guide.com. Dann fragen wir an der Adresse
deines Kontos nach und löschen es innerhalb eines Monats nach deiner Zustimmung. Was
gelöscht wird und was bleibt, steht unter [LINK KONTO-LÖSCHEN-SEITE].

## 9. Dienstleister und andere Empfänger

### 9.1 Supabase (Server und Datenbank)

Unser Server, die Datenbank und die Anmeldung laufen bei Supabase, Inc., USA.
[PRÜFEN: Vertragspartner und Anschrift laut Auftragsverarbeitungsvertrag]
Supabase verarbeitet die Daten in unserem Auftrag nach Art. 28 DSGVO. Die
Datenbank liegt in einem Rechenzentrum in der EU. [PRÜFEN: Region des Projekts
im Supabase-Dashboard, im Repository nicht belegt] Supabase protokolliert
Anfragen an den Server mit IP-Adresse. [PRÜFEN: Inhalt und Aufbewahrungsfrist
der Server-Protokolle im gebuchten Tarif]

### 9.2 Mailversand

[MAILANBIETER, Anschrift] verschickt Bestätigungs- und Passwort-Mails in unserem
Auftrag. Dabei erhält der Anbieter deine E-Mail-Adresse und den Inhalt der Mail.
[PRÜFEN: Anbieter ist noch nicht gewählt (J76, Empfehlung Brevo); Sitz,
Serverstandort und Auftragsverarbeitungsvertrag nachtragen]

### 9.3 Hostinger (E-Mail-Postfach und Website)

Das Postfach support@fact-guide.com und die Website www.fact-guide.com liegen
bei Hostinger. [PRÜFEN: Vertragspartner, Serverstandort, Auftragsverarbeitung;
ob die Website auf diesem Weg gehostet wird]

### 9.4 OpenFreeMap (Kartenkacheln)

Die Karte lädt Kartenkacheln, Schriften und Symbole von tiles.openfreemap.org.
Dabei erhält OpenFreeMap deine IP-Adresse und erkennt an den abgerufenen
Kacheln, welchen Kartenausschnitt du ansiehst. Das ist meist die Gegend, in der
du gerade bist. Personenbezogene Daten aus deinem Konto gehen nicht an
OpenFreeMap. Rechtsgrundlage ist Art. 6 Abs. 1 lit. f DSGVO; unser berechtigtes
Interesse ist eine Karte ohne eigenen Kachelserver. [PRÜFEN: Betreiber,
Serverstandort und Protokollierung bei OpenFreeMap]

Die Kartendaten stammen von OpenStreetMap (© OpenStreetMap-Mitwirkende).

### 9.5 Bilder der Stadt-Einführungen

Die Bilder in der Einführung einer Stadt sind Teil der App. Um sie anzuzeigen,
ruft die App nichts aus dem Netz ab. In den Bildnachweisen stehen Links zu
Wikimedia Commons, Flickr und Creative Commons. Erst wenn du einen davon
antippst, öffnet dein Browser die Seite, und der Anbieter erhält deine
IP-Adresse. Dafür gilt seine eigene Datenschutzerklärung.

### 9.6 Sentry (Absturzberichte)

[PRÜFEN: Abschnitt erst veröffentlichen, wenn die App mit einem
Sentry-Projekt gebaut wird; ohne sendet sie nichts.] Tritt in der App ein Fehler
auf, den sie nicht selbst behandelt, schickt sie einen Bericht an Sentry
(Functional Software, Inc., USA), gespeichert in der EU. Der Bericht enthält die
technische Fehlerstelle, den Zeitpunkt, App- und Betriebssystemversion und das
Gerätemodell. Konto, Benutzername und eine Kennung deines Geräts stehen nicht
darin. E-Mail-Adressen, Koordinaten und Zugangsschlüssel entfernt die App aus
der Fehlermeldung, bevor sie den Bericht abschickt.

Bei der Übertragung sieht Sentry technisch bedingt deine IP-Adresse; wir haben
eingestellt, dass sie nicht gespeichert wird. [PRÜFEN: Einstellung im
Sentry-Projekt durch Janek, siehe `docs/rebuild/p88-absturzberichte.md`] Berichte
werden nach [SENTRY-FRIST] gelöscht. [PRÜFEN: Frist im gebuchten Tarif]
Rechtsgrundlage ist Art. 6 Abs. 1 lit. f DSGVO; unser berechtigtes Interesse ist
eine App, die nicht abstürzt. [PRÜFEN: ob eine Einwilligung oder ein Schalter zum
Abwählen nötig ist (J87)]

### 9.7 App Store und Google Play

Du lädst FACT über den App Store von Apple oder über Google Play. Dabei
verarbeiten Apple und Google Daten in eigener Verantwortung, etwa für Download
und Updates. Darauf haben wir keinen Einfluss.

### 9.8 Photon (Adresssuche)

[PRÜFEN: Dieser Abschnitt beschreibt den Suchdienst der Testphase. Vor dem
öffentlichen Start wechselt der Anbieter, dann muss der Abschnitt neu geschrieben
werden (`docs/rebuild/p107-ort-suche.md`)] Suchst du beim Einreichen einer
Geschichte nach einer Adresse, fragt die App den Dienst Photon der komoot GmbH
(photon.komoot.io). Das passiert ab drei Zeichen und während du tippst. Tippst du
nichts ein, geht keine Anfrage hinaus.

Der Dienst erhält den getippten Text, die Sprache der App, deine IP-Adresse und
den Namen der App. Damit nahe Treffer zuerst kommen, schickt sie außerdem die
Mitte des Kartenausschnitts mit, den du gerade siehst, grob gerundet auf ungefähr
zehn Kilometer. Oft ist das die Gegend, in der du bist. Deinen genauen Standort
und Angaben zu deinem Konto erhält der Dienst nicht. Die Treffer merkt sich die
App nur, bis du sie schließt.

Rechtsgrundlage ist Art. 6 Abs. 1 lit. f DSGVO; unser berechtigtes Interesse ist,
dass du einen Ort über seine Adresse findest. [PRÜFEN: Anschrift, Serverstandort
und Protokollierung; komoot veröffentlicht dazu für diesen Dienst nichts, das wir
gefunden haben]

### 9.9 openrouteservice (Fußwege)

Den Fußweg zu einem Fakt und über einen Rundgang berechnet openrouteservice, ein Dienst der HeiGIT gGmbH in
Heidelberg. In den Fällen aus Abschnitt 4 fragt unser Server dort nach. Der Dienst
erhält deinen auf ungefähr zehn Meter gerundeten Standort und den Ort des Fakts, bei
einem Rundgang den ebenso gerundeten Startpunkt und die Orte der Stopps.
Deine IP-Adresse und Angaben zu deinem Konto erhält er nicht, denn die Anfrage kommt
von unserem Server.

Rechtsgrundlage ist Art. 6 Abs. 1 lit. b DSGVO: Ohne deinen Standort lässt sich der
Weg, den du haben möchtest, nicht berechnen. [PRÜFEN: Anschrift, Vertrag zur
Auftragsverarbeitung oder eigene Verantwortung, Protokollierung und Fristen bei
HeiGIT]

[PRÜFEN: Dieser und der nächste Absatz gelten erst, wenn die App mit
`PLACE_SEARCH=ors` gebaut wird. Dann entfällt Abschnitt 9.8] Suchst du beim Einreichen einer Geschichte nach einer
Adresse, geht auch diese Suche über unseren Server an openrouteservice. Das passiert
ab drei Zeichen und während du tippst. Der Dienst erhält den getippten Text, die
Sprache der App und die Mitte des Kartenausschnitts, grob gerundet auf ungefähr zehn
Kilometer. Deine IP-Adresse und Angaben zu deinem Konto erhält er nicht.

Unser Server behält den Text und die Treffer im Arbeitsspeicher und verwendet sie
zehn Minuten lang, damit gleiche Suchen nicht doppelt hinausgehen. Danach löscht er
sie bei der nächsten Suche, die er beantwortet, oder wenn das Programm endet. Er hält
nicht fest, wer gesucht hat. Die App merkt sich Treffer, bis du sie schließt.
Rechtsgrundlage ist Art. 6 Abs. 1 lit. f DSGVO; unser berechtigtes Interesse ist,
dass du einen Ort über seine Adresse findest.

Wege und Adressen: © openrouteservice by HeiGIT, Daten von OpenStreetMap.

## 10. Was auf deinem Gerät gespeichert wird

Die App speichert auf deinem Gerät, was sie für ihre Funktion braucht: deine
Sprache, Schriftgröße und Darstellung, Einstellungen der Sprachausgabe, ob du
Einführung und Hinweise schon gesehen hast, als Gast deine Sammlung, Merkliste
und Antworten, eine angefangene Schnitzeljagd und den Entwurf einer
Geschichte. Mit Konto hält sie Sammlung und Merkliste für dein Konto getrennt
vor, damit ein zweites Konto auf demselben Gerät sie nicht sieht. Die Sitzung
deiner Anmeldung legt sie ebenfalls ab. Werbe- oder Analyse-Kennungen setzt
FACT nicht.

Dieser Speicher ist für den Dienst, den du nutzt, unbedingt erforderlich
(§ 25 Abs. 2 Nr. 2 TDDDG). Wenn du die App deinstallierst, ist er weg.

Für Absturzberichte (Abschnitt 9.6) legt das Programm von Sentry einen noch nicht
gesendeten Bericht und eine zufällige Kennung der Installation auf deinem Gerät
ab. Die Kennung schickt die App nicht mit. [PRÜFEN: ob auch das nach § 25 Abs. 2
Nr. 2 TDDDG ohne Einwilligung zulässig ist (J87)]

## 11. Sprachausgabe, Kompass und Teilen

**Sprachausgabe.** Lässt du dir einen Fakt vorlesen, nutzt die App die
Sprachausgabe deines Betriebssystems. Der Text wird auf dem Gerät gesprochen,
wir schicken ihn nirgendwohin. [PRÜFEN: ob die Sprachausgabe unter Android je
nach Stimme Text an Google sendet]

**Kompass.** Die Ausrichtung der Karte kommt aus den Sensoren deines Geräts und
bleibt dort.

**Teilen.** Teilst du einen Fakt oder die Geschichte des Tages, öffnet die App
das Teilen-Menü deines Betriebssystems mit einem kurzen Text und einem Link auf
www.fact-guide.com. Der Link enthält nur, was geteilt wird, nie, wer teilt.
Wohin der Text geht, entscheidest du; für diese App gelten deren Regeln.

## 12. Wie lange wir speichern

- **Kontodaten** speichern wir, bis du dein Konto löschst. Wie gelöscht wird
  und was dann bleibt, steht auf der Seite zum Löschen.
- **Veröffentlichte Geschichten** entfernen wir mit deinem Konto, wenn du das beim
  Löschen auswählst. Sonst bleiben sie in FACT ohne deinen Namen. In der Datenbank
  steht daran dann noch eine zufällige Nummer, die zu keinem Namen und keiner
  Adresse mehr führt.
- **Den Vermerk über das Löschen**, also diese Nummer mit den Zeitpunkten, behalten
  wir, damit ein gelöschtes Konto auch nach dem Einspielen einer Sicherungskopie
  gelöscht bleibt. [PRÜFEN: Frist, mindestens so lange wie [BACKUP-FRIST]]
- **Sicherungskopien** der Datenbank enthalten dein Konto, bis sie nach
  [BACKUP-FRIST] überschrieben werden. [PRÜFEN: J73 sieht einen nächtlichen
  verschlüsselten Dump an einem privaten Ort vor; Ort und Frist festlegen]
- **Server- und Anmeldeprotokolle** löscht der Anbieter nach [PROTOKOLL-FRIST].
  [PRÜFEN: Frist im gebuchten Supabase-Tarif]
- **Support-Mails** löschen wir, wenn die Anfrage erledigt ist und keine
  Aufbewahrungspflicht entgegensteht. [PRÜFEN: konkrete Frist]

## 13. Mindestalter

FACT richtet sich an Personen ab 16 Jahren. Ein Konto darf nur anlegen, wer
mindestens 16 ist. Erfahren wir, dass ein Konto einer jüngeren Person gehört,
löschen wir es.

## 14. Übermittlung in Länder außerhalb der EU

Supabase, Inc. und Sentry sitzen in den USA. Soweit
dabei Daten in die USA gelangen, stützen wir uns auf den
Angemessenheitsbeschluss der EU-Kommission für das EU-U.S. Data Privacy
Framework, soweit der Anbieter zertifiziert ist, und sonst auf
Standardvertragsklauseln der EU-Kommission. [PRÜFEN: Zertifizierung je
Anbieter und Grundlage im jeweiligen Vertrag]

## 15. Deine Rechte

Du hast das Recht auf Auskunft (Art. 15 DSGVO), Berichtigung (Art. 16),
Löschung (Art. 17), Einschränkung der Verarbeitung (Art. 18) und
Datenübertragbarkeit (Art. 20). Soweit wir uns auf berechtigte Interessen
stützen, kannst du der Verarbeitung aus Gründen widersprechen, die sich aus
deiner besonderen Situation ergeben (Art. 21). Schreib dafür an
support@fact-guide.com, am besten von der Adresse deines Kontos.

Du kannst dich außerdem bei einer Datenschutz-Aufsichtsbehörde beschweren, etwa
bei der für unseren Sitz zuständigen: [AUFSICHTSBEHÖRDE]. [PRÜFEN: richtet sich
nach Janeks Wohnsitz; in Bayern das Bayerische Landesamt für
Datenschutzaufsicht]

Eine automatisierte Entscheidung im Sinne von Art. 22 DSGVO findet nicht statt.

## 16. Änderungen

Ändert sich die App so, dass andere Daten verarbeitet werden, passen wir diese
Erklärung an. Die aktuelle Fassung steht immer unter [LINK DATENSCHUTZ].
