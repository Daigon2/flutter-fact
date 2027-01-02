# Arbeitswarteschlange

Stand 15.12.2026. Diese Datei steuert den Dauerlauf (`/loop`). Jede Sitzung
nimmt das **oberste offene** Paket, arbeitet es vollständig ab und hakt es hier
ab, im selben Commit.

## Regeln für jedes Paket

1. Vorher `git status` sauber, Zweig `claude/<paket-kurzname>` von `main`.
2. Testgetrieben: erst ein roter Test, dann der Code. Mutationsprobe bei
   Domain, Sync, Belohnung und Mapper.
3. Gates aus `docs/engineering/quality-gates.md`, mit echten Exit-Codes.
   Datenbankpakete zusätzlich: `supabase db reset` und `supabase test db` lokal.
4. Datenbank nur als Migration in `supabase/migrations/`. Dairens Schema
   (`app`, `private`, `fact_runtime`, `public` als Vertrag) ist der Rahmen.
   Nie direkt in die Live-Datenbank schreiben. Supabase-MCP nur lesend.
5. Ende: Pull Request nach `main`, CI grün abwarten, jedes Ergebnis ansehen
   (auch übersprungene oder abgebrochene Jobs). Dann merged Claude selbst
   (Janek, 15.12.2026 abends). Nie mit rotem oder ungelesenem Check.
6. Taucht eine Entscheidung auf, die Janek oder Dairen gehört: in
   `docs/rebuild/fragen.md` eintragen (mit Lage, Optionen, Empfehlung) und mit
   der Empfehlung als Annahme weiterarbeiten, wenn sie rückholbar ist. Sonst
   das Paket als `[?]` markieren und das nächste nehmen.
7. Nie committen: `env.json`, Backups, `.deck/`, PDFs, Daten aus dem
   Altbackup jenseits des kleinen Seeds.
8. Nutzungsgrenze (Janek, 18.12.2026): bei jedem Schleifendurchlauf die
   Wochennutzung prüfen (`get_usage`, „Weekly · all models“). Ab 95 % (Janek, 22.12.2026, vorher 90 %)
   das laufende Paket committen und pushen, die Schleife anhalten und
   Janek Bescheid geben.
9. Besser als die Quelle (Janek, 18.12.2026): Fehler, Bugs und Logikfehler der
   PWA werden nie nachgebaut, sondern richtig gebaut und als Fund notiert.
   Fällt beim Bauen etwas auf, das klar falsch ist oder klar fehlt, wird es
   gleich mitgebaut oder als eigenes Paket hier aufgenommen und gebaut. Auch
   eine neue Funktion darf entstehen, wenn sie logisch ist; sie bekommt ein
   eigenes Paket und eine Zeile in `fragen.md`, damit Janek sie sieht. Die
   Eskalationsregeln aus `CLAUDE.md` gelten weiter (neue Pakete, Kosten,
   Sicherheit, Belohnungen).

Legende: `[ ]` offen, `[~]` in Arbeit, `[x]` fertig (PR offen oder gemergt),
`[?]` wartet auf Entscheidung.

## Entscheidungen vom 15.12.2026 (Janek)

- E1 Server zuerst: vorhandene Funktionen an Dairens RPCs anschließen, bevor
  neue Bildschirme entstehen.
- E2 Nähe: 150 m bleibt Hinweis „in der Nähe", gesammelt wird ab 50 m und bei
  GPS-Genauigkeit ≤ 30 m, wie der Server prüft. Die App zeigt die Restdistanz.
- E3 Version 1 ohne Gruppen-Jagd, Teams, Touren, KI-Guide, Kommentare,
  Bewertungen, Rallye. Bleiben im Plan, nach v1. **Geändert am 23.12.2026:**
  Janek will alles jetzt gebaut haben (P124 bis P131). Ob ein Teil schon in den
  ersten Store-Stand kommt, entscheidet er am Ende.
- E4 **Geändert am 16.12.2026:** Testdaten dürfen in die Produktion, als
  löschbare Teststadt (P45). Kein eigenes Testprojekt.
- E5 Docker Desktop auf Janeks Rechner, Migrationen werden lokal getestet.
- E6 Janek merged alle PRs selbst, Dairen schaut bei Bedarf. **Geändert am
  15.12.2026 abends:** Claude merged selbst, nachdem die CI grün ist und die
  Ergebnisse geprüft sind.
- E7 Doku-Neuaufbau: HANDOFF kurz, Plan als Tabelle, Geschichte ins Archiv.
- E8 Deutsch und Englisch sind beide Grundsprachen jedes Fakts.
- E9 (Janek, 15.12.2026 spätabends): **Die aktuelle PWA (Stand 25.10.2026)
  ist der Zielstand.** Alle A-Punkte aus `docs/rebuild/pwa-delta-2026-10.md`
  werden an den gebauten Schritten nachgezogen. Was in v1 kommt und
  Datenbank braucht, baue ich als Migration auf Dairens Schema. B- und
  D-Punkte nach Empfehlung, Wortlaut in `fragen.md`.
  **Abgelöst am 23.12.2026 durch E10.** Was bis dahin nachgezogen wurde, bleibt.
- E10 (Janek, 23.12.2026): **Diese App ist der Zielstand, nicht mehr die PWA.**
  Neues entsteht direkt hier. Die PWA bleibt Nachschlagewerk, eine Abweichung von ihr
  ist kein Fehler und wird nicht zurückgebaut.
  - Kleinigkeit: direkt bauen, Bilder vorher und nachher zeigen.
  - Neuer Ablauf oder neues Aussehen: erst eine klickbare Skizze mit zwei bis drei
    Varianten, dann Janeks Freigabe, dann `refine-feature`, dann bauen.
  - Grundsatzfrage: erst eine Fragerunde mit Janek.
- E11 (Janek, 23.12.2026): **Alles, was man einrichtet, fragt eine Sache nach der
  anderen:** Rundgang, Schnitzeljagd, Rallye. Karte, Profil und Reisebuch bleiben, wie
  sie sind. Ein Bildschirm mit nur einer Frage darf nicht leer wirken. Keine Emojis als
  Symbole.
- E12 (Janek, 23.12.2026): **Die Geschichte des Tages hat einen festen Platz auf der
  Karte,** als kleiner goldener Kreis, der dauerhaft antippbar ist. Dass der Ballon mal da
  ist und mal nicht, hat die ersten Tester irritiert.
- E13 (Janek, 24.12.2026): **Keine festen Stückzahlen für Inhalte.** Wer „fünf je Stadt“ verlangt,
  bekommt fünf, auch wenn es nur drei gibt, und in Paris fehlen welche. Es zählt, ob etwas
  gut genug ist. Grenzen aus der Bedienung (ein Rundgang braucht drei Stopps) bleiben.
- E14 (Janek, 24.12.2026), eine Richtung, kein Auftrag: **Geschichten, die Nutzer einreichen, prüft
  später voraussichtlich ein Agent**, samt Quellen und Formulierung. Die Seite für die Redaktion
  (P141) wird deshalb gepflegt, aber nicht ausgebaut. Ein Agent bekommt ein eigenes Konto mit der
  Rolle `editor` und nutzt dieselben Serverbefehle. Vorher nötig: Janeks Ja zu den Kosten und neue
  Sätze im Datenschutz (Abschnitt 15) und in den Nutzungsbedingungen (8.1, 8.3), denn dort liest heute
  „unsere Redaktion“ jede Geschichte.
- E15 (Janek, 25.12.2026): **FACT meldet sich beim Vorbeilaufen, und zwar schon zum Start** (P147).
  Der Start wartet darauf, bis es getestet und geprüft ist. Auf dem Sperrbildschirm stehen Ort und ein
  neugierig machender Satz, nicht die Auflösung. Wer wirklich dort war, darf die Geschichte bis
  Mitternacht lesen **und** mit Coins einsammeln (Server, Abnahme Dairen). iPhone: Handy gesperrt.
  Android darf vorerst anders sein (App offen, Bildschirm schwarz), dazu eine Anfrage an Google, die
  Janek abschickt. Großzügig melden: „Nervig ist es eher, wenn er sich fast gar nicht meldet.“
  Hebt J138 („in der Hosentasche springt nichts auf“) für den Spaziergang auf.
- E16 (Janek, 26.12.2026): **„Spielen“ kommt erst in Version 2.** Reiter, Schnitzeljagd, Rätsel und Rallye
  bleiben im Code und liegen hinter dem Schalter `play` (P157). Coins, Level, Medaillen und Kiosk bleiben.
  Dazu am selben Tag: Der Einstieg wird die Seite „Entdecken“ mit Touren und Audio-Guides (Skizze, noch kein
  Bau). Kleine Orte aus Wikipedia kommen zum Start, ein kleines Modell wählt aus, ein besseres schreibt.
  Ernste Orte werden nüchtern gezeigt. Coins gibt es überall gleich. Nach München kommt Weimar.
- E17 (Janek, 26.12.2026): **Kleine Orte.** Neben den Geschichten zeigt die Karte „kleine Orte“: funktionale
  Einträge mit zwei Sätzen und Link zu Wikipedia, eigener Pin, kein Sammeln, keine Coins. Ausgewählt wird ohne
  Vorfilter per Skript. Ein kleines Modell liest jeden ganzen Wikipedia-Artikel im Stadtgebiet zweimal
  unabhängig, ein besseres entscheidet die strittigen und schreibt jeden gezeigten Text neu, ein Gegenleser
  hält jeden Text Satz für Satz gegen den Artikel. Ernste Orte werden nüchtern gezeigt, Opfer mit Namen nur,
  wenn die Quelle sie nennt und sie vor 1950 starben. Die Quelle steht unter CC BY-SA 4.0 und wird je Ort
  verlinkt. Das Verfahren ist stadtunabhängig, nach München kommt Weimar.
  **Ergebnis München** (gemessen am 26.12.2026, außerhalb des Repos erzeugt, nichts in App oder Datenbank):
  2.849 Artikel gelesen. 996 Orte gezeigt (122 bekannte Sehenswürdigkeiten, 874 kleine Orte). 1.630 in beiden
  Durchgängen nicht gezeigt, 223 danach gestrichen. 394 waren zwischen den Durchgängen strittig (14 %), davon
  zeigt das bessere Modell 189. 207 ernste Orte, 52 davon als Täterort markiert (bewusst weit gefasst, zum
  Durchsehen). 215 mit einem Hinweis zum Nachsehen. Das war der Stand vor der englischen Fassung (P159) und dem
  Abschlussdurchgang (P163).
- E18 (Janek, 26.12.2026): **Zwei Arten von Audio, und nie Spoiler.** „Audio-Guide“: allgemein zu einem Thema
  oder Viertel, rund 20 Minuten, ohne Weg, für unterwegs und zu Hause (Empfehlung, von Janek noch nicht
  ausdrücklich bestätigt, J386). „Hör-Tour“: an eine Tour gebunden, ein Kapitel je Halt, vor Ort Halt für Halt,
  zu Hause am Stück. Fest entschieden:
  - Wo man etwas hören kann, steht es vorher nicht zum Lesen.
  - Am Halt einer Hör-Tour kommt erst der Abspielknopf, nach dem Hören „Eingesammelt“ und der Text. „Lieber
    lesen“ geht immer.
  - Auf der Themenseite stehen neben dem Audio-Guide nur Geschichten, die er nicht erzählt.
  - Zwischen den Halten sagen die Sprecher einen Satz, dann ist Stille, am Ort kommt die Meldung.
  - Jedes Kapitel braucht außer der Geschichte ein Ortsblatt (was das hier ist, seit wann, wer, wie genutzt),
    sonst fehlt am Halt der Zusammenhang.
  - Das Wort „Podcast“ kommt in der App nicht vor.

  Alles ist Skizze, nichts davon ist gebaut.
- E19 (Janek, 26.12.2026): **Kleine Orte für ganz Deutschland statt Stadt für Stadt,** später weltweit. Die
  Artikel kommen aus einem lokalen Abzug der deutschen Wikipedia, den Download hat Janek freigegeben. Länge und
  Feinheiten der Regel hat er Claude überlassen, festgelegt ist:
  - Bekanntheit geht vor Art: Ein bekannter Ort fällt nicht heraus, weil er ein Geschäft oder eine Sporthalle ist.
  - Leere Artikel werden gemeldet und nicht stillschweigend aussortiert.
  - Zwei Sätze sind der Standard. Ein dritter nur, wenn er sagt, was heute dort ist, warum etwas so ist oder wer
    die Person war, und dann höchstens 50 Wörter.
- E20 (Janek, 27.12.2026 abends; der Aufbau ist seit E22 überholt): **Zwei Reiter.** „Entdecken“ ist ein eigener Reiter links, die Karte steht
  daneben. „Karte zuerst“ hat er durchgeklickt und verworfen: Blatt und Karte stritten um denselben Platz (kein
  klarer Weg zurück, das Blatt sprang), und die App wirkte wie „Google Maps für Sehenswürdigkeiten“. Der Weg
  dorthin bleibt offen, die Seiten dahinter sind dieselben. Dazu festgelegt:
  - **Entdecken:** oben ein großes echtes Bild, dessen Inhalt wechselt (Geschichte des Tages oder Ratefrage).
    Touren nach Dauer wählbar, sobald eine Stadt genug Touren hat (Annahme: ab sechs). Jede Seite endet mit zwei
    oder drei Karten verschiedener Art, damit man von einem zum nächsten kommt.
  - **Karte:** „Losspazieren“ ist dort der eine Knopf unten, in normaler Größe. Nach dem Antippen bleibt nur eine
    schmale Leiste. Vorschläge „in der Nähe“ stehen dort nicht.
  - **Pin angetippt:** Die Geschichte beginnt gleich als Vorschau, „Weg zeigen“ steht klein daneben. Lesen geht
    überall, eingesammelt wird vor Ort. Nur in einer laufenden Tour bleibt der nächste Halt bis zur Ankunft zu.
  - **Tour beenden:** ausgeschriebener Knopf mit Rückfrage. **Am Halt:** eine Zeile vor dem Hören, als ganzer Satz.
  - **Kleine Orte:** drei Arten von Punkten wie in der Skizze, das Wort „Kurz erklärt“, ernste Orte alle nüchtern.
  - **Meldungen:** keine für kleine Orte. Stufe 1 ist „auf Tour und nach Losspazieren“; ohne Start siehe J401.
  - **„Dein Tag“** als Zeitachse über mehrere Tage; was darin steht, ist J389.
  - **Bilder:** echte Bilder zuerst (Foto, historisches Foto, Gemälde, Stich), eigene Zeichnung nur als Ausnahme.
  - **Arbeitsweise:** Claude bewertet eine Idee erst und sagt, ob sie sinnvoll ist, bevor er sie umsetzt.
  Noch offen: Reiter „Spielen“ (Tendenz: zurückholen, J397), eines oder zwei Hör-Formate (J400), die Fragen zur
  Startseite (J398).
- E21 (Janek, 27.12.2026 nachts): **Entdecken, die Einzelheiten.** Oben steht eine Bühne zum Wischen mit
  höchstens fünf Karten verschiedener Art (Geschichte des Tages, Ratefrage, Tour, Thema, andere Stadt), vorn
  bei jedem Öffnen eine andere Art („wie die Story bei Instagram“). Darunter eine schmale Zeile für Neues,
  höchstens eine, an den meisten Tagen leer; Rang: Einladung zur Rallye, „Dein Tag gestern“, neue Tour oder
  Stadt, „Damals und heute“ in der Nähe, Medaille. Die Rangliste steht dort nicht. Die Seite endet nach den
  Städten mit einer Tür in den Feed der Geschichten und Rätsel (P22), der über alle Städte geht; eine endlose
  Liste auf der Seite selbst gibt es nicht. „Dein Tag“: auch Vorbeigekommenes, nur auf dem Gerät, ohne
  Uhrzeiten. Hören: Es bleiben zwei Dinge, das Stück zu einem Thema oder Viertel und die Tour; die Wörter sind
  noch offen (Vorschlag „Einführung“ und „Tour“, J400). Auf der Entscheidungsseite freigegeben: das Paket
  `flutter_local_notifications` für lokale Meldungen, und `just_audio`, `audio_service`, `audio_session` als
  Vorschlag an Dairen. Baufreigabe für den Reiter hinter einem Schalter: „Damit soll die heute Nacht anfangen.“
  Neue Idee, noch im Refinement: ein fertiges Hörstück je Ort, aus dem Touren, Losspazieren und eigene Routen
  zusammengesetzt werden (löst die Frage J399, weil nichts live erzeugt wird).
