# Go-live in Google Play und App Store

Stand 21.12.2026. Grundlage sind zwei Prüfungen der aktuellen Store-Regeln
(Google Play Console Help, Android Developers, App Store Review Guidelines,
App Store Connect Help, jeweils am 21.12.2026 gelesen) gegen den Stand dieses
Repositorys. Was dort nicht nachprüfbar war, ist mit **[ungeprüft]** markiert.
Rechtliche Punkte (Impressum, DSGVO, OpenStreetMap-Lizenz) sind Einschätzungen,
keine Rechtsberatung.

Anbieter in den Stores soll **Renova Studio** sein (Janek, 21.12.2026).
Renova Studio ist ein **Kleingewerbe**, also ein Einzelunternehmen (Janek,
21.12.2026). Entschieden (J70): Die App läuft unter Janeks Namen, Google über
sein bestehendes Privatkonto, Apple als Person. Website: `www.fact-guide.com`. Damit gilt in Abschnitt 2 jeweils der Fall „Einzelunternehmen“:
bei Apple Anmeldung als Person, bei Google Privatkonto oder, falls D&B eine
Nummer vergibt, Organisationskonto.

## 1. Was Kalenderzeit kostet, egal wie weit der Code ist

Diese Punkte laufen nebenher und müssen **jetzt** starten. Jeder davon kann
später Wochen kosten, wenn er erst nach „Backend fertig“ beginnt.

| Punkt | Vorlauf | Wer |
|---|---|---|
| D-U-N-S-Nummer für Renova Studio (nur bei Firmenkonto) | bis 30 Tage, oft 5 Werktage | Janek |
| Apple Developer Program (99 USD im Jahr), danach Prüfung der Anmeldung | Tage, als Firma zusätzlich D-U-N-S | Janek |
| Google-Play-Entwicklerkonto (25 USD einmalig), Identitätsprüfung | Tage; als Firma Bankprüfung bis 5 Tage | Janek |
| Händlerangaben nach dem EU-Gesetz über digitale Dienste (DSA), in beiden Stores | Minuten bis Tage; Daten werden öffentlich | Janek |
| Geschlossener Test bei Google: 12 Tester, 14 Tage ohne Unterbrechung (nur Privatkonten) | 14 Tage plus Prüfung des Produktionsantrags | Janek, Dairen |
| Website mit Datenschutzerklärung, Impressum, AGB, Support, Löschseite | 1 bis 3 Wochen mit rechtlicher Prüfung | Janek, Texte von Claude |
| Zugang zu macOS für iOS-Builds (Mac oder Cloud-Build) und erster iOS-Build | 1 bis 5 Tage, beim ersten Build fast sicher Nacharbeit | Dairen |
| Backend live: Migrationen eingespielt, Sicherung, Mailversand, Redaktionsrolle und erste Münchner Fakten | hängt an Dairen | Dairen, Claude, Janek |

## 2. Die Kontoart

| | Firmenkonto (GmbH oder UG) | Einzelunternehmen oder Person |
|---|---|---|
| Apple | als Organisation; im Store steht „Renova Studio“. Braucht D-U-N-S, eigene Website, E-Mail unter eigener Domain, zeichnungsberechtigte Person | nur als Person; im Store steht der Name der Person |
| Google | als Organisation mit D-U-N-S; **kein Pflichttest mit 12 Testern** | Privatkonto mit Pflichttest 12 Tester, 14 Tage |
| Öffentliche Kontaktdaten (DSA) | Firmenadresse aus dem D-U-N-S-Eintrag | Adresse und Telefon der Person; Postfach geht mit Nachweis. Google zeigt sie ab 01.03.2027 |

Was die Rechtsform konkret ändert:

- **Apple** nimmt ein Einzelunternehmen nur als Person auf, auch mit
  Gewerbeanmeldung. Als Verkäufer steht dann der bürgerliche Name; Handelsnamen
  wie „Renova Studio“ akzeptiert Apple ausdrücklich nicht. Als Organisation
  steht der genaue Name der Rechtsperson im Store, etwa „Renova Studio UG
  (haftungsbeschränkt)“. Dafür verlangt Apple eine öffentliche Website unter
  eigener Domain mit echtem Inhalt und eine E-Mail-Adresse unter dieser Domain.
- **Google** zeigt einen frei wählbaren Entwicklernamen, „Renova Studio“ geht
  also immer. Das Zahlungsprofil muss aber **genau** dem D&B-Eintrag
  entsprechen, und Geschäftsadresse und Entwickler-Telefon werden öffentlich.
  Ob Google ein Einzelunternehmen als Organisation annimmt, steht auf keiner
  offiziellen Seite **[ungeprüft]**.