- E22 (Janek, 29.12.2026 abends, nach einem Gespräch mit Dairen): **„Karte zuerst“ gilt fest, E20 ist darin
  überholt.** Entdecken ist kein eigener Reiter mehr, sondern das Blatt über der Karte. Grund: Wer die App neu
  öffnet und keine Karte sieht, hält sie für eine Sammlung kurzer Geschichten. Die Seiten dahinter bleiben, ebenso
  der Rest von E20 und E21. Dazu:
  - **Orte suchen,** nicht nur Städte. Jede Geschichte und jeder kleine Ort lässt sich in eine eigene Tour legen,
    auch von zu Hause.
  - **Wikipedia** nur als kleine Quellenzeile, kein auffälliger Knopf.
  - **Halte einer fertigen Tour:** vorher eine kurze Auskunft zum Ort, die besondere Geschichte erst vor Ort.
    „Trotzdem lesen“ bleibt (J404).
  - **Losspazieren** bleibt als Wort, mit einer Zeile darunter. Weniger wuchtig, mit einem anderen Zeichen.
  - **Rallye und Schnitzeljagd** kommen in Version 2.
- E23 (Janek, 29.12.2026 abends, Entscheidungsseite): **Inhalt und Start.** Erst 30 Münchner Texte, dann liest er
  quer; Touren erst, wenn die Texte da sind, am Ende 15 bis 20 oder mehr (je Viertel eine Einführung und ein bis
  zwei Touren, dazu Thementouren). Zu jeder Geschichte gleich eine Ratefrage, auch zu ernsten, aussortiert wird
  später. Er liest fünf zufällige je Paket. Rätsel zum Start: Frage des Tages, Rätsel am Stück („Nur Rätsel“),
  Rätsel der Woche (Form offen, er mag „Wo ist das?“). Eine Tour ist eine durchgehende Aufnahme, einzelne Stücke
  kommen danach. Wörter „Einführung“ und „Tour“ (J400), Stimmen Lena und Max mit einem Satz am Anfang. Im
  Stadtmenü nur Städte mit Geschichten. Nach dem ersten „Losspazieren“ darf die App nach „immer“ fragen, Dairen
  muss zustimmen (J401). Kleine Orte pausieren, bis München geschrieben ist (J392). Start mit München, Weimar kurz
  danach. Test draußen, sobald die erste Tour fertig ist. Vorgezogen wird nur „Eine Stadt wünschen“.
- E24 (Janek, 29.12.2026 spätabends, zur zweiten Skizze): **Wie „Karte zuerst“ sich verhält.**
  - Proben sieht er nur noch als echte Flutter-App, keine HTML-Skizze mit gemalter Karte mehr.
  - Ein Tipp auf den Reiter „Karte“ zeigt das Blatt halb offen. Eingeklappt bleibt immer ein Streifen zu sehen.
  - Vier Reiter: Karte, Spielen, Reisebuch, Profil (J406).
  - Die Linie der vorgeschlagenen Tour ist überall antippbar. Sie leuchtet auf, die Karte zeigt die ganze Tour, das
    Blatt ihre Halte, ein Tipp auf einen Halt springt dorthin.
  - Die Vorstellung der Stadt ist die oberste Karte im Blatt, bis man sie angeschaut hat. Sie öffnet sich nie von
    selbst. Darunter „Wie viel Zeit hast du?“ und die Touren.
  - Gemerktes und geplante Touren stehen in Entdecken, das Reisebuch zeigt nur Erlebtes.
  - Knöpfe und Pillen werden kleiner, „Hinlaufen“ ist kein Hauptknopf mehr. Ortstexte werden länger als zwei Sätze.
  - Es muss klar sein, dass Meldungen erst nach „Losspazieren“ kommen. Dafür entsteht ein neues Tutorial.
  - Blatt, Karte und Figur bewegen sich als eine Bewegung.
  - Jedes Rätsel hat ein Foto und etwas, woraus man die Antwort schließen kann. Die Arten wechseln.
  - Jeder Ort in Deutschland zeigt nach der Suche ein schönes Bild (P177). Am Ende steht für Bilder, Ortstexte und
    Rätsel je eine Strecke, die für jede Stadt läuft.
- E25 (Janek, 29.12.2026 nachts, nach den ersten Rätselproben): **Welche Rätsel ihm Spaß machen.**
  - Gern mehr: „Was war früher?“ mit zwei leicht abwegigen Geschichten, „Wer gehört wozu?“, „Wer war’s?“ (Beschreibungen,
    nie drei Namen), Schätzen. Seltener: „Wo ist das?“, „Zeig drauf“, die einfache Frage mit drei Antworten.
  - Ohne ein wirklich gutes, passendes Foto kommt ein Rätsel nicht hinein.
  - Nach der Lösung stehen zwei, drei Sätze mit der Geschichte dahinter.
  - Das Rätsel der Woche entfällt, für ihn unterscheidet es sich nicht von den anderen. Kein Bild öffnet sich über Tage.
  - Supabase Pro (D62) trägt er.
- **Richtung in Klärung** (Janek, 25.12.2026, mittags): FACT soll wie Komoot aufgebaut sein, für Tourismus. Lesen und
  hören geht überall, auch zu Hause, einsammeln nur vor Ort. Erst München, dann andere Städte. Bis eine Skizze
  freigegeben ist, beginnt kein neuer Bildschirm, auch nicht für P147, P150 und P155.
- Runde 2, nach Empfehlung: Gäste dürfen entdecken und lokal sammeln, Münzen
  gibt es erst mit Konto (Schema-Semantik). Benutzername einmalig, wie im
  Schema. Foto-Rätsel nicht in v1. Konto löschen ist Pflicht für v1.

## Pakete

### Zuerst: die Kernfunktion (Janek, 25.12.2026)

- [~] **P147 FACT meldet sich beim Vorbeilaufen.** Handy in der Hosentasche, es vibriert, und
  man sieht, an welcher Geschichte man gerade vorbeigekommen ist. Janek nennt das die
  Kernfunktion von FACT. Gemeint sind Meldungen, die das Gerät selbst auslöst, kein Versand vom
  Server; der Standort bleibt auf dem Gerät. **Ablauf:** 1. Recherche (iPhone, Android, Akku, andere Apps,
  Menschen, Bausteine, Recht und Stores), 2. zwei bis drei Vorschläge, gemessen an
  Zuverlässigkeit, Akku, Störung, Verständlichkeit, Berechtigung, Store-Prüfung und Aufwand,
  3. Gegenlesen durch erfahrene Entwickler und Testnutzer (Agenten), 4. Fragerunden mit Janek,
  5. Entscheidung mit Janek, Abnahme durch Dairen. **Vorher wird nichts gebaut:** neue
  Berechtigung, neue Pakete und Datenschutztexte brauchen Zustimmung. Janeks erste Idee
  (einige Stunden aktiv, Reagieren verlängert) ist eine Möglichkeit von mehreren, kein Maßstab.
  **Stand 25.12.2026:** Schritte 1 bis 3 fertig, erste Fragerunde beantwortet (E15), klickbare Skizze
  „Losspazieren“ fertig. Takt an 356 künstlichen Wegen durchgerechnet: ohne Pause rund 21 Meldungen je
  Stunde in der Altstadt, 8 bis 9 im Schnitt. Lange Stille kommt von fehlenden Orten. Offen:
  zweite Fragerunde (J354, J357, J358) und ein Nachmittag auf der Straße mit der Test-App. Am Emulator
  blieb sie auch mit gesperrtem Handy wach und meldete rund 30 Sekunden vor dem Ort.
  **Regelkern gebaut, an nichts angeschlossen** (`lib/features/walk/domain/`, Konzept Abschnitt 10): Meldung, ein Ziel,
  Ruhe nach fünf ohne Reaktion, Liste bis Mitternacht, Ende. Gemessen 19 Meldungen je Stunde in der Altstadt, 9,5 über
  alle Wege. Unabhängig gegengeprüft, zwölf Punkte behoben (E-1018). Fußweg auf dem Gerät gerechnet: taugt für
  Entfernung und Linie, das Ziel bleibt per Luftlinie (Abschnitt 9, D130). Bildschirme warten auf Janeks Ja zur Skizze, Rechte und Pakete auf Dairen.
  Konzept für Dairen: `p147-walk-notices.md`.
  **Entschieden am 25.12.2026:** kein schwarzer Bildschirm, frei laufen, Ziel ist immer die nächste noch offene
  Geschichte, es vibriert nur bei der Ankunft und an jeder, nach etwa fünf ohne Reaktion ist Ruhe. Offen: Skizze v2,
  der Zweck bei Google, Fußwege auf dem Gerät statt vom Dienst (Abschnitt 9 im Konzept).
- [?] **P154 Stadt wünschen** (Idee Janek, 25.12.2026: Geschichten auch dort, wo es noch keine gibt). Vorschlag:
  In einer leeren Stadt fragt FACT, ob sie als Nächstes kommen soll, zählt die Wünsche und meldet sich, wenn sie da
  ist. Geschichten entstehen einmal je Stadt, geprüft, nicht beim Öffnen der App. **Erst Skizze, dann Bau.** Braucht
  eine Tabelle (Dairen) und nichts, was laufend kostet. Dazu Orte aus OpenStreetMap blass auf der Karte, mit
  „Hier gibt es noch keine Geschichte. Wünschen?“
- [?] **P155 Hören in die Mitte** (Janek, 25.12.2026, nach einem Versuch mit einer anderen App: Eine Gruppe hält das
  Handy in die Mitte und hört zu). Vorschlag: „Anhören“ als großer Knopf an jeder Geschichte, einmal erzeugte
  feste Stimme statt der des Geräts, Ton läuft bei gesperrtem Handy weiter (J15 neu). Skizze zuerst. Kosten der
  Stimme nur mit Janeks Ja, der Ton im Hintergrund braucht Dairen. Längere Hörfassungen später (P135).
- [x] **P156 Überall lesen, hinter dem Schalter `read-anywhere`** (Janek, 25.12.2026: Lesen geht überall,
  eingesammelt wird nur vor Ort). Ab Werk aus, für Nutzer ändert sich nichts. An: ganzer Text und ganzes Vorlesen
  aus jeder Entfernung, darunter die vorhandene Karte zum Einsammeln mit Entfernung. Knopf, Coins und Rätsel
  bleiben am Ort. Im Regelkern von Losspazieren erledigt nur noch das Einsammeln eine Geschichte, Lesen lässt sie
  offen. Offen: der Weg von der Karte zur Akte und ein Satz der Vorschau (J382), E-1019.
- [x] **P157 „Spielen“ ist zum Start aus, hinter dem Schalter `play`** (E16). Ab Werk aus: Die Leiste hat
  drei Reiter (Karte, Reisebuch, Profil), die Karte zeigt keine Jagd- und Runden-Pille, die Akte keine Rätsel,
  das Tutorial hat drei Schritte, und `/challenges`, `/puzzle/…`, `/hunt/…`, `/hunt-story/…` und
  `/rally/…` führen auf die Karte. `rally` und `picture-puzzles` zählen nur zusammen mit `play`. An: alles
  wie bisher. Eine gespeicherte Jagd bleibt auf dem Gerät und wird ohne Schalter nicht gelesen. Offen: Texte,
  die Rätsel versprechen, die Medaille „Rätselfuchs“ und die Store-Unterlagen (J383, E-1020).
- [x] **P158 Kleine Orte München ausgewählt und getextet** (außerhalb des Repos), Entscheidungen E17 und E18
  festgehalten, Tabellenvorschlag an Dairen (D132). Nur Dokumente, kein Code (E-1021).
- [x] **P159 Englische Fassung der kleinen Orte** (E17), außerhalb des Repos. Nachweis: 996 Texte übersetzt,
  Skriptprüfung ohne Fehler, elf von Hand gegen das Deutsche gelesen.
- [?] **P160 Kleine Orte in der App, hinter einem Schalter** (E17). Blockiert: D132 (Dairen) und Janeks Blick auf
  die Ergebnisseite, dazu J384.
- [?] **P161 Seite „Entdecken“** (E16, E18). Blockiert: Janeks „passt so“ zur Skizze, dazu J385.
- [?] **P162 Hör-Tour** (E18). Blockiert: die Hörprobe und die Pakete für Ton und Benachrichtigungen, die nicht
  freigegeben sind.
- [x] **P163 Kleine Orte: Abschluss München und Verfahren für ganz Deutschland** (E19). Alles liegt außerhalb
  von Git, in der App und in der Datenbank ist nichts.
  - **Streichregel geprüft** (200 Orte blind, erfundene Besucher): Die Regel trennt richtig. Bekannte Orte
    scheiterten an ihrer Art, 14 Artikel waren ohne Text (E-1022).
  - **Abschlussdurchgang München:** 1.059 gezeigte Orte, 63 zurückgeholt, 176 mit drittem Satz. Das Englisch
    der dabei neuen Texte ist nur per Skript geprüft.
  - **Lesetest zur Länge** (erfundene Leser): Die längere Fassung gewann klar, beide standen aber
    nebeneinander. Daraus folgt die Regel zum dritten Satz (E19).
  - **Schlankes Verfahren,** ersetzt für Deutschland die Stufen aus E17: ein Durchgang kleines Modell zur
    Vorauswahl, ein besseres entscheidet und schreibt deutsch und englisch, danach Gegenlesen aller Texte.
    Gemessen an 300 Münchner Orten: Die Vorauswahl verliert 6 von 110 gezeigten, keinen bekannten. Aufwand
    rund 30 % des alten. Die Entscheidung des besseren Modells schwankt zwischen zwei Läufen.
  - **Probelauf** Dachau und Fürstenfeldbruck: 292 Artikel, 104 gezeigt.
  - **Erste Tranche Münchner Umland:** 1.500 Artikel, 723 gezeigt.
  - **Kosten, gemessen:** rund 2 Punkte Wochennutzung je 1.500 Artikel (andere Arbeit lief teils mit).
    Deutschland hat laut Abzug rund 137.000 Artikel, hochgerechnet 150 bis 180 Punkte, also anderthalb bis
    knapp zwei ganze Wochen. Die frühere Hochrechnung war zu niedrig.
  - **Vor der nächsten Tranche offen:** Ereignisse rutschen durch den Artenfilter, ein frisches Unglück soll
    nicht erscheinen, die Zuordnung „Teil von“ ist nicht geprüft. Keine weitere Tranche vor J392.
  - **Nachtrag 27.12.:** Die Tranche ist nachgebessert, 713 Orte statt 723. Der Lauf hat jetzt einen Filter für
    Ereignisse, Unglücke ab 1997 erscheinen nicht. Die geänderten Aufträge sind erst an der nächsten Tranche
    erprobt. Der Filter lief nie über München: Dort stecken vier Ereignisse als Orte (E-1023), der Bestand hat
    1.055 statt 1.059 Orte. Zwei Umland-Orte sind noch nicht als ernst markiert.
  **Seit 31.12.2026 (Janek):** Jeder Kartenpunkt wird doppelt geprüft, gegen OpenStreetMap. Wikidata und Artikel
  zählen zusammen als eine Quelle. Stand: 1.416 von 1.772 bestätigt, nur die kommen auf die Karte.
- [?] **P164 Entscheidungsgrundlage für den Aufbau** (J390, J394 bis J396). Der Aufbau ist entschieden (E20,
  Zwei Reiter), einzelne Fragen sind noch offen. Außerhalb von Git
  liegt eine Seite mit 25 Fragen, jede Möglichkeit als Handy-Ansicht aus der Skizze. Grundlage:
  - **Drei Aufbauten** durchspielbar: Karte zuerst, Zwei Reiter, eine Seite mit Kartenknopf.
  - **Code gelesen:** Die Hülle hat ab Werk schon Karte, Reisebuch, Profil. Kein hochziehbares Blatt, keine
    Seite Entdecken, keine Meldungen, kein „Dein Tag“. Alle drei Aufbauten gehen hinter einem neuen Schalter mit
    einem Zweig am Ende von `ShellTab` (Muster P157). Kartenknopf ist der kleinste Umbau, Karte zuerst der
    heikelste (Gesten von Blatt und Karte, nur am Gerät prüfbar).
  - **Test mit zwölf erfundenen Nutzern** auf Standbildern, Zahlen in J390. Die Reihenfolge des Zeigens hat
    das Ergebnis mitbestimmt.
  - **Baubar ohne Freigabe,** mit Beispieldaten: Schalter, Entdecken als Seite oder Blatt, Tour-, Themen- und
    Viertelseite, Stadtmenü, Zurück per Wischen, Hör-Ablauf im Vordergrund, Punkt und Karte der kleinen Orte,
    „Dein Tag“ aus Eingesammeltem. **Nicht ohne Freigabe:** Meldungen, Ton und Standort bei gesperrtem Handy,
    Standortverlauf, Tabellen.
  - **Widersprüche, die mit der Wahl zu klären sind:** „Zurück per Wischen“ gegen J135; „ohne Schnitt um
    Mitternacht“ gegen E15 und den Regelkern von P147; E11 „Karte bleibt“ gegen jeden Aufbau mit Blatt; E18 gegen
    `read-anywhere`; „Tour starten“ braucht den Schalter `walking-tour`.
- [?] **P165 Startseite: fester Aufbau, wechselnder Inhalt, Rätsel und Spiele** (J397, J398, J400, J401).
  Teilweise entschieden (E20). Wartet auf Janek,
  die Fragen stehen als Abschnitt „Startseite“ auf der Seite aus P164. Inventur dazu: Was die App schon hat
  (Schnitzeljagd, Rallye, Rätsel am Ort, Geschichte des Tages, Medaillen, Rangliste) und was geplant ist („Dein
  Tag“, „Damals und heute“), bekommt entweder einen festen Platz, einen Platz mit Anlass oder bleibt bewusst
  draußen (Coins, Kommentare, Einstellungen). *Fertig, wenn* Janek gewählt hat und die Regeln als Tests stehen.
- [x] **P167 Reiter „Entdecken“, Schritt 1 (E20, E21).** Hinter dem Schalter `discover`, ab Werk aus. Mit ihm
  steht „Entdecken“ in der Leiste ganz links (Route `/discover`, ohne ihn Umleitung zur Karte). Neues Feature
  `discover_home`: Bühne mit höchstens fünf gemischten Karten, neu gemischt nach 30 Minuten Pause, an einem
  neuen Tag oder von Hand; Zeile für Neues mit Rangfolge; Reihen Weiter, Themen, Viertel, Touren, Zum Reinlesen,
  Rätsel und Spiele, Städte; Dauerwahl ab sechs Touren. Der Inhalt ist Beispielinhalt, die Tabellen gibt es
  noch nicht. Antippen führt nur bei Geschichte des Tages und Ratefrage weiter (`/daily`). Offen: J402.
- [x] **P168 Reiter „Entdecken“, Schritt 2.** Weiter hinter dem Schalter `discover`. Tourseite
  (`/discover/tour/:id`), Themen- und Viertelseite (`/discover/topic/:id`, `/discover/district/:id`), Ziele für
  Städte, Spiele und die Zeile für Neues, am Ende die Tür „Weiterstöbern“ in den Feed (`/daily`). Jede Seite endet
  mit zwei oder drei Einträgen verschiedener Art. Inhalt bleibt Beispielinhalt. Auf der Tourseite fehlt „Tour
  starten“ (P170). Der Vorschlag für die Tabellen liegt bei Dairen (D133,
  `docs/handover/discover-content-proposal.md`). Offen: J403.
- [x] **P169 Zurück per Wischen, überall (Janek, 26.12.2026; E-1024).** Jede Unterseite hat jetzt einen Übergang
  und lässt sich auf iOS vom linken Rand schließen, auch Fakt, Rätsel und Geschichte des Tages (J135). Wo eine
  Seite nachfragt oder einen Schritt zurückgeht (Creator, Redaktion), tut sie das auch beim Wischen. Ein Test geht
  über alle Routen, neue Seiten nehmen `SwipeBackRoute` (`lib/app/routing/swipe_back.dart`).
- [x] **P170 Eine fertige Tour gehen.** Der Rundgang kann jetzt auch ein eigenes Ziel haben, feste Halte und eine
  Kennung. Der nächste Halt bleibt zu, bis man da ist, darunter „Trotzdem lesen“ (E20). „Tour beenden“ steht
  ausgeschrieben und fragt nach. Die Tourseite hat den Knopf „Tour starten“, sobald eine Tour drei Halte mit
  vorhandenen Geschichten hat; die Beispieltouren haben keine. Braucht `discover` und `walking-tour`. Plan mit
  Fällen: `p170-fertige-tour.md`. Echte Touren brauchen D133. Offen: J404.
- [x] **P171 Echter Inhalt, soweit er ohne neue Tabellen geht.** Städte aus dem Katalog, „Zum Reinlesen“ aus den
  vorhandenen Fakten der Stadt (höchstens zehn, ohne Gesammeltes und ohne geschlossene Halte), die Geschichte des
  Tages mit ihrem echten Titel. Was echt und was Beispiel ist, steht nur in `live_content.dart`. Eine Geschichte
  öffnet sich jetzt im Zweig von „Entdecken“ (`/discover/story/:factId`), Zurück führt also dorthin und nicht auf
  die Karte. Touren, Themen und Viertel brauchen D133. Zu sehen ist das erst, wenn Fakten in der Datenbank
  stehen. Offen: J405.
- [x] **P172 „Entdecken“ am Emulator durchgespielt** (29.12.2026, lokale Datenbank, Debug-Bau). Kein Absturz, keine
  Meldung über abgeschnittene Inhalte, Deutsch, Englisch, Schrift 1,3 und 2,0. Behoben: E-1025 bis E-1030. Unter
  einer Geschichte aus „Entdecken“ stehen jetzt Karten zum Weitermachen. Bekannt und offen: Am Ende einer langen
  Geschichte ist der Pfeil oben nicht mehr zu sehen, Wischen und die Zurück-Taste gehen. Nicht geprüft: iPhone,
  echtes Handy, Ruckeln, eine Tour gehen.
- [~] **P173 „Karte zuerst“ (E22).** Erst die klickbare Skizze mit Ortssuche, „In die Tour“ und Reiter „Spiele“,
  dann Janeks Urteil, dann der Umbau hinter dem Schalter `discover`: Entdecken als Blatt über der Karte. Heikel
  sind die Gesten von Blatt und Karte, gültig geprüft wird das nur am Gerät. Plan in neun Schritten:
  `p173-karte-zuerst.md`. S1 (Inhalt vom Gerüst gelöst), S2 (Regel und Stufe) und S3 (Blatt auf der Karte) sind
  gebaut, S8 wartet auf Janeks Urteil zur Flutter-Probe (E24) und J407. *Fertig, wenn* der Reiter „Entdecken“
  weg ist und alle Wege aus P167 bis P172 vom Blatt aus gehen.
- [~] **P174 Orte suchen und eine eigene Tour bauen (E22).** Suche über Städte, Geschichten und kleine Orte. Eigene
  Tour aus dem vorhandenen Rundgang, auch von zu Hause geplant. Plan in elf Schritten: `p174-ortssuche.md`. **S1
  gebaut am 01.01.2027:** Die Startsuche im Rundgang verzeiht Umlaute und Tippfehler. S2 bis S5 wären allein toter
  Code und folgen nach Janeks Urteil zum Aussehen (J407, J410). Kleine Orte brauchen eine Tabelle (D132).
- [ ] **P175 Rätsel vom Sofa (E23).** „Nur Rätsel“, eine Stadt durchspielen mit Fortschritt, im Reiter
  „Spielen“ (J406). Kein Rätsel der Woche (E25). Braucht die Rätsel aus P178.
- [?] **P176 Eine Stadt wünschen (E23).** Der Tabellenvorschlag liegt seit 29.12.2026 bei Dairen (D-12). Offen sind seine
  Tabelle und eine Probe des Bildschirms für Janek, die mit S8 von P173 kommt.
- [~] **P177 Ein Bild für jeden Ort in Deutschland (E24).** Wer einen Ort sucht, sieht oben ein Bild von ihm, nie eine
  leere Seite. Strecke: Liste aller Gemeinden, Foto suchen (Wahrzeichen, Altstadt, Ansicht; keine Wappen und Karten),
  Lizenz und Urheber festhalten, Motiv ansehen, Zweifelsfälle an Janek. Ohne gutes Foto ein ehrlich beschriftetes
  Bild aus der Gegend. Tabelle und Speicherplatz sind ein Vorschlag an Dairen. *Fertig, wenn* eine Stichprobe von
  100 Orten ohne leere Seite und ohne falsches Motiv ist.
  **Stichprobe vom 29.12.2026** (40 Städte, 60 Gemeinden): 90 von 100 Orten haben ein brauchbares Bild, 8 ein schwaches,
  2 keins. Drei Stufen tragen: Fotos aus dem Wikipedia-Artikel, dann Fotos im Umkreis, zuletzt das schönste Motiv der
  Gegend mit Entfernung (Gückingen zeigt den Limburger Dom). Der Dateiname allein wählt oft falsch (Landkarte, Porträt,
  Landebahn), deshalb sieht ein kleines Modell jedes Bild an.
  Das reicht nicht: Falkenberg/Elster bekam ein Bild der Partnerstadt Warburg. Pflicht ist darum der Abgleich mit der
  Lage des Fotos, und Bilder aus Nachbarorten heißen immer so.
  **Zweite Stichprobe vom 30.12.2026,** 100 neue Orte, jetzt mit Lageprüfung und Stadtteilen: Alle haben
  ein brauchbares Bild, 21 ein sehr schönes, keins zeigt einen falschen Ort. 54 kommen aus dem Artikel, 17 aus dem
  Umkreis, 29 aus dem Nachbarort. Die Liste hat 14.651 Orte (10.743 Gemeinden, 3.908 Stadtteile). Ein Volllauf wären
  rund 21.000 Abfragen, 2 bis 15 Tage je nach Antwortzeit, und jedes Bild wird angesehen. **Empfehlung:** in Portionen,
  zuerst die Städte und die Stadtteile der Startstädte, Dörfer danach. Davor drei Änderungen an der Strecke: Stadtteile
  ohne eigenes Bild nehmen das ihrer Stadt und nicht das des nächsten Nachbarn, Bilder nur unter GFDL oder GPL fallen
  weg, und die Fotodaten ziehen aus einer Datei in eine kleine Datenbank.
  **Stand 01.01.2027:** Die drei Änderungen sind gemacht. Die erste Portion ist fertig, 2.148 Orte, im Kern alle
  Städte: 2.085 haben ein gutes Bild, 61 ein schwaches, zwei keins. Zwei eigene Stichproben mit je 48 Bildern ergaben 42 und
  44 gute, keins zeigte erkennbar einen falschen Ort. Stadtteile nehmen das Bild ihrer Stadt. Auch die 3.000
  größten Gemeinden sind durch (02.01.2027), 233 davon mit einem Bild aus dem Nachbarort. Eine Stichprobe ergab
  39 gute von 48 und ein Bild aus einem fremden Ort. Eine Textsuche fand in beiden Portionen zusammen rund 15 solche
  Fälle. Sie werden ersetzt, und die Strecke prüft das künftig selbst. Danach kommt die nächste Portion. Stadtansicht, Markt und Altstadt haben Vorrang. Der Abruf
  läuft allein, das Ansehen und Benoten nicht: Ganz ohne Augen trägt die Strecke noch nicht.
  **Vorschlag für die Datenbank** liegt bei Dairen (`docs/handover/places-proposal-2027-01-01.md`, D-08 und D-34). Vor dem
  Einspielen fehlen noch: der Lizenzlink, ein Satz zur Änderung und ein Alternativtext je Bild, der Schlüssel des
  geliehenen Orts und Janeks Blick auf Stichproben. Die Namen sind seit dem 01.01.2027 sauber: 1.671 Zusätze aus
  Artikeltiteln sind weg, sieben Städte haben einen englischen Namen, 52 doppelte Stadtteile sind markiert.
- [~] **P178 Rätsel-Strecke (E24, E25, zu P175).** Aus jeder Geschichte das eine passende Rätsel, oder bewusst keins:
  Art wählen, schreiben, Foto suchen, Zweifler, Blindtest. *Fertig, wenn* sie nach München auch in Weimar ohne
  Nachhelfen trägt und Janek die Rätsel gern spielt. **Stand 29.12.2026:** Aus 30 Münchner Texten sind 19 Rätsel in acht
  Arten geworden, zehn Texte haben bewusst keins. Er bewertet sie einzeln. Danach führt die Faktensitzung die Inhalte
  weiter, hier bleiben Arten, Bedienung und Format. **Pausiert seit 30.12.2026:** Janek denkt die
  Rätsel grundsätzlich neu, aus Fakten abgeleitete wirken auf ihn oft zufällig. Die Fragerunde führt die
  Faktensitzung, bis dahin entstehen keine neuen Rätsel.
  **Stand 31.12.2026, gemeldet aus der Fakten-Sitzung:** Janek trennt zwei Sorten. Stadträtsel für zu Hause hängen
  nicht an den Fakten, Rätsel für die Schnitzeljagd hängen am Ort. Beide erst nach gründlicher Recherche. Die einfache
  Ratefrage je Geschichte entsteht danach aus den fertigen Texten. Bis dahin hier nichts bauen, auch P175 wartet.
- [ ] **P166 Persönlicher Stadtführer (Backlog, Janek am 27.12.2026).** Vorbild Routes: Neben den fertigen
  Hör-Touren erzählt die App zu einer selbst gebauten Route oder beim freien Gehen, erzeugt aus unseren geprüften
  Fakten und mit erzeugter Stimme. Nicht vor den Touren und der Meldung beim Vorbeilaufen. Vorher zu klären (J399):
  Widerspruch zu „keine live erzeugten Texte“ vom 25.12., Kosten je Nutzung, Schlüssel auf dem Server. Der
  Schalter `ai-guide` aus dem Prototyp ist dafür schon angelegt.
- [~] **P148 Googles neue Grenzen für Speicher und Code** (gelten ab 15.02.2027, `go-live.md`
  Abschnitt 3). R8 ausdrücklich in `android/app/build.gradle.kts` eintragen, Größe des Java- und
  Kotlin-Codes am Release-Bau ablesen, Arbeitsspeicher mit Karte und 3D-Figur messen, sichtbar und in
  der Tasche. Auf dem Emulator vorab, gültig ist ein echtes Handy mit 4 GB. *Fertig, wenn* die Werte
  im Dokument stehen und unter den Grenzen liegen. **Stand 25.12.2026:** R8 steht fest in der Datei, ein
  Test hält es fest. **Gemessen am 31.12.2026:**
  - Code: `flutter build apk --release --analyze-size` nennt für `classes.dex` gepackt rund 1 MB, das ganze APK für
    arm64 hat 63 MB.
  - Arbeitsspeicher am Emulator mit 4 GB, App und WebView zusammen (PSS und Swap), je einmal gemessen: nach dem Start
    600 MB, nach viel Schieben auf der Karte 590, mit offener Geschichte 668, im Hintergrund 591, im Rundgang 663, dort
    mit dunklem Bildschirm 647.
  - Gemessen ist der Debug-Bau, weil der Release-Bau eine lokale Datenbank ohne https zu Recht ablehnt. Der Release-Bau
    dürfte weniger brauchen, gemessen ist das nicht.
  - Offen: ein echtes Handy mit 4 GB. Grafikspeicher und Bilder meldet der Emulator mit 0, die Grenze von 200 MB für
    Bilder ist also ungeprüft.

- [?] **P152 Nächtliche Sicherung der Datenbank** (J73). Skripte in `tool/backup/`, Anleitung
  `docs/operations/sicherung.md`. Verschlüsselt, eine halbe Sicherung endet mit Fehler, Zurückspielen lokal
  durchgespielt. Wartet auf den Ablageort (J374 bis J376) und Dairen (D127, D128), nötig vor den ersten echten Konten.
- [?] **P149 Was Nutzer ähnlicher Apps wirklich sagen** (Janek, 25.12.2026). Ausgewertet sind
  Rezensionen von Field Trip, zeigmal., Lauschtour, Autio, GuideAlong, VoiceMap, Questo und
  anderen (rund 1.440 deutschsprachige, rund 1.700 internationale einzeln gelesen, der Rest nach
  Stichworten). **Häufigster Löschgrund bei Field Trip: am eigenen Ort liegt nichts.** Vorschläge, über die
  Janek entscheidet:
  - *höher:* gutes Vorlesen, auch bei gesperrtem Handy (heute endet es beim Sperren, J15); eine
    Stadt erst öffnen, wenn genug darin liegt; Einheimische ansprechen; Geschichten der Stadt vorab
    aufs Gerät laden (gehört zu P147); das Reisebuch verliert nie etwas.
  - *niedriger:* Kommentare und Herzen (P129) vermisst kaum jemand; die Rallye (P126) erst einschalten,
    wenn sie technisch rund läuft, denn Rallye-Apps bekommen ihre schlechten Noten vor allem dafür.
  - *fehlt:* Themen wählen, zu denen FACT sich meldet; „Stimmt hier etwas nicht?“ an jeder Geschichte,
    für Korrekturen neben dem Melden von Missbrauch.
  - *so lassen:* Gastmodus, kurze Geschichten, eigenes Tempo, sichtbare Quellen, Orte einreichen.

- [?] **P150 Fertige Touren und Rallyes von FACT** (Janek, 25.12.2026), nach P147. **Konzept und
  Skizze fertig, wartet auf Janek (J359 bis J362, J371 bis J373):** ja, aber klein beginnen, als Karten im ersten Schritt des Rundgangs,
  hinter einem Schalter. Jede Tour läuft Janek vorher ab. Rallyes später, zu den neuen Geschichten
  gibt es noch keine Rätsel. Unterbau ist der Entwurf #127 (J137, D40), dort fehlen Felder (D123).
  **Vor dem Bau im Rundgang zu lösen:** gesammelte Halte fallen heute heraus, der Planer baut einen Ring
  statt einer Strecke, beim Einstieg mittendrin rutschen die ersten Halte ans Ende, zurückgezogene Fakten
  verschwinden still. Engpass sind fertige Geschichten mit Punkt auf der Karte. **Später:** Touren von Nutzern, teilen,
  Likes, Empfehlungen.