- **Die Testpflicht mit 12 Testern** gilt laut Google für Privatkonten, die nach
  dem 13.11.2023 angelegt wurden. Eine ausdrückliche Ausnahme für
  Organisationen nennt Google nicht, aus dem Wortlaut folgt sie
  **[ungeprüft]**. Ein kurzer eigener Test von etwa einer Woche ist trotzdem
  sinnvoll.
- **Mit Firmenkonto ist die D-U-N-S-Nummer der kritische Pfad**, nicht mehr der
  14-Tage-Test. Zuerst auf dnb.com/de-de/duns-request nachsehen, ob Renova
  Studio schon eine hat. Kostenlos beantragen, keine Vermittlungsdienste.
- **Eine Gründung (UG oder GmbH)** dauert selbst mehrere Wochen und läge dann auf
  dem kritischen Pfad.

Empfehlung:

1. Ist Renova Studio eine GmbH oder UG: beide Konten als Organisation, heute die
   D-U-N-S-Nummer prüfen oder beantragen.
2. Ist es ein Einzelunternehmen: bei Apple jetzt als Person anmelden, mit
   Geschäftsadresse oder Postfach für die DSA-Angaben. Bei Google mit
   D-U-N-S-Nummer ein Organisationskonto versuchen, sonst Privatkonto und
   sofort Tester sammeln. Wird später eine UG gegründet, lässt sich die App
   übertragen; Bewertungen und Kennung bleiben dabei erhalten.

Vorher klären: Wem gehört FACT? Wenn FACT ein gemeinsames Projekt ist, gehört
die Frage vor die Kontoanlage.

## 3. Anforderungen und Stand im Repo

| Anforderung | Store | Stand im Repo | Was fehlt | Paket |
|---|---|---|---|---|
| App-Kennung endgültig (nach dem ersten Upload nicht mehr änderbar) | beide | `com.factguide.app` für Android und iOS (J71), seit P81 am 22.12.2026 überall im Code, auch als Schema des Passwort-Rücksprungs; Debug-APK geprüft | erledigt; in Play Console und App Store Connect genau so anlegen | P81 |
| Release-Signatur, AAB, Play App Signing | Google | seit P82 aus `key.properties`, AAB ohne Datei gesperrt (`release-builds.md`) | Upload-Schlüssel anlegen, CI-Secrets | P82, Dairen |
| Target API 36 | Google | erfüllt (Flutter 3.44.1) | nichts | |
| 16-KB-Speicherseiten (Updates ohne ab 01.02.2027 gesperrt) | Google | alle 64-Bit-Bibliotheken bestehen, auch MapLibre (E-253) | `libapp.so` und ZIP-Ausrichtung am fertigen AAB | P82 |
| Erklärung zum genauen Standort (Pflicht ab 27.01.2027, um 60 Tage verlängerbar) | Google | Text liegt bereit in [eintrag-google-play.md](eintrag-google-play.md), Abschnitt 5 | in der Play Console eintragen, am besten mit dem ersten hochgeladenen Stand | P86, Janek |
| Grenzen für Arbeitsspeicher ab 15.02.2027 (Handy mit 4 GB: höchstens 2 GB sichtbar, 1 GB im Hintergrund, Bilder höchstens 200 MB, solange die App unsichtbar ist) | Google | vorab am 31.12.2026 am Emulator mit 4 GB: höchstens 668 MB sichtbar, 591 MB im Hintergrund (Zahlen bei P148 in `queue.md`). Grafikspeicher und Bilder zeigt der Emulator nicht | einmal auf einem Handy mit 4 GB messen, Karte und 3D-Figur an und in der Tasche | P148 |
| Java- und Kotlin-Code über 10 MB muss ab 15.02.2027 verkleinert sein; Dart-Code zählt nicht | Google | die Verkleinerung (R8) steht fest in `build.gradle.kts`, mit Test; am Release-Bau vom 31.12.2026 gepackt rund 1 MB (`classes.dex`) | beim ersten Hochladen im App-Bundle-Explorer nachsehen | P148 |
| Nach dem Wechsel auf ein neues Android-Gerät angemeldet bleiben (ab April 2027) | Google | nicht erfüllt | klären, ob Supabase die Schlüssel von „Restore Credentials“ annimmt; erstes größeres Update nach dem Start | nach dem Start, Dairen |
| Xcode 26, iOS-26-SDK, Mindest-iOS 13 | Apple | Deployment-Target 15.0 seit P88 (E-263); baut seit 25.12.2026 auf GitHub mit Xcode 26.6 und startet am Simulator, ohne Signatur | Apple-Konto, signierter Build, echtes iPhone | P82, Dairen |
| Datenschutz-Manifest `PrivacyInfo.xcprivacy` | Apple | seit P82 angelegt, Plugins geprüft (E-254) | Privacy Report beim ersten Archiv-Build | P82 |
| Verschlüsselungsangabe `ITSAppUsesNonExemptEncryption` | Apple | seit P82 `false` | nichts | P82 |
| Standort-Text Deutsch und Englisch | Apple | seit P82 über `InfoPlist.strings`, wortgleich mit dem kurzen Satz auf der Erklärkarte der App (J173), `knownRegions` mit `de` | nichts | P82 |
| Nur iPhone oder auch iPad | Apple | seit P82 nur iPhone (`TARGETED_DEVICE_FAMILY = 1`) | nichts | P82 |
| Melden von Inhalten **und** Nutzern, Blockieren, Namensfilter | beide (Google UGC, Apple 1.2) | Moderation vor Veröffentlichung, Melden nur bei Touren | Melden an Geschichte und Spielerkarte, Blockieren, Filter für Benutzernamen, Serverteil | P84, Dairen |
| Konto löschen in der App und als Webseite | beide | App und Server live seit 25.12.2026; Seitentext mit Platzhaltern | echtes Testkonto löschen, Seite online | P79, P14b |
| Datenschutzerklärung als öffentliche URL, Link in der App | beide | Link offen | Text, Hosting, Link | P72, P89 |
| Impressum, Support-Kontakt, Lizenzen, Kartennachweis OpenStreetMap | Recht, Apple 1.2 | Impressum ausgeblendet; Kartennachweis [ungeprüft] | einblenden, Support-Adresse, Lizenzseite | P83 |
| Formulare Datensicherheit (Google) und App Privacy (Apple) | beide | nichts | Antworten aus dem Code ableiten | P86 |
| Zielgruppe und Altersfreigabe | beide | Zielgruppe ab 16 (J69); die Registrierung lässt sich das bestätigen (P90) | Fragebogen zur Altersfreigabe, Zielgruppe „16 und älter“ angeben | P86, Janek |
| Zugang für die Prüfer | beide | nichts | Prüferkonto mit Inhalt, Prüfnotizen, Video vom Sammeln in München | P85 |
| Store-Texte, Icon, Grafiken, Screenshots Deutsch und Englisch | beide | Icon 1024 vorhanden; Texte als Entwurf; Screenshots und Feature-Grafik 1024×500 vorläufig, mit Beispielgeschichten | Freigabe der Texte (J85), Bilder nach T0 neu aufnehmen, die für Apple im iOS-Simulator | P86, P87 |