- [?] **P151 Damals und heute als Erlebnis** (Janek, 25.12.2026: „super wichtig, komplett refinen“), nach
  P147. An einer Geschichte einen Knopf antippen, das Handy hochhalten und das alte Foto an der
  richtigen Stelle sehen, wie bei zeigmal. FACT führt dorthin, wo man stehen und wohin man schauen
  soll. **Konzept und Skizze fertig, wartet auf Janek (J363 bis J366):** Foto über dem
  Kamerabild und im Foto umschauen als eine Ansicht, der Mensch rastet das Foto ein, weil der Kompass zu
  ungenau ist. Zuerst ein Versuch am Isartor mit echten Handys. Das Paket `camera` braucht Zustimmung (D124).
  Baut auf P128 auf. Größte Hürde sind Bilder mit sauberer Lizenz, bekanntem Standort und bekannter
  Blickrichtung.

### Fundament

- [x] **P01 CI repariert.** Der Job `schema` in `.github/workflows/gates.yml`
  baut Dairens zwölf Migrationen von null (`supabase/config.toml` neu, passend
  zu `app`/`private`), Gate 5c durch pgTAP ersetzt.
  *Fertig, wenn* ein Push auf `claude/**` grün ist.
- [x] **P02 Doku-Neuaufbau.** HANDOFF unter 150 Zeilen; ADR-010 `superseded`,
  ADR-011 „Backend gehört Dairens Schema, Änderungen nur über Git";
  `docs/rebuild/steps.md` mit einer Zeile je Schritt (Status, Server-Funktion,
  Besitzer); Protokoll nach `docs/protocol/`; die Entscheidungen oben in die
  Entscheidungsliste. *Fertig, wenn* kein Dokument mehr das alte Schema als
  gültig beschreibt.
- [x] **P03 Testdaten.** (Ballon-Check am Emulator folgt nach dem Docker-Neustart.) `tool/import_legacy_facts.dart` übersetzt das
  Altbackup (nur `public.facts`) in Dairens Schema: Städte, Kategorien, Fakten,
  Texte de/en, Quellen, Rätsel. Ausgabe lokal und gitignored; ins Repo kommt
  nur `supabase/seed.sql` mit einer Stadt und rund zehn Fakten.
  *Fertig, wenn* `supabase db reset` den Seed lädt und die App lokal Ballons zeigt.
- [x] **P04 Datenbanktests.** pgTAP unter `supabase/tests/database/`:
  Katalog, `collect_fact` (Belohnung, Idempotenz, 50 m, 30 m, 30 s, Gast,
  Isolation), Rätsel ohne Lösungen, Sprache, Benutzername, Rangliste,
  Redaktion. 3 Dateien, 38 Zusicherungen, lokal gegen Docker grün.
- [x] **P04b Restliche Zusicherungen.** Nr. 10 und 11 in `10_sammeln`, 12 in
  `00_katalog`, 16 in `92_einstellungen`, 17 und 18 in `93_daily`, 19 in
  `94_einreichungen`, 22 in `95_bilanz`. 23 absichtlich kaputte Fassungen der
  Regeln wurden alle rot, am Schema war nichts zu reparieren.
- [x] **P05 Spaltenvertrag.** (Teil echte View-Fixtures: siehe P05b.) Dart-Test, der die Spalten von `public.facts`
  aus der letzten Migration liest und gegen die Schlüssel des Mappers prüft;
  Fixtures aus echten View-Zeilen statt PWA-Handbau.
  *Fertig, wenn* eine fehlende Spalte den Test rot macht.

- [x] **P05b Fixtures aus echten View-Zeilen.** Drei Zeilen aus `public.facts`
  (lokaler Stack, `anon`) in `test/features/facts/data/view_rows/`, der echte
  Mapper dagegen: 7 Tests grün. Kein `--check`-Werkzeug: der Seed vergibt
  Rätsel-IDs per `gen_random_uuid()`, jeder Reset ergäbe andere Fixtures.
  **Fund:** `FactPuzzle` hat kein Feld für `puzzle_id`, `puzzle_version_id`
  und `choice_ids`; der Mapper wirft sie weg. Vorbedingung für P13/P21.

### Server zuerst (E1)

- [x] **P06 Benutzername.** App-Regel = DB-Regel (3–24), Schreiben über
  `set_username` statt `update` auf die View (gefundener Fehler: hätte jede
  Registrierung mit 42501 beendet), Name nach E-Mail-Bestätigung beim ersten
  Login. **Heimatort ausgelagert nach P12b**, weil `set_account_preferences`
  eine Stadt-ID verlangt und die App nur den Namen kennt.
- [x] **P07 Sammeln online, Domäne.** `collection/domain`: `CollectAttempt`
  mit Vorprüfung (30 m, 30 s, 5 s Vorlauf, gültige Koordinaten),
  `CollectOutcome`, acht `CollectFailure`-Fälle, Port; Adapter auf
  `collect_fact`, der 22023 über die Meldungstexte der Migration trennt (ein
  Test liest sie dort nach). Fakt-Nummer als `int`, weil eine Feature-Domäne
  `FactId` aus `facts` nicht importieren darf. Noch nicht verdrahtet: P08.
- [x] **P08 Sammeln online, Oberfläche.** Aufgeteilt:
  - [x] P08a Messzeitpunkt in `DevicePosition` (aus `Position.timestamp`,
    UTC, Teil der Gleichheit, sonst veraltet er beim Stillstehen).
  - [x] P08b Sammelradius 50 m beim Tipp (E2), 50 bis 150 m Vorschau mit
    Restdistanz („Noch 70 m bis zum Einsammeln"), „GPS zu ungenau" über
    30 m, auch für das automatische Sammeln bei 18 m. Zwei neue Texte nach
    Empfehlung in der Ergänzung.
  - [x] P08c Buchung: angemeldet über `CollectFactService` an
    `collect_fact` mit der auslösenden Ortung, abgemeldet nur lokal; lokale
    Liste ist Cache. Münzflug zeigt 50 (Regel `discover`, per Test an die
    Migration gebunden), weil er vor der Antwort läuft. Ablehnung meldet
    `discovery.collect.rejected` ohne Fakt-Kennung. Ob Gäste die Zahl
    sehen: Frage J1 in `fragen.md`.
  - [x] P08d Offline: `collect_fact` nimmt eine Messung nur 30 s an, eine
    Warteschlange über den Neustart wäre nutzlos. Wiederholt wird nach 2, 4
    und 8 s mit derselben Operationskennung, solange die Messung im Fenster
    liegt. `record_offline_collection` für lokal Gesammeltes folgt mit dem
    Abgleich in P09.
- [x] **P09 Merken, Münzen, Fortschritt vom Server.** Aufgeteilt:
  - [x] P09a Münzen, XP, Level: `features/progression` liest
    `wallet_balance` und `progress_totals`, die Karte zeigt sie statt der
    Platzhalter; nach dem Sammeln gilt der Stand aus `collect_fact`. Level
    nach `FACT_LEVELS`/`getLevelInfo` der Quelle. Kontowechsel liest neu.
  - [x] P09b Abgleich der Sammlung (`collectionSyncProvider`, Gast-Funde
    gehen beim Anmelden ins Konto über, Frage J2): Server-Sammlung (`collected_facts`) in
    die lokale Liste, lokal Gesammeltes ohne Server-Eintrag als
    `record_offline_collection` nachtragen (aus P08d). Dabei die lokale
    Liste je Konto trennen (heute ein Schlüssel für das ganze Gerät).
  - [x] P09c Merken. Erledigt am 16.12.2026: Knopf in der Akte, „Gemerkt“ im
    Reisebuch, je Konto, Gast-Liste geht beim Anmelden mit. E-138, Frage J40.
- [x] **P09d PWA-Delta einreihen (E9).** Die Punkte aus
  `pwa-delta-2026-10.md` stehen unten als P26 bis P44, die Fragen als J3
  bis J7 in `fragen.md`.

### PWA-Nachzug (E9), vor P10

Die gebauten Schritte folgen der PWA von vor Oktober. Zuerst kommt der
Kern, den jeder Nutzer in der ersten Minute sieht: Karte, Ballon, Akte.
Jedes Paket liest zuerst die genannten PWA-Commits im Diff (die
Bestandsaufnahme kennt meist nur die Commit-Texte) und misst den heutigen
Stand in `lib/`, bevor es baut.

- [x] **P26 Kamera** (Spezifikation `docs/rebuild/p26-kamera.md`; P26a Werte
  bis P26e erledigt, auch die Beschriftungen. Rest: „Kompass aus“-Knopf mit
  P36, Antippen der Figur holt zurück mit P30). Zoom 17,4 für Start und „zurück zu mir“, Start mit
  Norden oben, Kompass-Knopf schaltet zurück zu mir, Norden oben und
  Mitdrehen (Wahl je Gerät), GPS reißt die Karte nicht nach 12 m zurück.
  Schritte 13, 14. PWA: `7e9be61`, `a93995f`, `168abf0`, `89921fd`,
  `cd5b640`, `b22338b`.
- [x] **P27 Fakten-Karte und Ballon-Tipp** (Spezifikation
  `docs/rebuild/p27-ballon-tipp.md`; P27a bis P27e erledigt
  (P27c am 16.12.2026); Flug zu einem Fakt und in eine Stadt
  löschen den Weg seit P42 und P43). Aufgeteilt: P27a Teaser-Zeile
  wie `screen-map.jsx:5947-5952` (im Radius `map.teaser.here`, sonst Hook,
  sonst `map.teaser.fallback`; Kategorie mit Namen statt Titel), P27b Knopf
  „Einsammeln“/„Weg zeigen“, P27c einklappbare Karte „Nächster Fakt“.
  Ursprünglich: Die Karte „Nächster Fakt“
  klappt zu einem Knopf mit Ballonkopf und Entfernung ein und startet
  eingeklappt; der Tipp auf einen Ballon zeigt Kategorie, Entfernung und
  einen Hook; Knopf „Einsammeln“ unter 50 m, „Weg zeigen“ darüber (bis P41
  nur Luftlinie). Schritte 16, 19, 20. PWA: `7f8bb85`, `f6264f0`,
  `3f95994`, `55b3755`, `70314b3`, `03959e1`, `a18fecf`, `35d734b`.
  Braucht P28 für den Hook.
- [x] **P28 Hook-Feld (DB).** J8 beantwortet: die Faktenpipeline erzeugt
  die Hooks. Erledigt 16.12.2026: Spalte `app.fact_texts.hook` (1 bis 60
  Zeichen), in `public.facts`, App zeigt ihn in der App-Sprache. Der
  Schreibweg der Pipeline ist D3 an Dairen. Gemessen am
  15.12.2026: die PWA liest `factField(pick, 'hook', lang)`
  (`screen-map.jsx:5947`, EN aus `_i18n.en.hook`), aber kein Fakt in Repo
  oder Pipeline hat ein `hook`, also zeigt jeder Ballon den festen Satz
  `map.teaser.fallback`. Eine Spalte ohne Inhalt wäre Vorrat (ADR-002).
  Ursprünglich: `app.fact_texts` hat keinen Hook. Prüfen,
  woher die PWA ihn nimmt; dann Spalte per Migration mit pgTAP, Spalte in
  `public.facts`, Import im Seed. Bis dahin zeigt P27 Kategorie und
  Entfernung ohne Hook.
- [x] **P29 Ankunftsregeln** (erledigt 16.12.2026, Spezifikation
  `docs/rebuild/p29-ankunft.md`; J9 mit P47; die Tempo-Sperre beim Tipp kam mit P36). Fakten öffnen sich nur beim Ankommen: nicht
  beim App-Start, nicht als Kette am selben Fleck, nur wenn sichtbar, ohne
  laufende Jagd und im Schritttempo. Schritt 20. PWA: `68566b7`,
  `d555f66`.
- [x] **P30 Avatar-Verhalten** (erledigt 16.12.2026, Spezifikation
  `docs/rebuild/p30-avatar.md`; am Gerät offen: WebGL unter `Transform.scale`,
  Tipp auf die Figur, ob ein Wischen, das auf der Figur beginnt, die Karte
  noch verschiebt). Gedämpftes Wachsen mit dem Zoom, vor den
  Pins, kein Entfernungsschild, Lichtkegel für die Blickrichtung, Jubel
  beim Sammeln und Antippen, kein zweiter Sky-Fall beim Tabwechsel.
  Schritt 18. PWA: siehe Bestandsaufnahme, Zeile „Avatar auf der Karte“.
- [x] **P31 Spielfigur „Großkopf-Entdecker“** (erledigt 16.12.2026,
  Spezifikation `docs/rebuild/p31-figur.md`; am Gerät offen: Sitz im
  Kasten, Kosten der Umrisslinie, Lesbarkeit der Aufnäher klein). Neues Modell aus
  `tourist-character.js`, Stadt-Aufnäher ab 10 Geschichten. Schritt 18.
  PWA: `8631979`.
- [x] **P31b Figur dreht sich in die Blickrichtung** (erledigt 16.12.2026,
  dieselbe Spezifikation; am Gerät offen: Drehrichtung gegen den Kegel)
  (`setYaw`, PWA `cd5b640`) und `wave` mit dem Fix aus `3c92372`. Nach P31,
  weil beides am neuen Modell hängt.
- [x] **P32 Tab-Leiste und Modi** (erledigt 16.12.2026, Spezifikation
  `docs/rebuild/p32-tabs.md`; Glas-Leiste mit Linse, Überblenden 240 ms,
  erneuter Tipp führt Reisebuch und Spielen an den Anfang, Umschalter nach
  J6 hinter `MapMode.switcherVisible` aus; am Gerät offen: Sättigung im
  Weichzeichner, Überblenden über Karte und WebView auf Android).
  Tabs Karte, Reisebuch, Spielen, Profil;
  Glas-Leiste mit gleitender Linse; Überblenden; aktiver Tab erneut
  antippen führt zur Übersicht. Modus-Umschalter nach J6. Schritt 6.
- [x] **P33 Tutorial neu** (erledigt 16.12.2026, Spezifikation
  `docs/rebuild/p33-tutorial.md`; Spotlight statt Pfeile, Start über
  `mapSettledProvider` nach Sky-Fall plus 600 ms oder 8 s ohne Ortung,
  Neuling über `fact_first_launch_at` für drei Tage, Schritt 3 zeigt nach J6
  auf den Spielen-Tab mit dem alten Text `tour.step7`, J10 mit P47; am Gerät
  offen: Lage des Spots auf Figur und Ballon im echten Kameraflug).
  Vier Schritte mit Spotlight, erst nach dem
  Sky-Fall, nur für Neulinge; Schritt 3 nach J6. Schritt 11. PWA:
  `f1265cf`, `7ec853f`, `35d734b`, `178702c`.
- [x] **P34 Startbildschirm und App-Icon** (erledigt 16.12.2026,
  Spezifikation `docs/rebuild/p34-splash.md`; Symbole beider Plattformen aus
  dem Vektor der PWA, Startbild `#15171A` mit Kachel auf Android und iOS,
  `LaunchVeil` als erster Flutter-Frame ohne Einblenden, Zahlen aus
  `allFactsProvider`, Münze mit „!“, Frage J11; am Gerät offen: Größe der
  Kachel im System-Startbild ab Android 12). Mit „!“ statt F-Pin, Splash ohne
  Blinken, Zahlen aus den Daten. Schritte 3, 7.
- [x] **P34b Startbildschirm-Aufbau wie im Oktober** (erledigt 16.12.2026,
  Abschnitt P34b in `docs/rebuild/p34-splash.md`; Satz, Zitat und Untertitel
  aus den Sprachdateien, Ballons an der Wortmarke, Gast-Knopf mit Hinweis vor
  „Schon ein Konto? Anmelden“, Abstände nach Fensterhöhe; offen: Maße der
  Sprachzeile, an denen E-36/E-38 hängen). Satz `splash.pitch`,
  Gast-Hinweis, Reihenfolge der Knöpfe.
- [x] **P35 Münz- und Level-Blase** (erledigt 16.12.2026, Spezifikation
  `docs/rebuild/p35-muenz-level.md`; „Noch N“ als reine Funktion im Domain,
  XP je Geschichte per Test an die Regel `discover` gebunden, „Dein Weg“ als
  Blatt über der Karte ohne Münzen und Kiosk, Frage J12). Münzen antippen:
  Blase mit „Zum Kiosk“ (Knopf erst mit dem Kiosk, J3); Level antippen:
  „Noch N Geschichten bis …“ und „Alle Level ansehen“ (Level-Pfad als
  Anzeige, J4). Schritt 19.
- [x] **P36 Standort und GPS-Zustände** (erledigt 16.12.2026, Spezifikation
  `docs/rebuild/p36-gps.md`; Systemabfrage nur noch nach der Erklärkarte,
  Pille mit „Standort aus“ zu den Einstellungen, Tempo-Sperre beim Tipp als
  Zeile der Fakten-Karte, Nachtkarte gebacken und hinter dem Theme, GPS und
  Figur halten im Hintergrund an, J13 mit P47; am Gerät offen: Systemdialog,
  Rückweg aus den Einstellungen, Stilwechsel mit Ballons, stehende
  Bildschleife). Erklärkarte vor der
  Systemabfrage, GPS-Status-Pille, gesperrter Sammelknopf mit Grund,
  Nachtkarte im Dark Mode, Avatar und GPS pausieren im Hintergrund.
  Schritte 12, 18, 20.
- [x] **P37 Texte** (Generator liest alle `*-strings*.jsx`, 2514 Texte je
  Sprache; Tests auf die neuen Wortlaute). Ursprünglich: Die 368 neuen oder geänderten Schlüssel DE/EN
  übernehmen (`12f154f`, `7c2daec`, `70314b3`, `c94ef69`, `cc9b223`),
  dabei P20 (i18n-Scan) zuerst, damit fehlende Schlüssel auffallen.
- [x] **P38 Akte** (erledigt 16.12.2026, Spezifikation
  `docs/rebuild/p38-akte.md`; Lage zum Fakt aus `decideFactTap` der Karte
  über den Adapter, Knopf mit Lohn der Regel `discover`, gesperrt mit Grund,
  Buchung geteilt mit der Karte, Vorlesen-Knopf aktiv; Bild wartet auf D4,
  Frage J14). Ehrliche Münzanzeige, mehr/weniger Text, ferne Fakten
  zeigen den ersten Absatz, Bild der Geschichte, Vorlesen-Knopf. Teilen
  per Link erst mit App-Links (eigene Frage, wenn es so weit ist).
  Schritte 21, 23.
- [x] **P39 Audio** (erledigt 16.12.2026, Spezifikation
  `docs/rebuild/p39-audio.md`; Stimme folgt dem gesprochenen Text, beste
  Gerätestimme nach Qualität des Geräts, `en-GB`, Ende beim Verlassen der
  Akte und im Hintergrund, kein Schlüssel im Client nachgeprüft, Befund
  E-88, Fragen J15 und J16; am Gerät offen: gewählte Stimme auf iPhone und
  Pixel, Ende beim Sperren; der Lesemodus beendet beim Verlassen noch
  nicht). Vorlesen in der App-Sprache, deutscher Fakt mit
  deutscher Stimme, beste Gerätestimme. Kein Schlüssel im Client.
  Schritte 25, 26.
- [x] **P40 Anmeldung und Profil** (erledigt 16.12.2026 bis auf den Link aus
  der Passwort-Mail, Spezifikation `docs/rebuild/p40-anmeldung-profil.md`;
  „Neues Passwort“ ist gebaut, erreichbar erst mit Link-Schema und „Vergessen?“
  nach D5, Datenschutz antippbar nach D6). Verständliche Fehler mit
  Timeout,
  Neues-Passwort-Bildschirm (Deep Link), Zurück führt an den Ausgangsort,
  Abmelden löscht kontobezogene Daten am Gerät; Profil mit aufklappbaren
  Bereichen, Tutorial erneut, Rechtliches, Schriftgröße Normal/Groß. Der
  Benutzername bleibt einmalig (Runde 2), das Inline-Ändern der PWA
  kommt nicht. Schritte 4, 9, 10; Konto löschen bleibt P14.
  Aus P37 dazu: die Passwortstärke steht noch fest auf Deutsch
  (`password_strength_meter.dart`), die PWA übersetzt sie über
  `auth.pw.s0` bis `s4`; die Registrierung nutzt noch die alte Einwilligung
  (AGB plus Datenschutz), die PWA hat `signup.consent` mit `{privacy}`, und
  `signup.errAcceptTerms` nennt nur noch den Datenschutz.

### PWA-Nachzug, nach P12

- [x] **P41 „Weg zeigen“ mit Fußweg** (J7). Gebaut am 23.12.2026
  (`docs/rebuild/p41-fussweg.md`): Edge Function `walking-route`, in der App erst die
  Luftlinie, dann der Fußweg. Sichtbar erst, wenn `ORS_API_KEY` hinterlegt und die
  Function eingespielt ist. Der Standort-Satz ist angepasst (J100).
- [x] **P42 Städte-Blatt** am Stadtnamen: „FACT gibt es in N Städten“,
  Antippen fliegt hin. Braucht P11, P12. Erledigt am 16.12.2026
  (`docs/rebuild/p42-p43-staedte.md`); zeigt Städte, sobald die View
  `public.cities` ausgerollt ist. Texte ohne Städte: J19.
- [x] **P43 Stadt-Intro** bei Ankunft in einer Stadt (12 Städte, DE/EN).
  Inhalte ins Bundle, solange `city_texts` sie nicht trägt (nach
  Empfehlung, betrifft nur die Ablage). Erledigt am 16.12.2026, Inhalt aus
  `city-intros.jsx` erzeugt; Herkunft der Bilder: J20.
- [x] **P44a Kiosk und Level-Münzen auf dem Server.** Erledigt am 19.12.2026, nur lokal (`docs/rebuild/p44-kiosk.md`, E-179, E-180, D28, D29).
- [x] **P44b Kiosk in der App.** Erledigt am 19.12.2026: Kauf mit Serverpreis und wiederholbarer Operation, Anziehen, Anprobe in 2D, Gäste mit Bundle-Katalog, Level-Hinweis je Level und Konto, Zugänge aus Profil, Münz-Blase und „Dein Weg“ (`p44-kiosk.md`, E-181 bis E-185, J60, D30).
- [x] **P44c Gekauftes sichtbar machen.** Erledigt am 19.12.2026: 3D-Figur mit `setOutfit` auf Karte und in der Anprobe, Rahmen und Titel im Profil, Titel in der eigenen Ranglistenzeile (`p44-kiosk.md`, E-183, J61, D31).
- [x] **P44d Spur, Funkeln, Einband und Sticker.** Erledigt am 19.12.2026: Spur hinter der Figur hell und dunkel, Funkeln beim Sammeln (still bei „Bewegung reduzieren“), Einband färbt alle Bände, Sticker nach Besitz, Unterzeilen der PWA statt `kiosk.notVisibleYet` (`p44-kiosk.md`, E-188 bis E-190, J62, J63; Spur und Funkeln am Gerät ungeprüft).
- [x] **P67 Kontrast-Reste (E-186, E-190).** Erledigt am 19.12.2026: Rangliste, Leser (jede Stadt, jeder Einband) und alle Seiten ohne volle Kontrastprüfung hell und dunkel darunter, Schrift über `readableInkOn` statt neuer Markenfarben (`p67-kontrast-reste.md`, E-191 bis E-196, J64).

Was in bestehende Pakete einfließt, steht dort: Rätsel-Toleranzen in P13
und P21, Medaillen-Stufen in P23, Daily als Feed in P22 (nach J5),
Spielerkarte mit Geschichten und Titel in P10, Reisebuch-Bereiche in P09c,
Jagd-Feinschliff und Creator bei ihren Schritten nach v1.
- [x] **P68 Kontrastprüfung misst Verläufe** (E-191). Erledigt am 19.12.2026: Text auf einem Verlauf zählt gegen jede Verlaufsfarbe unter seinen Glyphen, Schwellen unverändert; behoben Stadtkugel, Unterzeile der Jagd-Blase und Kopf des Rätsels (`p68-verlaeufe.md`, E-197 bis E-199, J65).
- [x] **P69 Abgelehntes Sammeln sichtbar machen** (App-Teil von P49, E-120). Erledigt am 19.12.2026: jede Ablehnung von `collect_fact` und „schon gesammelt“ bekommt einen Satz als Hinweis über der Seite, Uhr und alte Messung teilen sich einen, Serverregel unverändert (`p69-sammeln-abgelehnt.md`, E-200, E-201, J66).
- [x] **P70 Unabhängige Prüfung des Kiosks** (P44a bis P44d). Weil es um Münzen
  geht: ein Prüfer, der den Code nicht gebaut hat, liest Migration, RPCs und
  App-Seite auf Fehler (doppelt kaufen, negativer Stand, Preisänderung, Gast).
  Was er belegt findet, wird mit Test behoben, SQL nur als Migration.
  Erledigt am 19.12.2026 (`docs/rebuild/p70-kiosk-pruefung.md`): vier Befunde mit Test behoben (E-202 bis E-205), eine Migration mit Sperre, 21 neue pgTAP-Tests.
- [x] **P71 Text für die Löschseite** (Vorarbeit für P14b). Erledigt am 19.12.2026:
  Seitentext Deutsch und Englisch in `docs/store/konto-loeschen.md`, Platzhalter für
  Entwickler, Kontakt und Fristen; online erst nach D2 und dem Löschskript aus J67.

## Nach Dairens Antworten (21.12.2026)

Grundlage: `docs/rebuild/antworten-dairen-2026-12-21.md` (PR #72) und
`docs/rebuild/antworten-janek-2026-12-21.md`. „Deploy to production“ ist aus,
gemergte Migrationen gehen also nicht live. Dairen prüft den ganzen
ausstehenden SQL-Stand, bevor er den Deploy wieder einschaltet.

- [x] **P72 Datenschutz-Link mit `url_launcher`** (D6). Erledigt am 21.12.2026 (`docs/rebuild/p72-datenschutz-link.md`): `url_launcher 6.3.3` gepinnt, Link in Registrierung und Profil, ohne Browser eine Meldung mit der Adresse, Regel 28.
- [x] **P73 „Konto löschen“ nicht als betriebsbereit zeigen** (Dairen, D10). Erledigt am 21.12.2026 (`docs/rebuild/p73-loeschen-ehrlich.md`): Eintrag bleibt, erklärt das Löschen per E-Mail mit vorbereiteter Mail, kein Server-Aufruf; ein Schalter `inAppAccountDeletionLive` holt P14 zurück; Texte vorläufig, J72.
- [x] **P91 Einspielbarer Datenbank-Stand** (vor P74). Dairen spielt alle
  wartenden Dateien in einem Schritt ein, die Integration nimmt alle der Reihe
  nach. Deshalb im Repository umbauen, solange nichts davon live war:
  `20261216120000_delete_account.sql` und `20261216130000_puzzle_hints.sql` so,
  dass der Löschweg aus P14 nicht live geht (Rolle `fact_eraser`,
  `private.delete_my_account`; pgTAP `60_konto_loeschen` anpassen). Im selben PR:
  Lösungsmarker (P76), Sprachregel als eine testbare Regel statt Trigger plus
  Funktion (PR #72, Pflicht bleibt, J75), Rätsel-Belohnung mit Hinweisen 10/7/4,
  nie unter 1, Hinweise ohne Münzpreis (J30). `supabase db reset` und
  `test db` lokal. Dairen prüft vor dem Deploy.
  Erledigt am 22.12.2026 (`docs/rebuild/p91-einspielbarer-stand.md`): Lösch-Migration leer, Hinweise ohne Löschteil,
  Sprachregel in `validate_fact`/`validate_puzzle` über `private.app_languages()`, Lohn nach Hinweisen in der neuen
  Datei `20261222090000_puzzle_reward_hints.sql`; pgTAP 753 grün, Teststadt 61 von 61. E-210 bis E-213, D32, J78.
- [x] **P92 Fakten archivieren.** Erledigt am 22.12.2026 (`docs/rebuild/p92-archivieren.md`): `archive_fact` nur für die Redaktion, Daily filtert archivierte Fakten, Stadtfortschritt und `get_my_archived_facts` für Sammler (J74, J79); pgTAP `91_archivieren`, E-214 bis E-218.
- [x] **P93 Redaktionsverträge.** Erledigt am 22.12.2026 (`docs/rebuild/p93-redaktionsvertraege.md`): Hook, externe Kennung, Hinweise und Übersetzung bei der Freigabe über die Entwurfsbefehle, Sprachen aus `app_languages()`, ohne service_role; pgTAP `89_redaktionsvertraege`, E-219 bis E-223, D33, wartet auf Dairens Ja.
- [x] **P94 Teilen als Link** (J49). Erledigt am 22.12.2026 (`docs/rebuild/p94-teilen.md`): `share_plus 13.3.1` gepinnt hinter `LinkSharer`, Regel 29, Akte und Tagesgeschichte teilen `www.fact-guide.com/fact/<id>` und `/daily/<id>`, auch Gäste; E-224, E-225, Website offen als J80.
- [x] **P95 Stadtbilder mit der App** (J20). Die 16 Bilder verkleinert als
  Assets, Bildnachweis bleibt, kein Abruf bei Wikimedia mehr.
  Erledigt am 22.12.2026 (`docs/rebuild/p95-stadtbilder.md`): 2,9 MB in `assets/city/`, drei Bilder durch gemeinfreie ersetzt, voller Nachweis auf Tipp und unter Rechtliches, CC BY-SA wird nicht eingefärbt, Schriften und three.js auf der Lizenzseite; E-239 behoben, E-265 bis E-268, Wortlaut J89, Motiv J90.
- [x] **P96 Archivierte Fakten im Reisebuch** (J79, E-216, E-218). Erledigt am 22.12.2026 (`docs/rebuild/p96-archivierte-im-reisebuch.md`): `get_my_archived_facts()` über das Fakten-Repository, nur Reisebuch und Akte, ohne Funktion am Server (`PGRST202`) alles wie vorher; Hinweis in der Akte vorläufig (J79), E-226, E-227.
- [x] **P74 Passwort-Rücksprung in die App** (D5). Setzt P81 voraus (Kennung `com.factguide.app`), daher P81 im selben Zug. `com.factguide.app://passwort-neu`
  in Android-Manifest und iOS-Info.plist, Empfang in der App, Seite „neues
  Passwort“. Tests. Die Redirect-URL in Supabase trägt Dairen ein.
  Erledigt am 22.12.2026 (`docs/rebuild/p74-p81-kennung-und-ruecksprung.md`): „Vergessen?“ zurück, Link über `detectSessionInUriPredicate` selbst eingelöst, Fehlschlag mit Meldung auf der Anmeldung, fremde Tokens abgewiesen; E-229 bis E-231, Gerätetest mit echter Mail offen (Dairen, Must 5).
- [x] **P75 `pruefen.sh` in der Wegwerf-CI** (D12). Erledigt am 22.12.2026: Gate 5d im Job `schema`, Zielsperre `ziel.sh` mit Test, nie gegen das Live-Projekt (`docs/rebuild/p45-teststadt.md`, Abschnitt 6).
- [x] **P76 Lösungen raus aus den Rätseltexten** (D9, E-101). Erledigt am 22.12.2026 mit P91. Seed bereinigen,
  `validate_puzzle` weist bekannte Lösungsmarker ab. Migration mit pgTAP.
- [x] **P77 Messalter statt Geräteuhr beim Sammeln** (D13, P49). Erledigt am 22.12.2026: Android liefert keine monotone Fixzeit, also bleibt `p_measured_at`; unplausibles Alter heißt einmal neu messen, nie senden (`p77-messalter.md`, E-234 bis E-237).
- [x] **P78 entfällt** (J75, 21.12.2026): keine Ausnahme „nur Deutsch“, jeder Fakt in jeder Sprache der App.
- [x] **P79 Konto löschen in der App** (D10, J346). Gebaut und lokal geprüft, unabhängig gegengelesen,
  `p79-vorschlag-konto-loeschen.md` samt Einspielen und Rückweg. Die Person gibt ihr Passwort ein und wählt, ob
  auch ihre veröffentlichten Geschichten gehen. Bis der Server „bereit“ sagt, zeigt die App weiter den
  Weg per E-Mail. **Live seit 25.12.2026** samt Function und stündlichem Nachlauf, der erste Lauf war
  fehlerfrei. Der ganze Weg lief am Emulator gegen eine lokale Datenbank (P153). **Offen:** live ein echtes Testkonto löschen (Janek legt es an), Schalter der Audit-Logs.

## Go-live in den Stores (Janek, 21.12.2026)

Plan, Quellen und Zeitplan: `docs/store/go-live.md`. Alles, was die Stores
verlangen, wird hier vorbereitet; Konten und Signaturschlüssel liegen bei Janek
und Dairen und nie im Repository. Reihenfolge nach Vorlaufzeit.

- [x] **P80 Go-live-Plan.** Erledigt am 21.12.2026: `docs/store/go-live.md`
  aus zwei Prüfungen der Store-Regeln; Entscheidungen J69 bis J71.
- [x] **P89 Rechtstexte und Webseiten.** Entwürfe für Datenschutzerklärung,
  Nutzungsbedingungen (mit Regeln für eingereichte Geschichten und
  Benutzernamen), Impressum, Support-Seite und Löschseite, abgeleitet aus dem
  tatsächlichen Datenfluss der App (Supabase EU, Standort beim Sammeln,
  OpenFreeMap, Sprachausgabe auf dem Gerät). Deutsch und Englisch. Rechtliche
  Prüfung durch Janek. Wo die Seiten auf der bestehenden Website liegen, fragt
  das Paket bei Janek ab, bevor es Adressen in die App schreibt.
  Erledigt am 22.12.2026: Entwürfe in `docs/legal/` liegen zur rechtlichen
  Prüfung bei Janek bereit (offene Punkte in `docs/legal/README.md`, Adressen
  J81, Funde E-238 bis E-241).
- [x] **P90 Mindestalter 16** (J69). Bei der Registrierung bestätigt man, mindestens
  16 zu sein; Texte Deutsch und Englisch, Nutzungsbedingungen und Store-Angaben
  passend. Tests. Erledigt am 22.12.2026: eigenes Kästchen unter der Datenschutz-Zustimmung, ohne Haken kein Konto (auch für Gäste beim Wechsel), nichts geht an den Server (D34, J82, E-242).
- [x] **P84 Melden und Blockieren** (Pflicht in beiden Stores). Melden an
  Geschichte und Spielerkarte, Nutzer blockieren, Filter für Benutzernamen.
  Serverteil als Migration in Dairens Schema mit pgTAP, zur Prüfung durch
  Dairen; App-Teil mit Tests. Neue Tabelle für Meldungen ist ein Schema-Vertrag:
  Entwurf bauen, in `fragen.md` als D-Frage zur Freigabe.
  Erledigt am 22.12.2026: Migration `20261222120000_report_block.sql` mit 82 pgTAP-Prüfungen, Melden und Blockieren in Akte und Spielerkarte, Namensfilter beim Registrieren; Freigabe D35, Texte J83, eine Liste zum Aufheben von Blocks fehlt noch (E-245).
- [x] **P83 Pflichtangaben in der App.** Impressum einblenden, Support-Kontakt,
  Lizenzseite, Kartennachweis OpenStreetMap und OpenFreeMap sichtbar auf der
  Karte. Tests.
  Erledigt am 22.12.2026: Impressum in der App, Hilfe als Mail mit Version, Lizenzseite, Version, Kartennachweis auf der Karte, Standort-Satz richtiggestellt; keine Website-Adresse (J81), Anschrift Platzhalter (E-238, E-247 bis E-250, J84, `docs/rebuild/p83-pflichtangaben.md`).
- [x] **P82 Release-Builds vorbereiten.** Android: Signatur über nicht
  eingecheckte `key.properties` (Vorlage `key.properties.example`, Eintrag in
  `.gitignore`), AAB, Probe-Build mit Wegwerfschlüssel, 16-KB-Prüfung der
  nativen Bibliotheken. iOS: `PrivacyInfo.xcprivacy`,
  `ITSAppUsesNonExemptEncryption = false`, Standort-Text Deutsch und Englisch
  über `InfoPlist.strings`, `knownRegions` mit `de`, nur iPhone
  (`TARGETED_DEVICE_FAMILY = "1"`, Empfehlung). Kein echter Schlüssel im Repo.
  Erledigt am 22.12.2026: Signatur aus `key.properties`, AAB ohne Datei gesperrt, Probe mit Wegwerfschlüssel, 16 KB an allen 64-Bit-Bibliotheken bestanden, iOS-Manifest, Standort-Text DE/EN, nur iPhone; offen `libapp.so` und cmdline-tools (`docs/store/release-builds.md`, E-251 bis E-255).
- [x] **P81 App-Kennung `com.factguide.app`** (J71, entschieden 22.12.2026). Android
  `applicationId`, iOS Bundle ID und Deep-Link-Schema vereinheitlichen, Passwort-
  Rücksprung `com.factguide.app://passwort-neu`. Vor dem ersten Upload.
  Erledigt am 22.12.2026 mit P74: `applicationId`, `namespace`, Kotlin-Paket, Bundle ID von Runner und RunnerTests, Schema; Debug-APK trägt `com.factguide.app`; E-228.
- [x] **P86 Store-Einträge.** Titel, Kurz- und Langtext Deutsch und Englisch;
  Antworten für Datensicherheit (Google), App Privacy (Apple), Altersfreigabe
  und Zielgruppe ab 16, abgeleitet aus dem Code. In `docs/store/`.
  Erledigt am 22.12.2026 als Entwürfe für Janek: `docs/store/eintrag-google-play.md` und `eintrag-app-store.md`, Zeichen per Skript gezählt, 30 Stellen `[PRÜFEN]`; Freigabe J85, Abweichungen E-256 bis E-258.
- [x] **P85 Prüferpaket.** Prüfnotizen Deutsch und Englisch, Ablauf für das
  Prüferkonto (was darin gesammelt, gekauft und eingereicht sein muss),
  Drehbuch für das Video vom Sammeln, Leitfaden für die Tester. In `docs/store/`.
  Erledigt am 22.12.2026: `docs/store/prueferpaket.md` (fern von München geht kein Sammeln, kein Rätsel, keine Schnitzeljagd, kein Zugang an der Prüfung vorbei; Konto legt Janek nach T0 durch echtes Spielen an), E-257 im iOS-Manifest und E-256 in Datenschutz und Löschseiten behoben, neu E-259.
- [x] **P97 Melden im Leser des Reisebuchs** (E-259). „Geschichte melden“ und
  bei Nutzer-Geschichten „Verfasser blockieren“ auch im Leser, nicht nur in
  der Akte direkt nach dem Sammeln. Ob die Rätsel eines gesammelten Fakts dort
  ebenfalls erreichbar sein sollen, ist eine Frage an Janek.
  Erledigt am 22.12.2026: dieselben P84-Knöpfe unter jeder Seite des Lesers (`readerStoryModerationActions`), nicht an archivierten Fakten, nach einem Block fällt die Geschichte aus dem Reisebuch; Rätsel als J86, neu E-260.
- [x] **P87 Screenshots** für beide Stores, Deutsch und Englisch, möglichst
  automatisch aus Golden- oder Integrationstests erzeugt.
  Erledigt am 22.12.2026 (`docs/rebuild/p87-screenshots.md`): `dart run tool/store_screenshots.dart` nimmt acht Bildschirme der echten App am Emulator auf, dazu die Feature-Grafik; der Satz für Google Play liegt in `docs/store/screenshots/`, der für Apple entsteht mit demselben Befehl und ist ein Platzhalter bis zum ersten iOS-Build. Nach T0 neu aufnehmen. E-269 behoben, E-270 bis E-272 offen, Text auf den Bildern J91, Stadtkarte München J92.
- [x] **P98 Blocks aufheben und Bewegung reduzieren** (E-245, E-271). Liste der
  blockierten Personen im Profil mit „Aufheben“; nahe Ballons stehen still, wenn
  jemand Bewegungen am Gerät reduziert hat.
  Erledigt am 22.12.2026 (`docs/rebuild/p98-blocks-aufheben.md`): Seite `/profile/blocked` auf `get_my_blocks` und `unblock_user`, danach lädt neu, was ausgeblendet war; „Bewegung reduzieren“ wirkt jetzt auch auf dem iPhone (E-273). Behoben dazu E-274, offen E-275 bis E-277, Texte J93. Nicht gegen einen echten Server und nicht am Gerät geprüft.
- [x] **P99 Ort einer eigenen Geschichte auf der Karte wählen** (J84, Janek:
  „sehr wichtig“). Der eigene Standort ist voreingestellt, daneben „Anderen Ort
  wählen“. Auch ohne Standortzugriff, auch fern jeder FACT-Stadt.
  Erledigt am 22.12.2026 (`docs/rebuild/p99-ort-waehlen.md`): Kartenseite mit fester Nadel, Tasten statt Ziehen möglich, der Ort liegt im Entwurf und geht unverändert mit, Standort-Satz, iOS-Text, Rechts- und Store-Entwürfe angepasst. Keine Migration: Freigeben lässt sich eine Geschichte ohne Stadt erst nach D36. E-278 bis E-281.
- [x] **P100 Store-Bilder mit Text** (J91). Erledigt am 23.12.2026
  (`docs/rebuild/p100-store-bilder.md`): helle Reihe für die Stores, dunkle in
  Reserve, Deutsch und Englisch, Google Play und App Store, Handys in echten Maßen.
  Ein Befehl baut alle 40 Bilder; sie liegen außerhalb des Repos, bis J98 geklärt
  ist. Vor dem Einreichen bei Apple: vier Aufnahmen vom iPhone einsetzen.
- [x] **P101 Kleinteile aus J78, J86 und J92.** Erledigt am 23.12.2026
  (`docs/rebuild/p101-kleinteile.md`, E-300 bis E-304): „Tipp anzeigen“ mit dem Satz
  zur Belohnung, ein gesammelter Ballon öffnet vor Ort gleich die Akte, Karte 1 zu
  München ohne die Firmen. E-277 behoben, E-276 bleibt offen.
- [x] **P103 Blockierte Geschichten und Sprachen von Einreichungen** (E-275, D33).
  Erledigt am 22.12.2026 (`docs/rebuild/p103-blocks-und-sprachen.md`): zwei
  Lesewege fragen jetzt den Block ab, eine fremde Sprache wird schon beim Speichern
  mit `22023` abgelehnt. Die versionierten Hinweisabzüge (D32) aus
  Dairens PR #97 sind mit P110 übernommen.
- [x] **P107 Creator neu** (Janek, 22.12.2026; ersetzt die Oberfläche aus P66 und
  P99). Zwölf Entscheidungen aus zwei Fragerunden, Entwurf A „Der Ballon trägt“:
  Adresse eintippen und die Karte springt hin, schreiben, Titel und Ballon wählen,
  Vorschau; danach langer Druck auf die Karte, blasser eigener Ballon bis zur
  Freigabe, Rückfrage mit „Überarbeiten“. Vor P100 dran.
  **Teil 1 erledigt am 22.12.2026** (`docs/rebuild/p107-ort-suche.md`, E-285 bis
  E-293): von der Adresssuche bis zum Abschicken. **Teil 2 erledigt am
  22.12.2026** (Abschnitt 8, E-294 bis E-296): langer Druck, blasser Ballon auf der
  Hauptkarte, eigene Geschichte lesen, „Überarbeiten“, „Meine Geschichten“ neu.
  Das meiste davon braucht P108, live seit 23.12.2026.
- [x] **P110 Eigene Einreichungen aufräumen** (E-294, E-295). Erledigt am 23.12.2026
  (`docs/rebuild/p110-eigene-einreichungen.md`): je zurückgegebene Geschichte nur eine
  neue Fassung, „Neuere Fassung ansehen“ statt „Überarbeiten“, nicht Abgeschicktes
  lässt sich weiterschreiben oder löschen. Dazu Dairens D32 aus PR #97 übernommen und
  E-297 behoben.
- [x] **P108 Server-Teil zum Creator.** Erledigt am 22.12.2026
  (`docs/rebuild/p108-creator-server.md`): Redaktion ergänzt Kategorie, Stadt und
  Quelle und verbessert die Form, freiwilliger Name, 50 Münzen nach der Freigabe,
  außer man gibt die eigene Geschichte frei, `is_mine` (Server-Teil von P104),
  abgelehnte Geschichten überarbeiten. Live seit 23.12.2026.
- [x] **P109 Adresssuche mit festem Dienst.** Gebaut am 23.12.2026 mit P41: Edge
  Function `place-search`, eingeschaltet mit `--dart-define=PLACE_SEARCH=ors`. Bis
  dahin bleibt Photon von komoot, das nur für gelegentliche Suchen gedacht ist.
  Vor dem Start: HeiGIT fragen (J101), zehn Suchen vergleichen, umschalten (J103).
- [x] **P111 Name an der eigenen Geschichte, Münzen nach der Freigabe** (P108, E-283).
  Erledigt am 23.12.2026 (`docs/rebuild/p111-name-und-muenzen.md`): Schalter „Mit meinem
  Namen“, ab Werk aus, nach der Freigabe jederzeit änderbar, „Erzählt von …“ an der
  Geschichte, Betrag vom Server. Rechtstexte in beiden Sprachen angepasst.
- [x] **P119 Vergleich mit dem Prototyp** (Janek, 23.12.2026). Erledigt am 23.12.2026
  (`docs/rebuild/p119-vergleich-prototyp.md`, 56 Bildpaare). Der Grundstil stimmt, fünf
  Stellen sind deutlich anders, weil Teile der App auf dem Stand vom Juli blieben.
- [x] **P123 App an den Prototyp angeglichen** (Funde aus P119, E-348 bis E-350). Erledigt am
  23.12.2026, drei Teile: `p123a-reisebuch.md`, `p123b-profil-und-anmeldung.md`,
  `p123c-spielen-und-karte.md`. Am Gerät noch anzusehen: Höhe der Figur auf der Karte,
  die neuen Bewegungen, „№“ auf den Buchrücken. Offen: J132 bis J135.
- [x] **P120 Überall „Coins“ und die letzten Umbrüche** (J113, J124, E-339, E-341, E-346,
  E-347). Erledigt am 23.12.2026 (`docs/rebuild/p120-coins-und-umbrueche.md`). Offen:
  E-348 bis E-350.
- [x] **P122 München und die Kategorien für die Live-Datenbank, Weg der Fakten geprobt.**
  Erledigt am 23.12.2026 (`docs/rebuild/p122-stammdaten-und-faktenweg.md`): Migration
  `20261223110000_base_data.sql`, Werkzeug `tool/import_pipeline_facts.dart`. Lokal liefen
  alle 50 fertigen Münchner Fakten und 77 Rätsel bis in die Lesesicht. Offen: J126, J128,
  J129, D38, D39.
- [x] **P121 Großer Abschlusstest** (Janek, 23.12.2026). Alle sechs Tester
  sind durch (Gesamtnoten 3, 3, 4, 3, 2 und 3, für die Redaktion eine 6, siehe P141, und für die
  Reife zum Einreichen eine 5). Kein Tester sah einen Absturz, der Spaß bekam überall eine 2. Die 4 kommt von großer Schrift und Vorlesehilfe. Die
  Funde aller sechs sind behoben. Der Nachtest ging
  33 Abläufe durch: 24 in Ordnung, 2 teilweise, 5 nicht, 2 hier nicht prüfbar. E-721 bis E-724
  sind behoben und am Emulator bestätigt. Gesamtnote jetzt 2 bis 3, für die Stores weiter 5.
  Offen bleiben die Website (J80, J81), das Löschen in der App (P79), Tablets (J218) und das
  echte Handy (E-727, E-735, E-736). Die Anleitung für das echte Handy: `docs/operations/handytest.md`. Auftrag war: Mehrere Tester
  mit verschiedenen Rollen gehen am Emulator alles durch, geben Noten und nennen, woran sie
  hängen bleiben und was technisch fehlt. Schwere Funde gleich beheben und nachtesten.
  Danach eine Anleitung für den Test auf dem echten Handy. Was an Dairen hängt (Mailversand,
  Löschen des Kontos, Fußweg und Adresssuche), folgt in einer kurzen zweiten Runde.
- [x] **P132 Goldene Ränder in der Fußgängerzone** (E-548, Janek, 23.12.2026).
  Fußgängerstraßen und Plätze haben jetzt denselben Rand wie Straßen, kleine Fußwege sind
  schmal und ohne Rand, Zufahrten bleiben weg. Am echten Gerät noch anzusehen.
- [ ] **P133 Einrichten, Frage für Frage** (E11). **Skizze von Janek freigegeben am
  24.12.2026** (https://claude.ai/artifact/CpvcFqfUN8c24dzHitU9vR, nur für Janek sichtbar,
  Variante „Karte“). Plan: `p133-einrichten.md`, alles Weitere steht dort.
  - Neu seit dem 24.12.: Beim Planen verschwinden Stadt, Coins und Tab-Leiste, der Umschalter
    rückt nach oben, das Blatt wird niedriger. Auf kleinen Handys war zu wenig Karte zu sehen.
  - Pakete in dieser Reihenfolge: S1 Planer mit Highlights und S2 Blatt (nebeneinander),
    S3 Rundgang, S4 Schnitzeljagd, S5 schnelle Rallye, S6 Selbst planen (als R14), S7 QR-Code
    (nach R12), S8 Highlight-Feld (nach Dairen).
  - **S1 und S2 sind gebaut** (24.12.2026). Janek hat die Highlights am
    24.12.2026 bestätigt (J261, E13), 193 Orte in zwölf
    Städten. 72 davon sind nach seiner Regel ergänzt und in `highlights-vorschlag.md` markiert.
  - **S3 ist gebaut** (24.12.2026, hinter `walking-tour`) und am Emulator angesehen. **Vor S4 geht
    Janek den Rundgang am Handy durch.**
  - Offen: J260 (nur S6), D66 (nur S8), D90 (nur 120 Minuten am Server in S5).
- [x] **P134 Geschichte des Tages als Kreis** (E12). Plan: `p134-tageskreis.md`. Fester goldener
  Kreis rechts unten, der Ballon mit seinen Regeln ist weg. Am Gerät noch ansehen.
- [x] **P142 Echter Fußweg im Rundgang** (Janek, 24.12.2026), `p142-rundgang-fussweg.md`. Gebaut,
  der Lauf mit dem echten Dienst wartet auf den richtigen Schlüssel. Beim Ziehen am Regler bleibt
  die Schätzung aus der Luftlinie; steht der Vorschlag, holt die App einmal den Weg über alle Stopps,
  samt Start und Rückweg (J161 = b). Ohne Dienst bleibt die Schätzung.
- [?] **P135 Rundgang zum Hören** (Janek, 23.12.2026), nach dem Start. Die Fakten sind zum
  Lesen gebaut, vorgelesen dauern sie 30 bis 40 Sekunden. Zum Hören bräuchte ein Platz
  einen eigenen, langen Text von etwa fünf Minuten, wie eine Podcast-Folge. Vorher zu
  klären: wer diese Texte schreibt und prüft, was sie kosten, und dass der Ton heute beim
  Sperren des Bildschirms endet (J15).
- [x] **P140 Symbole statt Emojis** (E11). **Fassung D von Janek freigegeben am 24.12.2026**: alles selbst
  gezeichnet, hell und leicht, Fingerabdruck bei „Dunkel & Kriminell“. **Alle vier Teile fertig**, Anleitung in
  `p140-symbole.md`. Store-Bilder neu erzeugt (E-822). Offen: einmal am Handy ansehen. 224 Stellen zeigen ein Emoji als Symbol, auf dem
  iPhone sehen sie anders aus als auf Android, und im Ballon sind sie nur 10 Punkte groß.
  Gebaut wird in vier Teilen: Kategorien und Karte, Rätsel und Jagd, Reisebuch und Profil,
  Rundgang und Rallye.
- [x] **P145 Test am Emulator**: Symbole, Tablets und verabredete Rallye angesehen am 24.12.2026.
  Alle Funde behoben bis auf E-875 (Mausrad über der Figur, braucht ein Gerät) und E-908 (J325).
- [x] **P146 Rallye und Tastatur am Emulator** (25.12.2026): Planer, eigene Fragen, Leiten und Finale
  durchgespielt, 21 Funde behoben, dazu das Mausrad (E-875). Kleinfunde danach behoben (E-954 auf Android, E-957, E-958,
  J338, J339). Offen: E-954 auf dem iPhone, E-955, E-956, E-959, D122.
  Ungeprüft: echtes Handy, iOS und die Rallye gegen einen echten Server.
- [x] **P143 Tablets** (J218, E-682, E-727, E-728), `p143-tablets.md`. Janek, 24.12.2026: nicht
  ausschließen, sondern anpassen. Größere Schrift, Seiten als Spalte, Karte unten quer neben der Figur,
  Drehen ohne Verlust. Offen: ein echtes Tablet vor dem Start (Liste dort), iPad-Fassung (J300),
  Tablet-Bilder für Google Play (J302).
- [x] **P144 Ein Name je Sache, Level im Kiosk** (J129, J184, J203). „Geografie & Natur“, „Kurioses“,
  leicht, mittel, schwer. Goldene Spur und Goldschnitt ab Level 5, „Lebende Legende“ ab 6
  (`20261223118000_kiosk_levels.sql`).
- [x] **P141 Seite für die Redaktion** (Fund von Tester 5), `p141-redaktion.md`. In der App unter
  `/editorial`, Eintrag im Profil nur mit Rolle: lesen, zurückgeben oder nehmen, Ballon, zweite
  Sprache, letzter Blick, zehn Sekunden Rückgängig. Offen: endgültiges Nein (D93), gemeldete
  Geschichten ansehen, erschienene herunternehmen, ein Durchlauf am Handy.
- [ ] **P124 bis P131 Alles, was der Prototyp noch voraus hat** (Janek, 23.12.2026).
  Regeln für diese Pakete:
  - Ablauf je Teil: Prototyp ausprobieren und Logikfehler suchen, Plan kritisch
    durchfragen, in kleinen Paketen testgetrieben bauen, am Ende gegenlesen. Grundlage
    sind die Skills von Matt Pocock (domain-modeling, codebase-design, grilling, tdd).
  - Jeder Teil hat einen Schalter und ist im Store-Stand aus, bis Janek ihn einschaltet.
  - Migrationen dafür kommen **nicht** nach `main`, solange Dairen sie nicht abgenommen
    hat, weil `main` live geht. Sie liegen als eigener PR-Entwurf je Teil bei ihm.
  - Neue Pakete, laufende Kosten und neue personenbezogene Daten gehen vorher an Janek.
- [x] **P124 Schalter für neue Teile.** `lib/app/new_features/new_features.dart`, beim Bauen
  mit `--dart-define=NEW_FEATURES=…`, ab Werk alles aus.
- [ ] **P125 Rundgang** (Schritte 41 bis 44). Plan `nv1-rundgang.md`, Fälle und Tests
  `nv1-rundgang-faelle.md`. RG1 bis RG8 fertig, hinter dem Schalter. RG9 wartet auf J161,
  RG10 und RG11 liegen als Entwurf bei Dairen (PR 127, nie selbst mergen; D40, D41, D66).
- [ ] **P126 Rallye und Spielen mit Freunden** (Schritt 40). Plan `nv1-rallye.md`, Fälle und
  Tests `nv1-rallye-faelle.md`. R1 bis R7 fertig, hinter dem Schalter, im Probebetrieb
  ohne Server spielbar (Plan, 6.8). R8, R10 und der Server-Teil von R11 liegen als
  Entwurf bei Dairen (PR 121, nie selbst mergen; D42 bis D45, D51, D55 bis D57). Vor dem
  Einschalten: E-463 lösen, stündliches Aufräumen, Gastkonten (R9). Stufe 2: R13 fertig (Pläne und
  ihre Prüfungen, ohne Bildschirme). **Skizze freigegeben (Janek, 24.12.2026)**,
  Regeln in J240 bis J246. R16 (Einladen, Teams, Start) fertig, im Probebetrieb spielbar. R17 (unterwegs leiten)
  und R18 (Finale) fertig, R14 (Planer) und R15 (eigene Fragen,
  „Tour speichern“) fertig. R14, R15, R17 und R18 hat noch niemand auf einem Gerät gesehen.
- [ ] **P127 Fotos im Creator, Bildrätsel** (D23, J58, J128). Plan `nv1-fotos.md`, Fälle
  `nv1-fotos-faelle.md`. F4 bis F8, F11 (Foto in der Redaktion) und F14 (Foto in der Geschichte, melden) fertig, hinter dem
  Schalter. Vor dem Einschalten: F13 (Texte). Server als Entwurf bei Dairen (PR 124 und
  125, nie selbst mergen; D46, D47, D59 bis D62).
- [x] **P128 Damals/Heute** (Schritt 24, J50, D4). F1 bis F3 fertig, Bilder liefert erst D47.
  **Bilder der Redaktion (D47)** seit 25.12.2026 gebaut: Migration `20261223119500`, Function
  `editor-pictures`, Werkzeug zum Importieren, Nachweis und Bildbeschreibung in beiden Sprachen
  (`p128-bilder-der-redaktion.md`, Anleitung `docs/operations/bilder-importieren.md`). Migration und
  Bildspeicher sind live, die Function wartet auf Janeks Ja.
- [ ] **P129 Kommentare und Herzen** (Schritt 23). Plan `nv1-kommentare-und-guide.md`, Fälle
  `nv1-kommentare-faelle.md`. a bis f fertig: Der Datenbankvorschlag liegt als Entwurf bei Dairen (PR 119, nie selbst
  mergen). Offen: g (Rechtstexte), Server: D48, D53, D54.
- [ ] **P130 Ortsfragen an eine KI** (E-83). Derselbe Plan. a und b fertig, c kostet Geld und
  braucht Janeks Ja (J155). d liegt als Entwurf bei Dairen (PR 126, nie selbst mergen; D49, D63, D64).
- [x] **P131 Restliste** (`nv1-restliste.md`), gehört zu Version 1. Fertig bis auf c (Quellen
  antippen, D48) und g. Wer P125 bis P130 abschließt, lässt einmal
  `dart run tool/compare_prototype_keys.dart --source <Pfad>` laufen: Es nennt Texte des Prototyps, die der
  App fehlen, und Ausnahmen, die niemand mehr braucht.
- [x] **P117 Konto, Funkloch, Zurück-Taste** (E-330, E-331, E-336, E-338, J111, J112,
  J115, J116). Erledigt am 23.12.2026 (`docs/rebuild/p117-konto-und-funkloch.md`). Die
  Mailvorlagen gelten erst, wenn Dairen sie einträgt. Offen: E-339 bis E-341, J119 bis J122.
- [x] **P118 Creator, Reisebuch, Kleinkram** (E-332 bis E-335, E-337, E-248, E-345,
  J118). Erledigt am 23.12.2026 (`docs/rebuild/p118-creator-und-reisebuch.md`). Am Gerät
  noch anzusehen: der Knopf ⓘ auf beiden Karten. Offen: E-346, E-347, J123.
- [x] **P153 Die Store-Fassung am Emulator durchgespielt.** Erledigt am 25.12.2026: als Gast und mit
  Konto, gegen eine lokale Supabase. **Konto löschen** hielt in allen geprüften Fällen, auch bei
  Netzausfall und ausgefallenem Dateispeicher; Adresse, Name, Login und Dateien waren danach weg. Behoben:
  E-1010 bis E-1013, E-1016. Offen: E-1014, E-1015. Nicht geprüft: iPhone, echtes Handy, Mail-Links in der App.
- [x] **P115 Die echte App am Emulator durchgespielt.** Erledigt am 23.12.2026
  (`docs/rebuild/p115-durchlauf-emulator.md`): mit echten Konten gegen eine lokale
  Supabase, kein Absturz, fünf Fehler behoben (E-325 bis E-329), acht neue notiert.
- [x] **P116 Kleine offene Funde** (E-276, E-278, E-279, E-313, E-250). Erledigt am
  23.12.2026 (`docs/rebuild/p116-kleine-funde.md`): Karte springt bei „Bewegung
  reduzieren“, Abschicken wartet auf die Städteliste, gesperrter Name auch auf der
  eigenen Seite weg. Offen: E-345, J117, J118.
- [x] **P114 Fakten ohne Seitensprung laden** (E-322, J109). Erledigt am 23.12.2026
  (`docs/rebuild/p113-echter-server.md`, Abschnitt P114). Statt „überspringe 8000“ fragt
  die App nach allem hinter der letzten Kennung. Mit 10.010 Fakten gemessen: langsamste
  Seite 0,7 statt über 3 Sekunden. Offen: E-323 (D37), E-324 (J110).
- [x] **P113 Der App-Code gegen einen echten Server.** Erledigt am 23.12.2026
  (`docs/rebuild/p113-echter-server.md`): 61 Abläufe mit echten Adaptern gegen die lokale
  Supabase, als Gate 5e auch auf GitHub. Zwei Fehler behoben (E-320, E-321).
- [x] **P112 Abschicken nach verlorener Verbindung, Feinschliff** (E-315 bis E-317).
  Erledigt am 23.12.2026 (`docs/rebuild/p111-name-und-muenzen.md`, Abschnitt 9): Listen
  nach jedem Fehlschlag neu, Rückmeldung der Redaktion vor dem erneuten Einreichen,
  geänderter Text lässt sich kopieren, Dialoge in den Farben von FACT.
- [x] **P104 Eigene Geschichten erkennen** (E-260). Erledigt am 23.12.2026, zusammen
  mit P101: An der eigenen Geschichte steht weder Melden noch Blockieren. Wirkt,
  weil P108 seit dem 23.12.2026 live ist.
- [?] **P105 Vertrag zum Löschen des Kontos** (D10, P79). Der Entwurf liegt seit
  22.12.2026 bei Dairen: `docs/rebuild/p105-vertrag-konto-loeschen.md`.
  P79 hat ihn gebaut.
- [?] **P106 Orte außerhalb einer FACT-Stadt** (D36, D27). Der Vorschlag liegt seit
  23.12.2026 bei Dairen: `docs/rebuild/p106-orte-ausserhalb.md`. Orte werden Zeilen
  in `app.cities` mit einer neuen Art und fester Bezugsstadt. *Fertig, wenn* Dairen
  (Abschnitt 11) und Janek (J95 bis J97) geantwortet haben; gebaut wird nach dem
  Start in zwei Migrationen und einem App-Update.
- [ ] **P102 Webseite für geteilte Geschichten** (J80), nach T0, gehört zur Website.
  Eine Vorlage unter `/fact/<Nummer>` und `/daily/<Kennung>`, die die Geschichte
  zeigt wie die App, darunter „App laden“. Inhalt aus der Datenbank, keine Web-App.
- [x] **P88 Absturzberichte mit Sentry** (J77). Gepinnt hinter einem Port, EU,
  ohne personenbezogene Daten, DSN nur beim Bauen (`--dart-define`), nie im Repo.
  Erledigt am 22.12.2026: `sentry_flutter 10.9.0`, ohne DSN aus, andere Region als EU abgelehnt, jeder Bericht aus erlaubten Feldern neu gebaut, native Abstürze aus (J88), iOS ab 15; offen Sentry-Projekt durch Janek und Einwilligung (J87), nie gegen ein echtes Projekt gesendet (`docs/rebuild/p88-absturzberichte.md`, E-261 bis E-264).
- [x] **P10 Rangliste** über `get_leaderboard` und `get_player_card`.
  Erledigt am 16.12.2026 (`docs/rebuild/p10-rangliste.md`): Liste, eigener
  Platz und Spielerkarte im Profil, Platz im Reisebuch. Geschichten und Titel
  warten auf D8, Sichtbarkeit J22, Texte und Gäste J23, Stadt und Woche P24.
- [x] **P11 Stadt bekommt ein Zuhause.** `CityId`, `currentCityProvider`,
  Mapper liest `city_id`/`city_slug`, die Platzhalter „München" in Karte und
  Schnitzeljagd sind weg. Ohne Stadt (leere Liste, kein Netz, über 30 km
  entfernt) steht „Unterwegs“. Die Vorauswahl München in der Registrierung
  bleibt bis P12b. Spezifikation `docs/rebuild/p11-p12-stadt.md`, Frage D7.

- [x] **P12b Heimatort auf den Server.** Nach P11 und P12: die Auswahl bei
  der Registrierung liefert eine Stadt-ID, der erste Login schreibt sie über
  `set_account_preferences`, wie den Namen in P06. Dabei die Vorauswahl
  München entfernen (`signup_page.dart`): wer nichts wählt, schickt heute
  München mit, die PWA wählt nichts vor. Erledigt am 16.12.2026
  (`docs/rebuild/p12b-heimatort.md`): ohne freigeschaltete Städte ist das Feld
  ausgeblendet, ein Fehlschlag wird beim nächsten Start wiederholt. Frage J21.

### Datenbank-Lücken (auf Dairens Schema, je eine Migration mit pgTAP)

- [x] **P12 Öffentliche Städteliste.** View `public.cities` (id, slug, Name je
  Sprache, Land, Mittelpunkt), nur freigeschaltete Städte, 21 pgTAP-Prüfungen.
  Nur lokal ausgespielt, live erst mit D2.
- [x] **P10b Schalter „In der Rangliste zeigen“** (J22, nach Empfehlung):
  im Profil, anfangs an, über `set_rankings_visibility`. Erledigt am 16.12.2026
  (`docs/rebuild/p10-rangliste.md`, Abschnitt 3).
- [x] **P13 Rätsel-Auswertung** `submit_puzzle_answer`, Belohnung als eigener Anlass.
  Erledigt am 16.12.2026 (`docs/rebuild/p13-raetsel-auswertung.md`), nur lokal
  ausgespielt. Die Belohnung kam mit P47 (J24); Dairen D9.
- [x] **P14 Konto löschen** (Store-Pflicht). Erledigt am 16.12.2026
  (`docs/rebuild/p14-konto-loeschen.md`), nur lokal ausgespielt: in der App geht
  es erst, wenn die Migration live ist (D2, D10). Fragen J26 bis J29.
- [ ] **P14b Webseite zum Löschen** (Google Play, vor dem Einreichen). Play
  verlangt zusätzlich zur App eine Webadresse, über die man sein Konto löschen
  lassen kann, ohne die App zu installieren: mit App-Namen, den Schritten und der
  Angabe, was gelöscht wird und was bleibt. Sie kommt in das Formular zur
  Datensicherheit. Eine Seite mit Kontaktadresse genügt. Gehört zur PWA oder
  Landingpage, nicht in dieses Repo.
- [x] **P15 Hinweise** lesen und kaufen, Kosten als Wallet-Buchung. Erledigt am
  16.12.2026 (`docs/rebuild/p15-hinweise.md`), nur lokal ausgespielt. Jeder Hinweis
  kostet 0 Münzen bis J30; Dairen D11, App P21.
- [x] **P16 Englisch als Grundsprache (E8)**: Veröffentlichung verlangt
  de **und** en, View und `get_fact_puzzles` entsprechend. Erledigt am 16.12.2026
  (`docs/rebuild/p16-englisch.md`), nur lokal ausgespielt. Im Seed ist München
  seitdem Entwurf, P45 geht nur mit Göttingen. Fragen J31, D11.

- [x] **P47 Was Janek am 16.12.2026 entschieden hat und noch anders gebaut ist.**
  Wortlaut in `docs/rebuild/fragen.md`, „Nach Empfehlung entschieden“:
  J13 neuer Standort-Satz (Pflicht vor der Veröffentlichung), J9 Vormerkung
  fällt nach Verlassen des Radius mit 10 m Abstand, J10 Tutorial-Schritt 4 nur
  noch über das Reisebuch, J18 Text ohne Stadt, J24 Rätsel zahlen 10 Münzen
  (Migration mit `private.configure_puzzle_reward_rule`, keine XP, keine Punkte).
  Erledigt am 16.12.2026, `20261216150000_puzzle_reward.sql` nur lokal. Frage J32.
- [x] **P48 Kategorie über die Kennung statt über den Namen** (Vorschlag aus P46,
  E-112). Die App ordnet Farbe, Symbol und Kapitel nach dem deutschen
  Anzeigenamen zu. Benennt die Redaktion eine Kategorie um, verliert der Ballon
  seine Farbe. `public.facts` liefert die feste `category_id` schon mit, die App
  liest sie nur nicht. Nur App: Mapper und die drei Tabellen darauf umstellen,
  Zweitnamen entfernen. Keine Änderung am Server.
  Erledigt am 16.12.2026: eine Tabelle `FactCategory` für Karte, Akte und Buch,
  Unbekanntes wird grau. E-129, E-130; Fragen J38, D14.
- [x] **P50 Drei Funde nach Empfehlung** (J34, J35, J36). Echte Kategorie mit
  Farbe in der Akte; „Gruppe“ und Einladungscode ausblenden, Texte ohne
  Freunde; Schrift auf dem Buchdeckel hell und lesbar. Zusammen mit P48.
  Erledigt am 16.12.2026, am Emulator angesehen. Der Assistent der Schnitzeljagd
  hat jetzt zwei Schritte statt drei. Neu gefunden: E-131, Frage D15.
- [x] **P51 Themenwahl und Textsatz** (E-131, E-132). Die Jagd filtert nach
  `category_id` statt nach deutschen Wörtern, „Wissenschaft“ fällt weg
  (Empfehlung D15, nur App). Fließtext linksbündig statt Blocksatz.
  Erledigt am 16.12.2026: passt kein Fakt zum Thema, sagt die App das.
- [ ] **P49 Sammeln bei falsch gestellter Uhr** (Vorschlag aus P46, E-120). Wartet
  auf D13. Der Satz in der App, wenn der Server ein Sammeln ablehnt, ist mit
  P69 gebaut.
- [x] **P46 Durchlauf am Android-Emulator** (Janek, 16.12.2026). Erledigt am
  16.12.2026 (`docs/rebuild/p46-emulator.md`): 20 Funde, E-109 bis E-128, davon
  17 behoben. Offen: E-120 (E-127 und E-128 mit P50). Nicht prüfbar waren Merken (P09c) und
  das Ende einer Jagd (P21). Auftrag war: App auf dem
  virtuellen Pixel 8 gegen die lokale Datenbank mit Seed: Start, Tutorial,
  Registrierung, Karte mit gesetztem Standort, Sammeln, Akte, Profil,
  Rangliste, Konto löschen. Erst wenn kein Helfer die lokale Datenbank
  benutzt. Gefundene Fehler ins Register, Bilder nicht ins Repo. iPhone,
  Kompass, Vibration und echtes GPS bleiben für das echte Handy.
- [x] **P45 Teststadt für die Live-Datenbank** (E4). Aus dem Seed zwei Skripte:
  eins spielt eine Teststadt mit Fakten ein, eins entfernt sie restlos, auch
  wenn jemand dort gesammelt hat. Ohne Lösungen im Fragetext (E-101), zweimal
  ausführbar, gegen echte Inhalte gesichert. Vorher müssen die wartenden
  Migrationen live sein (D2). Eingespielt wird erst nach Janeks Ja, von Dairen
  oder im SQL-Editor, und vor dem Store-Start wieder entfernt. Skripte gebaut am
  16.12.2026 (`docs/rebuild/p45-teststadt.md`), **live nicht gelaufen**: offen sind
  D2, D12, J33 und Janeks Ja.

### Struktur

- [x] **P17 Nähe-Regeln als Domäne.** `discovery/domain` ohne Widget und Overlay
  (Radien, nächstes Fakt, Tipp-Entscheidung), Vorbereitung Hintergrund-Ortung.
  Fertig am 18.12.2026: `fact_proximity_rules.dart`, E-154, `docs/rebuild/p17-naehe.md`.
- [x] **P18 Import-Zyklus.** Theme und Strings nach `lib/core/`, Navigation über
  Callbacks, Regel „nichts außerhalb von `lib/app` importiert `lib/app`" im
  Architektur-Check.
  Fertig am 18.12.2026: 233 Importe auf einen (`lib/main.dart`), Regel 27, `docs/rebuild/p18-importe.md`.
- [x] **P19 `productionOverrides`** aus dem Widget-Baum lösen.
  Fertig am 18.12.2026: `List<Override>` über `flutter_riverpod/misc.dart`, Test ohne Bindung, `docs/rebuild/p19-overrides.md`.
- [x] **P20 Prüfer ergänzen.** i18n-Scan (jeder `t('…')`-Schlüssel existiert,
  kein hartes Deutsch), `meetsGuideline` auf den Hauptseiten, Fakes nach
  `test/support/`.
  Fertig am 18.12.2026: Scan ohne Fund, Tippflächen der Anmeldung behoben (E-155), Kontrast und 48 Pixel warten auf J45 und J46, `docs/rebuild/p20-pruefer.md`.
- [x] **P57 Kontrast und Tippflächen nach J45 und J46.** Textfarben und
  48-Pixel-Tippflächen nach Entscheidung bauen, dann `textContrast` und
  `androidTapTarget` aus `guidelinesAwaitingDecision` streichen. Dazu
  `UsernameField` und `CityPicker` der Registrierung messen wie in E-155.
  Fertig am 18.12.2026: vier Textfarben, 48er Tippflächen, eigene Kontrastprüfung, Registrierung behoben (E-156), Markenflächen offen als J47, `docs/rebuild/p57-kontrast.md`.

### Funde unterwegs

- [x] **F1 Windows-Sperre im Werkzeugtest.** Behoben am 16.12.2026: der Test
  überschreibt keine Datei mehr, jede Änderung landet in einem frischen
  Verzeichnis. Nach dem Neustart am
  15.12.2026 scheitert `test/tool/generate_curated_data_test.dart` lokal
  reproduzierbar mit `errno 1224` beim Schreiben von `hunt-hotspots.js` in
  den Temp-Ordner (eine andere Anwendung hält die Datei gemappt, vermutlich
  der Virenscanner). Unabhängig von P06. Prüfen, ob die CI grün bleibt;
  dann den Test auf ein Verzeichnis unterhalb des Projekts umstellen oder
  den Temp-Ordner vom Scan ausnehmen.

- [x] **F2 Städtefarben zweisprachig (E-94).** Die PWA hat in
  `wallet-colors.jsx` seit `d6ab624` zwölf Städte mit Namen und Regionen in
  DE und EN, hier stehen fünf nur auf Deutsch. Parser und Typ in
  `collection` umstellen, danach muss `generate_curated_data --check` ohne
  `--only` wieder grün sein. Erledigt am 16.12.2026: zwölf Städte in DE und EN,
  Regal nach Bandnummer; dabei kamen auch ein Hotspot (Göttingen) und fünf
  geänderte Trophäentexte mit (E-95).

### Danach

- [x] **P21 Rätsel in der App gegen P13.** Erledigt am 16.12.2026 für Akte und
  Schnitzeljagd, am Emulator bis zum Ende gespielt (`docs/rebuild/p21-raetsel.md`).
  Neu: E-133 bis E-137, Fragen J39, D16, D17.
- [x] **P21b Jagd nach einem Neustart fortsetzen, Weg-Hinweise.** Erledigt am 18.12.2026: Nutzlast Fassung 3 mit Route, Beginn, Ende und Hinweisen je Station, Jagd je Konto, „Schnitzeljagd fortgesetzt“; E-65 behoben, neu E-158, Nachtrag zu ADR-007 (`docs/rebuild/p21b-fortsetzen.md`).
- [x] **P52 Drei Lesezugriffe nach Empfehlung** (D14, D16, D17, DB und App).
  Erledigt am 16.12.2026, Migration `20261216160000_read_access`: gelöste und
  gesperrte Rätsel überleben den Neustart, die Jagd lässt sie aus. E-139 bis E-141, D18.
- [x] **P53 Akte ohne Netz, Karte zum gemerkten Fakt** (E-141, E-138, E-139).
  Erledigt am 16.12.2026 mit Tests, am Gerät nicht angesehen. Neu: E-142, D19.
- [x] **P22 Daily in der App.** Erledigt am 18.12.2026 (`docs/rebuild/p22-daily.md`):
  Feed nach J5 mit Migration `20261218090000_daily_feed`, Gäste raten und geben
  beim Anmelden ab, Zeile im Reisebuch und `/daily`. Offen D20, J41, E-144, E-145.
- [x] **P23 Medaillen-Vergabe** (DB) und Anzeige. Erledigt am 18.12.2026
  (`docs/rebuild/p23-medaillen.md`), Migration `20261218100000_medal_tiers`:
  Server vergibt Stufen, Reisebuch und Profil zeigen sie, E-95 erledigt. Neu:
  E-146 bis E-149, Fragen J42, D21. Vitrine und Aufstiegs-Hinweis fehlen.
- [x] **P24 Rangliste je Stadt und Woche** (DB). Erledigt am 18.12.2026
  (`docs/rebuild/p24-rangliste.md`), Migration `20261218110000_ranking_city_week`:
  Woche und Gesamt je Stadt aus dem Journal, Woche in Ortszeit, eigener Platz
  aus dem Token. Neu: E-150 bis E-152, Fragen J43, D22. Am Gerät nicht angesehen.
- [x] **P54 Eingänge zur Geschichte des Tages** (J41 wie empfohlen). Ballon,
  Karte unten und Profil-Schalter gebaut (`p22-daily.md`), Sprechblasen in J44.
- [x] **P56 Sprechblasen am Daily-Ballon** (J44 wie empfohlen, E-153). Erledigt
  am 18.12.2026 (`p22-daily.md`, P54): Erklärung einmal je Gerät, „Heute“ einmal
  je Server-Tag, vorlesbar, ohne Drehen und Glänzen. Am Gerät nicht angesehen.
- [x] **P58 Schrift auf farbigen Markenflächen** (J47 wie empfohlen). Erledigt
  am 18.12.2026 (`p57-kontrast.md`, Abschnitt 4): Reisebuch und Akte ohne
  Ausnahme geprüft, hell und dunkel; `textAwaitingDecision` entfernt.
- [x] **P25 Kommentar-Abbau.** Erledigt am 18.12.2026 (`p25-kommentare.md`):
  Datumszeilen in `lib/` und `tool/` von 145 auf 7 Herkunftsangaben, nur
  Kommentare; vier Inhalte nach E-63, E-112, p16 und p31 umgezogen.
- [x] **P59 Kontowechsel ohne Datenreste** (Regel 9, aus P25). 22 Zustände
  mit A auf Gast und A auf B geprüft, drei Lecks behoben (E-159), Inventur in
  `docs/rebuild/p59-kontowechsel.md`.

### Aus dem Abgleich P55 (`docs/rebuild/p55-abgleich.md`)

- [x] **P60 Profil: Pass-Kopf, Design, Figur.** Erledigt am 19.12.2026 (`p60-profil.md`): Pass mit Name, Fakten, Münzen und Lese-Serie, Design hell und dunkel, Figur am Gerät bis zur Karte; zwei Fehler der Serie behoben (E-160), Passnummer weggelassen (J52).
- [x] **P61 Audio-Einstellungen im Profil** (E-71). Modus, Tempo, Stimme aus
  den Gerätestimmen der Sprache, Kopfhörer, Hilfe (`screen-profil.jsx:772-792`,
  `:1443-1455`). Tempo über die Umrechnung in `_pluginRate`, nie direkt ans
  Paket. *Fertig, wenn* jede Einstellung wirkt, gespeichert bleibt und ein Test
  die Verdopplung des Tempos ausschließt.
  Erledigt: alle fünf Zeilen wirken auf Akte, Reisebuch, Kartenansage und Hilfe, am Gerät gespeichert; E-161, J53, `p61-audio.md`.
- [x] **P62 Medaillen-Reste** (aus P23). Vitrine mit drei Plätzen über
  `set_showcase_medal`, kleine Vitrine in der Ranglistenzeile, Profilrahmen in
  Medaillenfarbe, Hinweis beim Aufstieg (`medal.toast`), Stempel „Stadt
  komplett“ am Buchdeckel (`screen-wallet.jsx:479-487`). *Fertig, wenn* die
  Vitrine auf der Spielerkarte erscheint und der Hinweis je Stufe genau einmal kommt.
  Erledigt: Vitrine über `set_showcase_medal`, Rahmen, Siegel-Ecke, Hinweis je Stufe einmal, Stempel als „Stadtsiegel“; E-162, E-163, J54, D24, `p62-medaillen.md`.
- [x] **P63 Reisebuch-Reste.** Lücken-Zeile mit „Auf der Karte suchen“
  (`screen-wallet.jsx:233-252`), „N in der Stadt“ am Deckel (`:679`), „Schon
  gelesen“ je Stadt (`daily-story.jsx:419`), „Willkommens-Intro ansehen“
  (`screen-wallet.jsx:568-582`, öffnet P43). *Fertig, wenn* alle vier in DE und
  EN mit Einzahl stehen und getestet sind.
  Erledigt: alle vier, „in der Stadt“ im Inhaltsverzeichnis wie die Quelle, gelesen aus `get_daily_history`, Karte fliegt zur Stadt; E-164 bis E-166, J55, D25, `p63-reisebuch.md`.
- [x] **P64 Daily-Reste** (`p22-daily.md`, „Nicht gebaut“). Erledigt am 19.12.2026, `p64-daily.md`: Reiseliste je Konto, Stadt-Auswahl, „Mehr über …“, gesammelt-Hinweis, Fortsetzen, Zeitzone über einen Plattformkanal; E-167 bis E-169, D26, J56. Reiseliste „Stadt
  für meine Reise merken“ lokal wie `fact_trip_wishlist` (`daily-story.jsx:95-110`,
  auch im Stadt-Intro), „Mehr aus einer Stadt“, „Mehr über …“, Hinweis „kennst
  du schon“ beim Sammeln, Fortsetzen nach zehn Minuten (`:494-499`), Zeitzone über
  `set_daily_timezone`. Teilen als Bild wartet auf J49. *Fertig, wenn* jeder Punkt einen Test hat.
- [x] **P65 Kartenbild.** Erledigt am 19.12.2026, `p65-kartenbild.md`: Himmel und Vignette hell und dunkel, Stadtkugeln unter Zoom 11 mit Flug, Ring am Ballon der Karte unten (nativ und lebend); Kachelfehler nicht baubar, weil `maplibre_gl` kein Fehlerereignis meldet; E-170 bis E-173, J57. Himmelsverlauf und Vignette (`screen-map.jsx:5001-5017`),
  Stadtkugel je Stadt unter Zoom 11, Tipp fliegt hin (`:3641-3650`), Ring um den
  Ziel-Marker (`:4955-4966`). Rückfall bei Kachelfehlern (`:2966`) nur, wenn
  `maplibre_gl` ein Fehlerereignis meldet, sonst als Fund notieren. *Fertig,
  wenn* Bildtests hell und dunkel grün sind.
- [x] **P66 Creator ohne Foto** (Schritt 50). Über `save_submission`,
  `transition_submission`, `list_my_submissions`: nur mit GPS, Kategorie,
  mindestens 80 Zeichen, Entwurf bleibt, ohne Konto das Konto-Blatt; dazu
  „Meine Geschichten“ im Reisebuch und der Hinweis im Profil. Kein Rückfall auf
  München (`screen-creator.jsx:211-214`, Fund), keine Münzen versprechen, solange
  die Regel nach Freigabe aus ist. Foto: D23. *Fertig, wenn* Einreichen gegen die
  lokale Datenbank geht und pgTAP grün bleibt.
  Fertig am 19.12.2026: Creator in drei Schritten, Wiederholen ohne Doppel über die Operationskennungen, Entwurf je Konto, `p66-creator.md`; gegen die lokale Datenbank nicht gelaufen, Freigabe braucht D27, Texte J58 und J59.
- [x] **P55 Abgleich mit der Web-App** (Janek, 18.12.2026: ganz zum Schluss).
  Erledigt am 19.12.2026: 139 Zeilen in `docs/rebuild/p55-abgleich.md`, 74
  gebaut, 20 weggelassen, 10 anders, 35 fehlen; daraus P60 bis P66, J49 bis J51, D23.
  Die Funktionsliste der PWA (`06_Planung/specs/` im Monorepo) Punkt für Punkt
  gegen den Neubau halten: gebaut, bewusst weggelassen (E3 und andere
  Entscheidungen), fehlt noch. Dazu die offenen Reste aus den Paketberichten
  (Vitrine, Teilen, „Schon gelesen“, Offline-Start und so weiter). Ergebnis:
  eine Tabelle in `docs/rebuild/p55-abgleich.md`, jede Lücke als neues Paket.