## 4. Was für FACT besonders riskant ist

**Die Prüfer sitzen nicht in München.** Sammeln geht nur vor Ort. Kann der
Prüfer nichts tun, droht eine Ablehnung wegen eingeschränkter Funktion. Apple
verlangt bei schwer nachstellbaren Bedingungen ausdrücklich ein Video, Google
empfiehlt für standortgebundene Apps einen Prüferzugang. Empfehlung: ein
Prüferkonto, in dem schon Fakten gesammelt, Coins verdient, im Kiosk gekauft
und eine Geschichte eingereicht sind, dazu ein kurzes Video vom Sammeln in der
Stadt und klare Prüfnotizen. Ein Konto, das aus der Ferne sammeln darf, wäre
eine Lücke in der Serverprüfung und braucht Dairens Entscheidung.

**Nutzerinhalte.** Geschichten aus dem Creator und Benutzernamen in der
Rangliste, seit P111 auf Wunsch auch an der Geschichte, zählen als nutzererstellte Inhalte. Die Moderation vor der
Veröffentlichung reicht beiden Stores nicht. Ohne Melden und Blockieren ist
eine Ablehnung wahrscheinlich.

**Kinder.** Ein Stadtspiel mit Figur und Coins kann für Google kindlich
wirken. Bei einer Zielgruppe unter 13 gilt die Families-Richtlinie. In
Deutschland braucht die Einwilligung unter 16 die Eltern (DSGVO Art. 8).
Empfehlung: Zielgruppe ab 16.

**iOS auf echten Geräten.** Bauen und Starten am Simulator gehen (`ios.yml`).
Signatur und ein echtes iPhone sind noch nie probiert. Beides braucht das
Apple-Konto, deshalb früh, nicht am Ende.

**Konto löschen.** Beide Stores prüfen den Ablauf. Er muss am Prüftag gegen den
Server vollständig funktionieren, eingereichte Geschichten eingeschlossen.

**Upload-Schlüssel.** Sicher ablegen, nie im Repository. Den Upload-Schlüssel
kann Google zurücksetzen, einen selbst verwalteten App-Signaturschlüssel nicht.
Deshalb Play App Signing nutzen.

## 5. Zeitplan

T0 ist der Tag, an dem das Backend live ist und Inhalte hat: Migrationen
eingespielt (P91), Sicherung (J73), Mailversand (J76), Redaktionsrolle für
Janek und erste Münchner Fakten. Er hängt vor allem an Dairen. Der neue
Löschweg gehört nicht zu T0, sondern muss vor dem Einreichen stehen.

Voraussetzung für die Zahlen: Konten, DSA-Angaben, Website und erster
iOS-Build sind **vor T0** erledigt. Sonst verschiebt sich alles um diesen
Vorlauf.

| Schritt | Google, Firmenkonto | Google, Privatkonto | Apple |
|---|---|---|---|
| Interner Test, Feldtest in München | T0 bis T0+7 | geschlossener Test läuft schon vor T0 mit Vorab-Build | TestFlight intern, Woche 1 |
| Externer Test | nach Bedarf | 14 Tage müssen voll sein | TestFlight extern, Beta-Prüfung ca. 1–2 Tage [ungeprüft], Woche 2 |
| Prüfung | bis 7 Tage oder länger | Produktionsantrag [ungeprüft, oft ~1 Woche], danach bis 7 Tage | meist unter 48 Stunden; eine Ablehnungsrunde einplanen |
| **Öffentlich** | **etwa 2–3 Wochen nach T0** | **etwa 4–5 Wochen nach T0** | **etwa 3–4 Wochen nach T0** |

Google Play läuft über Janeks Privatkonto (J70), also gilt die rechte
Google-Spalte. Der Pflichttest kann erst sinnvoll starten, wenn die Testversion
gegen das Live-Backend funktioniert: Die heutige App ruft Funktionen auf (Kiosk,
Level-Coins, Rätsel-Coins, Tageskarte, Ranglisten), die es live noch nicht
gibt. Ein früherer Test wäre nur möglich, wenn Dairen die Migrationen früher
einspielt. T0 ist damit der wichtigste Termin für Google.

Rechnung mit heutigem Stand: Gibt Dairen das Backend Mitte Januar 2027 frei
und sind die Konten bis dahin fertig, sind beide Stores Mitte Februar 2027
erreichbar. Jede Woche, die die Konten oder die Website später starten,
schiebt das Datum um eine Woche.

## 6. Pakete in diesem Repository

Alles, was ohne Konten und ohne Live-Datenbank geht, liegt als Paket in
`docs/rebuild/queue.md`:

- **P81** App-Kennung `com.factguide.app` (erledigt 22.12.2026, mit P74)
- **P82** Release-Builds vorbereiten: Android-Signatur über nicht eingecheckte
  Datei, AAB, 16-KB-Prüfung; iOS-Manifest, Verschlüsselungsangabe,
  Standort-Text Deutsch und Englisch, iPhone oder iPad
- **P83** Pflichtangaben in der App: Impressum, Support, Lizenzen,
  Kartennachweis
- **P84** Melden und Blockieren, Namensfilter (App-Teil; Serverteil als
  Migration zur Prüfung durch Dairen)
- **P85** Prüferkonto und Prüfnotizen, Checkliste für Tester
- **P86** Store-Texte Deutsch und Englisch, Antworten für Datensicherheit,
  App Privacy und Altersfreigabe
- **P87** Screenshots: gebaut am 22.12.2026, ein Befehl für beide Stores
  (`docs/rebuild/p87-screenshots.md`). Offen: nach T0 neu aufnehmen, Satz für
  Apple am Mac, J91
- **P88** Absturzberichte: gebaut am 22.12.2026, ohne DSN aus. Offen: Projekt bei
  Sentry anlegen und dort die IP-Speicherung abschalten
  (`docs/rebuild/p88-absturzberichte.md`), J87
- **P89** Entwürfe für Datenschutzerklärung, AGB und Support-Seite aus dem
  tatsächlichen Datenfluss der App (rechtliche Prüfung durch Janek)

## 7. Quellen

Google: support.google.com/googleplay/android-developer, Artikel 6112435
(Konto), 13628312 (Organisation), 17594752 (DSA), 14151465 (Testpflicht),
11926878 (Target API), 9842756 (App Signing), 10787469 (Datensicherheit),
13327111 (Konto löschen), 9876937 (UGC), 9867159 (Zielgruppe), 15748846
(Prüferzugang), 9799150 (Standort), 9859751 (Prüfzeit),
17033915 (genauer Standort), 18852573 und 18948494 (Speicher und Code),
17492799 (Anmeldung auf neuem Gerät), alle vier gelesen am 25.12.2026;
developer.android.com/guide/practices/page-sizes.

Apple: developer.apple.com/programs/enroll; developer.apple.com/help/account
(D-U-N-S); App Store Connect Help zu DSA-Händlerangaben, Export Compliance,
App Privacy, TestFlight und Screenshot-Maßen;
developer.apple.com/news/upcoming-requirements;
developer.apple.com/support/third-party-SDK-requirements;
developer.apple.com/support/offering-account-deletion-in-your-app;
developer.apple.com/app-store/review/guidelines; developer.apple.com/distribute/app-review.
