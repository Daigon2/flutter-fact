# Kommentare, Herzen und Fragen zum Ort (P129, P130)

Stand 23.12.2026, am selben Tag von außen nachgeprüft. Es gibt noch keinen Code und keine Migration dazu. Pfade mit
`pwa:` meinen `02_Frontend/app/` im Lese-Repo. Fälle, Tests und Texte in beiden Sprachen: `nv1-kommentare-faelle.md`.

Zwei Verwechslungen vorweg. `p25-kommentare.md` handelt von Kommentaren im Quellcode und hilft hier nicht. Und was der Bauplan
„KI-Guide“ oder „Frag Claude“ nennt, heißt im Prototyp seit Oktober „Erfahre mehr über diesen Ort“. Weil „Audio-Guide“ in der
App schon das Vorlesen meint, spricht dieses Dokument von **Ortsfragen**.

## 1. Was der Prototyp heute tut

### Herz und Kommentar auf der Faktseite

1. Unter dem Text steht eine Zeile mit Herz und „💬 0 Kommentare“ (`pwa:screen-fact.jsx:636-650`). Das Herz hat keinen Zähler. Es
   geht auch als Gast und liegt nur auf dem Gerät (`:327-331`).
2. Weiter unten folgen Überschrift, Liste und Feld „Kommentar hinzufügen…“ (`:718-760`). Die Liste scrollt in einem eigenen
   Fenster von 360 px. Neue Kommentare stehen oben. Gibt es keinen, steht nur „0 Kommentare“ da.
3. Abgeschickt wird mit Enter oder dem roten Pfeil. Ein Gast bekommt das Blatt „Konto erstellen“. Tippt er dort auf „Später“,
   ist er zurück auf der Seite. Geht er sich anmelden, ist sein Text weg.
4. Mit Konto erscheint der Kommentar sofort mit Anfangsbuchstabe, Name und „Jetzt“ (`:332-363`). Der erste je Fakt bringt 2
   Coins und beim allerersten Mal ein Fenster „Erste Trophäe freigeschaltet!“, das nicht sagt, welche.
5. Kommentieren darf man jeden Fakt, auch einen, den man nur aus der Vorschau kennt. Ändern, löschen, melden und blockieren gibt
   es nicht. Ohne Netz bleibt der Kommentar auf dem Gerät, ein Nachsenden fehlt.
6. Englisch: „0 comments“, „Add a comment…“, „Now“. Die Texte sind vollständig.

### Ortsfragen im Reisebuch

1. Sie stehen nur auf der Lesebuchseite, nicht auf der Faktseite (`pwa:screen-wallet.jsx:1553-1660`). Man muss den Fakt also
   gesammelt haben.
2. Gast: „Mit einem kostenlosen Konto kannst du zu jeder Geschichte Fragen stellen …“ mit Knopf zur Anmeldung.
3. Konto: „10 von 10 Fragen frei“, ein Feld „Was möchtest du über diesen Ort wissen?“, darüber die letzte Frage samt Antwort.
   Eine Rückfrage schickt genau ein Paar aus Frage und Antwort mit (`:1319-1325`). Blättert man um, ist die Antwort fort.
4. Fehler: „Gerade kommt keine Antwort. Versuch es später noch einmal, deine Frage wurde nicht gezählt.“ Der getippte Text
   bleibt stehen, das ist gut gelöst.
5. Nach der zehnten Frage ist das Feld gesperrt, und „💬 Mehr Fragen im Kiosk“ erscheint. Dort kosten 5 Fragen 300 Coins,
   höchstens zweimal je Woche (`pwa:kiosk.jsx:85`).
6. Auf dem Server beantwortet `supabase/functions/llm` die Frage. Zehn Fragen gelten dort je Konto für immer, nicht je Woche.

## 2. Was ausprobiert ist und was nur gelesen

Ausprobiert am 23.12.2026 an einer lokalen Kopie in einem Browser ohne Fenster, 412 mal 915:

- Kommentar als Gast, Kommentar mit nachgestelltem Konto, Herz, 2 Coins, zweiter Kommentar ohne Coins, ein Text mit über 2.800
  Zeichen, HTML im Text (wird harmlos als Text gezeigt), Englisch, dunkel.
- Das Aufräumen beim Abmelden (`Storage.clearUserScope`, direkt aufgerufen) und danach noch einmal derselbe Fakt.
- Ortsfragen als Gast, mit Konto bei gesperrtem Netz, mit nachgestellter Antwort bis zur elften Frage, dazu dreimal der Kauf im
  Kiosk.

Nur gelesen: alles hinter dem Server, denn die alte Datenbank ist abgeschaltet. Das betrifft die Tabellen, ihre Rechte, die
Function `llm` und jede echte KI-Antwort. **Es gab keinen bezahlten Aufruf.** Wie gut ein Modell antwortet, ist also offen und
Teil von P130c.

## 3. Fehler und Lücken

| Nr. | Fund | Beleg | Lösung hier |
|---|---|---|---|
| E-415 | **Niemand sieht je einen fremden Kommentar.** `Api.getComments` hat keinen Aufrufer, die Seite zeigt nur das eigene Gerät. Der eigene verschwindet beim Abmelden. | `pwa:api.jsx:217`, gelesen; das Verschwinden ausprobiert | Der Server liefert die Liste |
| E-416 | **Der Kommentar trägt den echten Namen**, wenn kein Benutzername da ist, und bleibt für immer „Jetzt“, weil das Wort statt der Zeit gespeichert wird. Es gibt keine Höchstlänge und keinen Weg, ihn zu löschen oder zu melden. | `pwa:screen-fact.jsx:337-342`; gespeichertes „Jetzt“ und Länge ausprobiert, der echte Name und die fehlende Lösch-Regel im Schema gelesen | Nur Benutzername, Zeit vom Server, 500 Zeichen, Löschen und Melden |
| E-417 | **Abmelden setzt Belohnung und Zähler zurück.** Nach dem Aufräumen gab derselbe Fakt wieder 2 Coins, und aus 10 verbrauchten Fragen wurden 10 freie. | `pwa:storage.jsx:99-109`, ausprobiert | Beides zählt nur der Server |
| E-418 | **300 Coins für nichts.** Der Kauf erhöht nur den Zähler im Gerät (10 auf 15). Der Server hört trotzdem bei 10 auf, die gekaufte Frage scheitert also. | `pwa:screen-profil.jsx:529`, ausprobiert; Grenze in `2026-06-20_ai_proxy.sql:21-31`, gelesen | Abbuchen und Gutschreiben in einem Befehl auf dem Server |
| E-419 | **Der KI-Zugang steht jedem Konto offen.** Modell, Anweisung und Verlauf kommen vom Gerät. Wer die Adresse kennt, nutzt damit das teuerste Modell für beliebige Zwecke. Die Rückgabe `ai_refund()` darf ebenfalls jeder aufrufen: eine Frage stellen, eine zurückgeben, ohne Ende. | `functions/llm/index.ts:60-62`, `2026-06-20_ai_proxy.sql:53-54`, gelesen | Das Gerät schickt nur Fakt, Sprache und Frage; zurückgeben kann nur die Function |
| E-420 | **Die KI erzählt aus dem Gedächtnis.** Die Anweisung verlangt „etwas NEUES“ über den Text hinaus, mit Namen und Jahreszahlen, ohne Quelle, und verbietet, mit einer Wissenslücke zu enden. Das ist eine Einladung zum Erfinden. Kein Hinweis sagt, dass eine KI antwortet und wohin die Frage geht. | `pwa:api.jsx:360-378` | Nur aus geprüften Texten antworten, mit Beleg, Kennzeichnung und Einwilligung |
| E-424 | **Unsere Wortliste für Benutzernamen passt nicht auf Kommentare.** Sie sucht ihre Einträge überall im Text und würde „1488 war die Frauenkirche fertig“, „in der Nazizeit“, „St. Ignazius“ und „ein Ansporn“ ablehnen (`1488`, `nazi`, `porn`). Umgekehrt fände sie „dick“ nie, weil sie Wörter nur an Unterstrichen trennt. | `20261222120000_report_block.sql:79-96` und `:123-134`, gelesen | Eigene Liste, eigener Vergleich, und ein Treffer lehnt nicht ab, er schickt den Text zur Prüfung |
| E-445 | **„Gesammelt“ beweist keinen Besuch.** `record_offline_collection` nimmt jeden veröffentlichten Fakt ohne Ort an, für Funde im Funkloch und aus der Gastzeit. Mit einer veränderten App gilt damit alles als gesammelt. Die erste Fassung dieses Plans hielt das für einen Schutz gegen Coins ohne Weg. | `20261022102352_collection_progression_foundation.sql:101-112`, gelesen | Schreiben darf, wer gesammelt hat. Coins nur, wenn der Server den Besuch geprüft hat (`confirmed_at`) |
| E-446 | **Quittungen vergessen nichts.** `command_finish` legt die ganze Antwort in `private.command_receipts` ab, und die Tabelle lässt weder Ändern noch Löschen zu. Gäbe `post_comment` den Kommentar zurück, bliebe sein Text nach dem Löschen liegen. | `20261021225158_editorial_puzzles.sql:275-282`, `20261021225153_foundation.sql:93` | Quittungen tragen nur Kennung, Zustand und Zahlen, nie Text |
| E-447 | **Eine Meldung mit vielen Emojis scheitert, und die App sagt „gibt es nicht mehr“.** Das Feld zählt sichtbare Zeichen, der Server Codepunkte, ein Familien-Emoji sind bis zu sieben. Der Server antwortet `22023`, das die App immer als verschwundenes Ziel liest. Steht heute schon so in der App. | `moderation_actions.dart:350`, `supabase_moderation_repository.dart:161`, `20261222120000_report_block.sql:152`, gelesen | Kommentare zählen auf beiden Seiten Codepunkte. Das Meldeblatt bekommt dieselbe Zählung in P129e |

Drei Schwächen ohne Nummer. Überschrift und Zähler der Ortsfragen und die Zeit am Kommentar stehen in nur 11 px
Schreibmaschinenschrift. Die Liste mit eigenem Scrollfenster in einer scrollenden Seite fängt den Finger ein. Und 2 Coins sofort
für jeden Text laden dazu ein, bei jedem Fakt „Erster“ zu schreiben.

## 4. Wie wir es besser bauen

### Begriffe

| Wort | Bedeutung | Nicht verwechseln mit |
|---|---|---|
| **Kommentar** | kurzer Text eines Kontos unter einem Fakt, ein Beitrag ohne Antwortkette | Geschichte (wird ein eigener Fakt) |
| **Herz** | „gefällt mir“ zu einem Fakt | Merken (persönliche Liste) |
| **wartend, sichtbar, abgelehnt, entfernt, gelöscht** | die fünf Zustände. Abgelehnt war nie zu sehen, entfernt schon. Gelöscht hat die Person selbst | |
| **vertrautes Konto** | mindestens drei von Menschen freigegebene Kommentare, und in den letzten 90 Tagen keiner abgelehnt oder entfernt | Rolle der Redaktion |
| **milder Grund** | „überholt“ oder „verrät ein Rätsel“. Der Kommentar geht weg, das Vertrauen bleibt | die übrigen Gründe |
| **Ortsfrage** | eine Frage an die KI zu genau einem Fakt | Rätsel, Audio-Guide |
| **Ortsblatt** | von uns geprüfter Hintergrundtext zu einem Fakt, nur für Ortsfragen | Fakttext |
| **Beleg** | der Absatz unserer Texte, auf den sich die Antwort stützt | Quelle (die fremde Seite dahinter) |
| **Vorrat** | freie Fragen der Woche plus gekaufte | Coins |

### Kommentare und Herzen

- **Lesen** dürfen alle, auch Gäste, aber nur, wo der ganze Text offen ist (`canReadAll` der Akte: gesammelt oder vor Ort).
  Vorher könnte ein Kommentar die Pointe verraten. Das ist eine Regel der App und kein Geheimnis: der Server kann einen Gast
  nicht nach seinem Ort fragen. Wie im Prototyp steht die Zeile mit Herz und „💬 12 Kommentare“ gleich unter dem Text, ein Tipp
  auf die Zahl springt hinunter. Ganz unten, nach Rätseln, Quellen und „Geschichte melden“, folgen Feld und die neuesten drei.
  „Alle 12 Kommentare“ öffnet ein Blatt, das je 20 nachlädt. Karte, Feld und Pfeil sehen aus wie im Prototyp.
- **Die Verfasserin** liest die Kommentare ihrer Geschichte auch über „Meine Geschichten“. Sie hat sie oft nie gesammelt, und
  die Akte zeigt ihr dann nur den Anreißer.
- **Schreiben** darf, wer ein Konto mit Benutzernamen hat und den Fakt gesammelt oder selbst geschrieben hat. Ob das geht und
  warum nicht, sagt der Server in `can_comment`. Wer keinen Namen hat, wählt ihn an Ort und Stelle (heute geht das nur bei der
  Registrierung).
- **1 bis 500 Zeichen**, gezählt in Codepunkten nach dem Aufräumen, ab 400 läuft ein Zähler mit. 10 Kommentare in 24 Stunden,
  gelöschte zählen mit. 3 je Fakt, gezählt werden nur wartende und sichtbare. Derselbe Text in 24 Stunden wird abgelehnt.
- **Keine Links.** Abgelehnt wird nur, was sicher einer ist: `http://`, `https://`, `www.` oder ein kleingeschriebener Name mit
  einer der Endungen com, net, org, info, eu, de, app, shop, io. „St.Peter“, „Hausnr.5“ und „fertig.Da“ gehen durch. Mail und
  Telefonnummer gehen in die Prüfung.
- **Erst prüfen, dann zeigen:** der eigene Kommentar steht sofort da, mit „Wird noch geprüft. Bis dahin siehst nur du ihn.“ Ein
  vertrautes Konto erscheint gleich für alle, außer die Wortliste schlägt an (J153).
- **Vertrauen verlieren:** nach einer Ablehnung oder Entfernung geht jeder neue Kommentar 90 Tage lang wieder in die Prüfung.
  Schon sichtbare bleiben stehen. Damit trotzdem jemand hinsieht, hat die Prüfseite eine Liste „Sichtbar, noch nicht angesehen“,
  und dort stehen Konten mit einer frischen Ablehnung oben. Milde Gründe zählen nicht.
- **Schreibpause:** drei ernste Ablehnungen in 30 Tagen, und das Konto schreibt 30 Tage ab der drittletzten nichts Neues. Sonst
  kostet jemand die Moderation jeden Tag zehn Texte. Lesen, Löschen und Herzen gehen weiter, und die App nennt das Datum.
- **Ablehnen und Entfernen** nennen einen Grund. Den sieht die Person an der Geschichte **und** unter „Meine Kommentare“ im
  Profil, samt dem Weg zum Widerspruch per Mail. Nur auf der Faktseite fände sie ihn nie: sie müsste noch einmal zu genau dieser
  Geschichte gehen.
- **„Meine Kommentare“** (`/profile/comments`) listet alles Eigene mit Zustand und Löschen. Ohne diese Seite käme niemand mehr an
  seinen Text, sobald der Schalter aus, die Verfasserin blockiert oder die Geschichte archiviert ist.
- **Ändern geht nicht**, nur löschen und neu schreiben. Der neue Text geht wieder in die Prüfung. Coins gibt es nicht noch einmal.
- **2 Coins** je Konto und Fakt einmal, sobald der Kommentar zum ersten Mal sichtbar wird. Ob ein Kommentar zählt, steht schon
  beim Abschicken fest: der Server hat den Besuch geprüft, für den Fakt wurde noch nie gezahlt, und in den 24 Stunden davor
  zählten weniger als fünf. Hinge es am Tag der Freigabe, verlöre jemand Coins, weil wir langsam prüfen. Entfernen nimmt nichts
  zurück (Bedingungen, Abschnitt 7). Das Feld nennt die 2 Coins nur, wenn `coins_possible` stimmt (J154).
- **Herz** zählt je Konto einmal, Coins gibt es dafür nicht. Die Zahl steht erst ab 1 da und zählt alle, auch wen man blockiert
  hat: sonst verriete die Zahl vor und nach dem Block, ob die Person ein Herz gegeben hat. Ein Gast sieht dieselbe Zahl, sein
  eigenes Herz liegt am Gerät und zählt nicht mit. Beim Anmelden gehen Gastherzen ins Konto, nach dem Muster von
  `savedFactsSyncProvider`: vereinigt, einzeln, und am Gerät verschwindet nur, was angekommen ist.
- **Die Zahl der Kommentare** ist immer die Zahl derer, die dieselbe Person öffnen kann: sichtbar und nicht von ihr blockiert.
  Wartende, abgelehnte und entfernte stecken in keiner Zahl, auch nicht in der für die Verfasserin.
- **Verfasserin benachrichtigen:** in „Meine Geschichten“ steht „2 neue Kommentare“, am Reiter ein Punkt. Neu heißt: sichtbar
  geworden, seit sie **diese** Geschichte zuletzt geöffnet hat. Zählte die Schreibzeit, fehlte jeder Kommentar, der einen Tag auf
  die Prüfung wartet. Keine Push-Nachricht, denn die hat weder der Prototyp noch die App.
- **Namenlos bleibt namenlos:** schreibt die Verfasserin unter ihre eigene Geschichte, trägt der Kommentar nur dann „Verfasserin“,
  wenn ihr Name dort ohnehin steht. Die Regeln in `can_comment` sieht nur sie selbst.
- **Archivierter Fakt:** wer ihn gesammelt oder geschrieben hat, liest weiter und löscht Eigenes. Neue Kommentare und neue Herzen
  gehen nicht. Was schon wartet, wird noch entschieden.
- **Korrigierter Fakt:** Kommentare bleiben, sie hängen am Fakt und nicht an einer Fassung. Meldet einer einen Fehler, den wir
  behoben haben, nimmt ihn die Moderation mit dem milden Grund „überholt“ heraus.
- **Sprachen:** gemischt in einer Liste. Gespeichert wird die Sprache der App beim Schreiben. Ein Kommentar in der anderen trägt
  „DE“ oder „EN“ und wird vom Vorleser in seiner Sprache gesprochen. Wer mit deutscher App englisch schreibt, wird falsch
  gekennzeichnet, das nehmen wir hin. Übersetzt wird nicht.
- **Ohne Netz:** Geladenes bleibt lesbar, solange die App läuft. Auf das Gerät schreiben wir fremde Kommentare nicht, sonst
  überlebten dort gelöschte und blockierte. Der eigene Entwurf bleibt je Fakt liegen, auch nach einem Absturz. Eine Warteschlange,
  die Stunden später etwas veröffentlicht, gibt es nicht.
- **Antwort verloren:** der Text ist vielleicht schon da. Das Feld wird gesperrt, und „Noch einmal senden“ schickt denselben Text
  mit derselben Kennung, auch nach einem Neustart. Erst wenn klar ist, was galt, lässt sich der Text wieder ändern. Sonst stünde
  er zweimal in leicht verschiedener Form da.
- **Entwurf und Anmeldung:** der Entwurf des Gastes geht an das Konto, mit dem er sich von dieser Seite aus anmeldet, und nur für
  diesen Fakt. Beim Abmelden verschwinden die Entwürfe des Kontos.
- **Was wegbleibt:** Antworten auf Kommentare, Erwähnungen mit @, Bilder, Bearbeiten, Herzen an Kommentaren, das Fenster „Erste
  Trophäe“ (im Schema gibt es keine Medaille für Kommentare). Kommentare stehen auch nicht im Leser des Reisebuchs.

**Zustände eines Kommentars**

| Von | Nach | Durch | Nebenwirkung |
|---|---|---|---|
| neu | wartend | Konto ohne Vertrauen, `review_mode = all`, oder ein Treffer der Liste, der in jeder Einstellung zur Prüfung führt | keine |
| neu | sichtbar | vertrautes Konto oder `review_mode = none`, beides nur ohne Treffer | `visible_at`, Coins |
| wartend | sichtbar | Moderation „freigeben“ | `visible_at`, `approved_at`, Coins |
| wartend | abgelehnt | Moderation, mit Grund | `refused_at` |
| sichtbar | entfernt | Moderation, mit Grund | `refused_at`, offene Meldungen dazu werden geschlossen |
| sichtbar | sichtbar | Moderation „angesehen“ | `approved_at` |
| abgelehnt, entfernt | sichtbar | Moderation nach Widerspruch | `refused_at` wieder leer, Coins, falls noch nie gezahlt |
| wartend, sichtbar, abgelehnt, entfernt | gelöscht | die Person, jederzeit | Text weg, die Zeitpunkte bleiben |
| abgelehnt, entfernt | gelöscht | sechs Monate nach der Entscheidung | Text und Notiz weg |

Gelöscht ist das Ende. Jeder andere Zustand hat einen Weg hinaus. Jede andere Bewegung ist `40001`. Löscht jemand einen gemeldeten
Kommentar, bevor die Moderation ihn liest, bleibt die Abschrift in der Meldung, und „entfernen“ trägt nur noch `refused_at` ein:
wegräumen rettet kein Vertrauen. Weil gelöschte Zeilen ihre Zeitpunkte behalten, zählen auch frühere Freigaben weiter.

**Zahlen**

| Regel | Zahl | Genau an der Grenze | Woher |
|---|---|---|---|
| Länge | 1 bis 500 Codepunkte | 500 geht, 501 nicht | wie Meldungen (P84) |
| je Konto | 10 in 24 Stunden | der elfte wartet, bis der erste 24 Stunden alt ist | wie Meldungen (P84) |
| je Konto und Fakt | 3 wartende oder sichtbare | nach dem Löschen ist wieder Platz | Vorschlag |
| Coins | 2, je Fakt einmal, 5 in 24 Stunden | der sechste zahlt nie, auch später nicht | 2 aus dem Prototyp, 5 Vorschlag |
| Vertrauen | 3 Freigaben, 90 Tage ohne Ablehnung | genau 90 Tage nach der Ablehnung wieder vertraut | Vorschlag |
| Schreibpause | 3 Ablehnungen in 30 Tagen | endet 30 Tage nach der drittletzten | Vorschlag |
| Aufbewahrung | 6 Monate nach Ablehnung oder Entfernung | danach geht kein Widerspruch mehr | Mindestfrist für Beschwerden in Art. 20 DSA |
| Seite | 3 auf der Akte, 20 im Blatt, höchstens 50 | | Prototyp zeigt alle, 3 ist Vorschlag |
| neue Herzen | 500 in 24 Stunden | der Rest geht am nächsten Tag hoch | wie Blocks (P84), nur gegen Automaten |
| Zeitgrenze | 15 Sekunden | danach gilt die Antwort als verloren | alle Adapter der App |

Alle Zahlen stehen in `private.comment_settings`, außer Coins (Belohnungsregel), Seitenlänge und Zeitgrenze.

### Ortsfragen

- **Wo:** wie im Prototyp auf der Lesebuchseite, dazu auf der Faktseite nach dem Sammeln. Beide zeigen dasselbe Bauteil. Es
  erscheint nur, wenn der Fakt ein Ortsblatt hat.
- **Einwilligung vor der ersten Frage:** „Hier antwortet eine KI. Deine Frage und unsere Texte zu diesem Ort gehen dafür an
  Anthropic in den USA. Schreib nichts Persönliches hinein.“ Mit „Einverstanden“ und „Lieber nicht“. In den Einstellungen
  widerrufbar.
- **Kennzeichnung:** über jeder Antwort steht „KI-Antwort“, darunter „Aus: Ortsblatt, Bau des Turms“ mit Link zur Quelle.
  Daneben „Antwort melden“.
- **Wahr bleiben:** die KI bekommt nur Fakttext und Ortsblatt als Dokumente mit eingeschalteter Zitierfunktion. **Kommt eine
  Antwort ohne einen einzigen Beleg zurück, zeigt der Server sie nicht**, sondern „Dazu steht in unseren Texten nichts. Frag
  gern etwas anderes zu diesem Ort.“ Das kostet keine Frage. Die Prüfung ist ein Vergleich im Code, kein guter Vorsatz im
  Prompt. Sie sichert, dass es einen Beleg gibt, nicht, dass jeder Halbsatz stimmt. Das misst der Fragensatz aus P130c.
- **Warum ein Ortsblatt nötig ist:** in vier gemessenen Datensätzen des Prototyps hat ein Fakt im Mittel 700 bis 1.000 Zeichen.
  Wer den Text gerade gelesen hat, fragt nach etwas, das nicht darin steht. Allein auf dieser Grundlage käme meist „steht nicht
  in unseren Texten“ (J156).
- **Vorrat:** 5 freie Fragen je Woche, neu ab Montag. 5 weitere für 300 Coins, höchstens zweimal je Woche. Gekaufte verfallen
  nicht. Gezählt wird nur eine Frage mit Antwort (J157).
- **Bremsen gegen Dauerfeuer:** 300 Zeichen je Frage, 10 Versuche je Stunde, 20 am Tag, auch die ohne Antwort.
- **Gast:** Hinweis und Weg zur Anmeldung wie im Prototyp, die Frage bleibt als Entwurf stehen.
- **Budget leer oder Anbieter gestört:** „Die Ortsfragen machen gerade Pause. Deine Fragen bleiben dir.“ Der Kiosk verkauft dann
  keine.
- **Antwort bleibt** auf dem Gerät, bis man das Buch verlässt, auch beim Umblättern. Auf dem Server liegt weder Frage noch
  Antwort, nur dass gefragt wurde.

### Kosten

Preise laut offizieller Preisliste, abgerufen am 23.12.2026, je Million Token Eingabe und Ausgabe: Haiku 5.5 0,10 und 0,50 $,
Sonnet 5.6 2 und 10 $, Opus 5.6 4 und 20 $.

Annahmen, geschätzt und nicht gemessen: 600 Token Anweisung, 2.000 Token Texte und Frage, 350 Token Antwort samt kurzem
Nachdenken. Ungünstig gerechnet mit Rückfrage und längerem Nachdenken 3.000 und 1.200. Ein Monat hat 4,33 Wochen.

| Modell | je Frage | 1.000 Nutzer, je 3 Fragen die Woche | 1.000 Nutzer, alle schöpfen 15 aus |
|---|---|---|---|
| **Haiku 5.5** | 0,04 bis 0,09 Cent | 6 bis 12 $ im Monat | 28 bis 58 $ |
| Sonnet 5.6 | 0,9 bis 1,8 Cent | 113 bis 234 $ | 565 bis 1.170 $ |
| Opus 5.6 | 1,7 bis 3,6 Cent | 226 bis 468 $ | 1.130 bis 2.340 $ |

Die Zahlen sind eine Obergrenze, denn die meisten werden nie fragen. Beträge in US-Dollar und Cent, ohne Steuern.

**Drei Schlösser vor der Rechnung:** ein Monatsbetrag und ein Tagesbetrag in unserer Datenbank, darüber eine Ausgabengrenze beim
Anbieter, und Guthaben ohne automatisches Nachladen. Jede Frage reserviert ihren Höchstpreis, bevor sie hinausgeht. So
überziehen auch hundert gleichzeitige Fragen das Budget nicht.

## 5. Vorschlag für die Datenbank (Dairen, D48 und D49)

**Vorhanden und nutzbar:** `command_begin` und `command_finish` für Quittungen, `reward_causes` mit Versionen, `wallet_entries`,
`content_reports`, `user_blocks`, `list_open_reports`, `resolve_report`, `private.audit_log`, `private.has_role`,
`private.is_registered`, `private.story_blocked`, `private.ranking_week`, `private.app_languages`. Alle neuen Tabellen bekommen
RLS ohne Rechte für `anon` und `authenticated`, wie bei P84. Zugriff nur über Funktionen.

### Kommentare (D48)

| Tabelle | Spalten und Regeln |
|---|---|
| `app.fact_comments` | `id uuid`, `fact_id` (cascade wie bei Meldungen), `author_id` (restrict), `language_code`, `body`, `state` (`pending`, `visible`, `rejected`, `removed`, `deleted`), `coin_slot boolean`, `created_at`, `visible_at`, `approved_at`, `refused_at`, `decided_at`, `decided_by`, `decision_reason`, `decision_note`. `body is null` genau bei `deleted`; `visible_at` gesetzt bei `visible` und `removed`; Grund gesetzt bei `rejected` und `removed`. Indizes: sichtbare auf (`fact_id`, `visible_at desc`, `id`), wartende auf `created_at`, (`author_id`, `created_at`) |
| `app.fact_likes` | `user_id`, `fact_id`, `created_at`, Schlüssel aus beiden, dazu ein Index auf `fact_id` für die Zahl |
| `app.comment_news_seen` | `user_id`, `fact_id`, `seen_at`, eine Zeile **je Geschichte**. Mit einer je Verfasserin löschte das Öffnen der einen den Hinweis an der anderen |
| `private.comment_review_terms` | `term`, `match` (`word`, `prefix`), nur Kleinbuchstaben mit ä, ö, ü, ß. Verglichen wird mit ganzen Wörtern |
| `private.comment_settings` | eine Zeile: `comments_enabled`, `likes_enabled`, `review_mode` (`all`, `trusted`, `none`), `write_rule` (`collected`, `account`) und die Grenzen aus Abschnitt 4 |
| `app.content_reports` | dazu Ziel `comment`, `comment_id` (cascade), `reported_text` als Abschrift, eigener Teilindex für offene Meldungen. Die Abschrift wird mit der Meldung geleert, sechs Monate nach ihrem Abschluss |

| Funktion | Wer | Antwort | Fehler |
|---|---|---|---|
| `get_fact_comments(p_fact_id, p_cursor, p_limit)` | alle | `comments_enabled`, `likes_enabled`, `server_time`, `comment_count`, `like_count`, `liked`, `can_comment` (`ok`, `reason`, `until`), `coins_possible`, `mine[]` (eigene wartende, abgelehnte, entfernte, nur auf der ersten Seite), `items[]` (sichtbare, neueste zuerst nach `visible_at`), `next_cursor` | `22023` Fakt nicht lesbar oder Cursor kaputt |
| `post_comment(p_fact_id, p_text, p_language, p_operation)` | Konto | `comment_id`, `state`, `credited_coins`, `coin_balance`. **Nie der Text** (E-446) | siehe unten |
| `delete_comment(p_comment_id, p_operation)` | Verfasserin | `state: deleted`, wiederholbar, geht auch bei `comments_enabled = false` | `42501` fremder oder unbekannter |
| `get_my_comments(p_cursor, p_limit)` | Konto | eigene, außer gelöschte, mit Zustand, Grund, Notiz, Fakt und Titeln | `42501`, `22023` |
| `set_fact_like(p_fact_id, p_liked, p_operation)` | Konto | `liked`, `like_count` | `42501`, `22023` Fakt nicht veröffentlicht (Wegnehmen geht immer), `54000` |
| `get_comment_news()`, `mark_comment_news_seen(p_fact_id, p_until)` | Konto | je eigener Geschichte die Zahl und `server_time` | `42501` |
| `list_comments_for_review(p_queue, p_cursor, p_limit)` | `moderator`, `admin` | `pending`, `reported` oder `unchecked`: Text oder Abschrift, Treffer der Liste, Fakt mit Titel, Benutzername, Zahl der Ablehnungen in 90 Tagen, offene Meldungen. Ohne E-Mail, ohne die Meldenden | `42501`, `22023` |
| `decide_comment(p_comment_id, p_decision, p_reason, p_note, p_operation)` | dieselben | neuer Zustand, Zeile im Protokoll ohne den Text. `approve`, `reject`, `remove`, `restore`, `check` | `42501`, `22023` Grund fehlt, `40001` Zustand passt nicht |

**Fehler von `post_comment`**, in dieser Reihenfolge geprüft. Die App liest den Namen in `message`, nie nur den Code:
`42501 registered account required`; `55000 comments disabled`; `55000 username required`; `22023 published fact required` (auch bei
einer blockierten Verfasserin, ohne den Unterschied zu verraten); `55000 fact archived`; `55000 fact not collected`;
`22023 comment text must be 1 to 500 characters`; `22023 comment language must be an app language`; `22023 links not allowed`;
`23505 comment repeats a recent one`; `54000 comment limit per fact`; `54000 comment limit per day` und `55000 comments paused`,
beide mit dem Zeitpunkt im `detail`, ab dem es wieder geht.

- **Text aufräumen**, auf dem Server verbindlich: NFC, Steuerzeichen und unsichtbare Zeichen weg (U+200B, U+2060, U+FEFF,
  U+202A bis U+202E, U+2066 bis U+2069), höchstens eine Leerzeile am Stück, Ränder ab. U+200D bleibt, sonst zerfallen Emojis.
  Übrig bleiben muss mindestens ein sichtbares Zeichen. Die App rechnet dasselbe ohne NFC, beide laufen gegen dieselben Beispiele.
- **Gleichzeitig von zwei Geräten:** Grenzen, Vertrauen und `coin_slot` werden unter einer Sperre je Konto gelesen, sonst zählt
  jedes Gerät neun. `decide_comment` und `delete_comment` sperren die Zeile. Reihenfolge überall: Kommentar, Belohnungsregel, Konto.
- **Gründe:** die sieben aus P84, dazu `off_topic`, `outdated`, `spoiler`. Mild sind nur die letzten beiden. `other` verlangt eine
  Notiz. Die Notiz liest die Person, höchstens 500 Zeichen, und so heißt auch das Feld auf der Prüfseite.
- **Wortliste ohne Fehlalarm:** nur eindeutige Beschimpfungen. Kein `nazi`, kein `hitler`, keine Zahl: beides gehört in München
  zur Stadtgeschichte. Der Test hält 25 harmlose Sätze dagegen.
- **Blockieren:** `block_user` nimmt `comment` als Ziel und legt einen Block der Art `player` an, auch wenn die Person in keiner
  Rangliste steht und auch, wenn der Kommentar inzwischen weg ist (`visible_at` war gesetzt). Der blendet ihre Kommentare aus. Ein
  Block der Art `stories` darf das **nicht**: verschwände mit einer namenlosen Geschichte zugleich ein Kommentar, wäre klar, wer
  sie schrieb. In der Gegenrichtung passiert nichts: die blockierte Person sieht weiter alles und erfährt nichts. Die Prüfseite
  beachtet private Blocks der Moderation nicht.
- **Melden:** nur sichtbare, nicht die eigenen. `list_open_reports` zählt „offene am selben Ziel“ heute über `fact_id` und
  `player_id`. Bei einem Kommentar sind beide leer, alle gemeldeten Kommentare gälten also als **ein** Ziel. Die Bedingung braucht
  `comment_id`.
- **Coins:** Anlass `comment_visible`. Die Quelle ist das Paar aus Konto und Fakt, eindeutig, nicht der Kommentar. Gebucht in der
  Transaktion, die ihn sichtbar macht, nach dem Muster von `pay_story_reward` in der Fassung aus `20261223090000` (Regel erst
  sperren, dann lesen). Zwei Fälle bei den Zeilenregeln: das Konto schreibt selbst (vertraut), oder die Moderation gibt frei. Wer den
  eigenen freigibt, bekommt nichts. Regel auf 0 schaltet die Coins ab, `coins_possible` wird dann falsch.
- **Benutzername:** kommt beim Lesen aus dem Profil. Steht er inzwischen auf der Verbotsliste, ist er `null`, die App zeigt „Name
  ausgeblendet“. `player_handle` ist leer, wenn die Karte abgeschaltet ist.
- **Konto löschen:** ab `closed_at` (P105) fehlen Kommentare und Herzen sofort in jeder Antwort. `erase_closed_account` löscht
  Kommentare, Herzen, Gesehen-Stand und eigene Meldungen, Meldungen anderer zu diesen Kommentaren gehen mit. Baut Dairen P105
  zuerst, ergänzt D48 diese Funktion, sonst umgekehrt. Antwortketten gibt es nicht, also bleibt keine Lücke.
- **Sechs Monate** brauchen jemanden, der aufräumt. Bis es einen geplanten Lauf gibt (P105 braucht ohnehin einen), räumt
  `private.forget_old_comment_decisions()` bei jeder Entscheidung der Moderation mit auf.

### Ortsfragen (D49)

| Tabelle | Spalten und Regeln |
|---|---|
| `private.place_sheets` | `fact_id`, `language_code`, `sections jsonb` (Überschrift, Text, Nummer aus `fact_sources`), zusammen höchstens 12.000 Zeichen, `status`, `version` |
| `private.place_questions` | `operation_id`, `user_id`, `fact_id`, `kind` (`free`, `extra`), `state` (`reserved`, `answered`, `unanswered`, `failed`), `attempts`, Zeiten, Token und Kosten. **Kein Text** |
| `app.place_question_credits` | `user_id`, `balance >= 0` |
| `private.place_question_settings` | `enabled`, Wochenzahl, Paketgröße, Preis, Pakete je Woche, Tages- und Monatsbudget |
| `private.place_answer_reports` | Konto, Fakt, Frage, Antwort, Grund, Zustand. Entsteht nur, wenn jemand meldet, und wird sechs Monate nach der Entscheidung geleert |
| `app.account_consents` | `user_id`, `kind`, `version`, `given_at`, `withdrawn_at` |

| Funktion | Wer | Zweck |
|---|---|---|
| `get_place_question_status(p_fact_id)` | alle | ob es Ortsfragen gibt, freie und gekaufte, ab wann neue, ob die Einwilligung fehlt, Paket und Preis |
| `set_consent(p_kind, p_version, p_given, p_operation)` | Konto | Einwilligung geben und widerrufen |
| `begin_place_question(p_user, p_fact_id, p_language, p_operation)` | nur `service_role` | prüft Konto, gesammelten Fakt, Einwilligung, Vorrat und Budget, reserviert, liefert die Dokumente. Fehler `42501`, `55000` (`consent required`, `no questions left`, `paused`, `no sheet`), `54000` |
| `finish_place_question(p_operation, p_outcome, p_input_tokens, p_output_tokens)` | nur `service_role` | bucht ab oder gibt zurück |
| `buy_place_questions(p_shown_price, p_operation)` | Konto | Coins und Gutschrift in einem Schritt, Muster `buy_cosmetic_item`. `40001` Preis geändert, `55000` zu wenig Coins oder Pause, `54000` Wochengrenze |
| `report_place_answer(...)` | Konto | Frage und Antwort kommen vom Gerät und können gefälscht sein, sie sind ein Hinweis und kein Beweis |

Eine Reservierung ohne Ergebnis zählt nach zwei Minuten nicht mehr. Es braucht also keinen geplanten Lauf. Ging die Antwort
unterwegs verloren, darf dieselbe `operation_id` einmal neu fragen, ohne den Vorrat zu belasten. `begin_place_question` gehört
nicht in die Hand der App, sonst liest jemand damit alle Ortsblätter aus. Beim Löschen des Kontos verschwinden alle Zeilen der
Person, auch gekaufte Fragen und Meldungen.

### Edge Function `ask-place`

`POST {fact_id, language, question, previous?, operation_id}` mit dem Token der Person. Ablauf: Token prüfen (Gast und anonyme
Sitzung abweisen), `begin`, Modell fragen, Beleg prüfen, `finish`, antworten. Modell, Anweisung und Budget stehen auf dem
Server. Neue Kürzel neben denen aus `_shared/http.ts`: `consent_required`, `no_questions_left`, `paused`, `no_answer`.

- Aufruf der Messages-Schnittstelle mit `claude-haiku-5-5`, `output_config.effort: "low"`, `max_tokens: 1000`, Dokumente mit
  `citations: {enabled: true}`. Zitate und erzwungenes JSON schließen sich dort aus, darum prüfen wir die Zitatblöcke.
  `stop_reason` `refusal` oder `max_tokens` heißt keine Antwort, die Frage geht zurück. Zeitgrenze 20 Sekunden.
- **Eingeschleuste Befehle:** die Frage und eine frühere Antwort stehen als Text der Person da, nie als Anweisung und nie als
  Aussage der KI. Die KI hat keine Werkzeuge, kein Geheimnis und keine fremden Daten. Im schlimmsten Fall überlistet jemand
  seine eigene Antwort. Der gefährlichere Weg ist ein Fakt aus der Community mit verstecktem Befehl, denn der träfe andere.
  Deshalb gibt es Ortsfragen nur mit einem Ortsblatt der Redaktion.
- Nichts davon wird protokolliert, wie bei `walking-route`.

## 6. Aufbau in der App

Zwei neue Domänen, Eintrag in `domain-map.md` nötig: `comments` (Kommentar, Herz) und `place_questions` (Ortsfrage, Vorrat).
Keine sieht die andere.

```dart
abstract interface class CommentRepository {
  Future<CommentPage> page(int factId, {String? cursor, int limit = 20});
  Future<PostedComment> post(CommentDraft draft); // Fakt, Text, Sprache, operationId
  Future<void> delete(String commentId, {required String operationId});
  Future<LikeState> setLiked(int factId, {required bool liked, required String operationId});
  Future<MyCommentsPage> mine({String? cursor});
  Future<CommentNews> news();
  Future<void> markNewsSeen(int factId, {required DateTime until});
}
abstract interface class PlaceQuestionRepository {
  Future<PlaceQuestionStatus> status(int factId);
  Future<PlaceAnswer> ask(PlaceQuestion question);
  Future<void> report(PlaceAnswer answer, String reason, {String? details});
}
```

Beide Module sind tief: hinter `post` liegen Vertrauen, Wortliste, Grenzen und Coins, die App lernt nur den Zustand kennen.
Jeder Port hat von Anfang an zwei Adapter, Supabase und Fake, die Naht ist also echt. In der Edge Function gibt es zwei weitere
Nähte: `AnswerModel` (Anthropic und eine feste Antwort für Tests, später vielleicht ein anderer Anbieter) und `QuestionLedger`
(`begin`, `finish`).

- **Fehler** sind ein `CommentFailure` mit einem Grund aus der Liste in Abschnitt 5, dazu `offline`, `unclear` (Zeitgrenze oder
  Verbindung mitten im Aufruf weg) und `notAvailableYet` (`PGRST202`, die Migration fehlt). Beim letzten fehlt der Abschnitt, die
  App zeigt keinen Fehler. Einen unbekannten Zustand oder Grund aus einem neueren Server zeigt sie als „Wird noch geprüft“
  beziehungsweise ohne Grund.
- **Wo die offenen Antworten sitzen:** J153 ist `review_mode`, J154 sind `write_rule` und die Belohnungsregel. Die App kennt nur
  `state`, `can_comment` und `coins_possible`. „Nur Herzen“ (J153 c) ist `comments_enabled = false`, darum tragen Herz und
  Kommentar getrennte Schalter.
- **Zeit:** „vor 2 Stunden“ rechnet die App mit `server_time` aus derselben Antwort, nie mit der Uhr des Handys. Gezeigt wird
  `visible_at`, dann passt die Zeit zur Reihenfolge.
- **Einbau:** `FactPage` hat schon den Platzhalter `moderation` vom Typ `Widget? Function(Fact)` (`fact_page.dart:343`). Genauso
  kommen `reactions` (Herz und Zahl unter dem Text), `conversation` und `placeQuestions` dazu, gefüllt in `lib/app/comments/`
  und `lib/app/place_questions/`. Die Lesebuchseite bekommt nur `placeQuestions`.
- **Prüfseite:** eigener Port `CommentReviewRepository` (`queue`, `decide`), damit der Alltag nichts von der Moderation weiß.
- **Wiederverwendet:** `ModerationActions` und `ModerationTarget` (neues Ziel `CommentTarget`, Bereich `player`, eigene Sätze),
  `reloadHiddenByBlock` (lädt bei `player` nun auch die Kommentare, in beide Richtungen: Block setzen und aufheben),
  `SavedFactsNotifier` als Muster für das Herz (letzter Wunsch gewinnt), `return_to_origin.dart`, `LinkOpener`.
- **Auf dem Gerät:** Entwürfe je Konto und Fakt (höchstens 20, der älteste fällt weg) mit ihrer Kennung, Herzen des Gastes.
  Die Schlüssel des Kontos stehen in `accountScopedKeys`, die des Gastes nicht.
- **Nach dem Anmelden** kennt der Server die Funde des Gastes erst, wenn `collectionSyncProvider` durch ist. Solange heißt
  `fact not collected` bei einem Fakt aus der eigenen Liste „wird noch abgeglichen“, und danach lädt der Abschnitt neu.
- **Neue Routen:** `/profile/comments` für alle mit Konto, `/profile/review` für die Moderation, geprüft vom Server.
- **Schalter:** `NewFeature.comments` und `NewFeature.aiGuide` aus P124, dazu die Schalter auf dem Server. Aus heißt: der Abschnitt
  fehlt ganz, „Meine Kommentare“ bleibt, solange dort etwas steht.

## 7. Arbeitspakete

Jedes beginnt mit einem roten Test an der genannten Naht. „frei“ geht sofort mit dem Fake. P129a bis P129e warten auf niemanden:
die Fragen J153 und J154 ändern nur Werte auf dem Server.

| Paket | Liefert | Tests an welcher Naht | Hängt an |
|---|---|---|---|
| P129a | Domäne, Port, Fake mit den Regeln aus Abschnitt 4, Abschnitt auf der Akte, Blatt mit allen | Vertragssatz am Port, Widget-Test der `FactPage` (Fälle A) | frei |
| P129b | Schreiben, Entwurf, verlorene Antwort, Anmeldung und Namenswahl unterwegs, Löschen, alle Sätze | `CommentText` als reine Funktion, Notifier am Port, Router-Test (Fälle B) | P129a |
| P129c | Herz mit Zahl, Gastherzen beim Anmelden | Notifier am Port (Fälle C) | P129a |
| P129d | „Meine Kommentare“, neue Kommentare in „Meine Geschichten“, Melden und Blockieren am Kommentar | Widget-Test und Notifier am Port (Fälle D) | P129b |
| P129e | Prüfseite für die Moderation mit den drei Listen, dazu E-447 im Meldeblatt | Widget-Test mit Fake (Fälle E) | P129a |
| P129f | Migration nach Abschnitt 5, als PR-Entwurf | pgTAP über die öffentlichen Funktionen (Fälle F) | D48 |
| P129g | Supabase-Adapter, Rechtstexte | derselbe Vertragssatz gegen den lokalen Stapel (Gate 5e) | P129b bis P129f |
| P130a | Bauteil Ortsfragen mit Fake auf beiden Seiten: Einwilligung, Antwort, Beleg, keine Antwort, Pause | Widget-Test, Notifier am Port | frei, P124 |
| P130b | Function `ask-place` mit fester Antwort | `node --test` an `AnswerModel` und `QuestionLedger`: ohne Beleg keine Antwort, Abbruch gibt zurück, Modell nie vom Gerät | frei |
| P130c | Fragensatz: 60 Fragen zu 10 Fakten mit erwarteten Antworten, davon 20, auf die es keine gibt. Bezahlter Lauf, geschätzt unter 2 $ für Haiku und Sonnet zusammen | Auswertung von Hand und je Modell | J155, J156, eigenes Ja vor dem Lauf |
| P130d | Migration, Budget, Kauf im Kiosk | pgTAP: gleichzeitige Reservierung am Budgetrand, Kauf doppelt gesendet | D49 |
| P130e | Adapter, Rechtstexte, Ortsblätter im Importwerkzeug | Vertragstest | P130a bis P130d |

**Rechtstexte dazu** (`docs/legal/`, danach juristisch prüfen): Datenschutz 5 (Kommentare, Benutzername öffentlich), neuer
Abschnitt 9.10 für den KI-Anbieter, 12 (Fristen), 13 (Alter), 14 (USA). Nutzungsbedingungen 4, 8 und 9: Regeln für Kommentare,
Begründung bei Entfernung, Widerspruch, KI-Antworten können falsch sein. In den Store-Angaben ändern sich Nutzerinhalte,
Altersfreigabe und Datenweitergabe.

## 8. Selbst gegrillt

- **Produkt: Wozu überhaupt Kommentare?** `feature-roadmap.md:42` verlangt einen klaren Zweck. Der beste, den ich finde:
  Ortskundige ergänzen („die Glocke läutet nur noch samstags“) und melden Fehler. Für „schön!“ gibt es das Herz.
- **Produkt: Leere Kommentarfelder wirken tot.** Stimmt. Bei null Kommentaren steht deshalb nur eine Zeile „Warst du dort?
  Erzähl, was dir aufgefallen ist.“, kein Kasten mit „0 Kommentare“.
- **Schummler: Ich lösche und schreibe neu.** Der Anspruch hängt an Konto und Fakt, es zahlt einmal. **Und mit fünf Konten oder
  veränderter App?** „Gesammelt“ lässt sich ohne Besuch eintragen (E-445). Coins gibt es deshalb nur nach geprüftem Besuch und
  nach Freigabe. Einen vorgetäuschten Standort erkennt das nicht, aber dann bringt schon das Sammeln selbst mehr als 2 Coins.
- **Schummler: Drei brave Kommentare, dann Müll.** Geht, bis zur ersten Meldung oder bis jemand die Liste „noch nicht angesehen“
  liest. Danach steht jeder neue Text wieder in der Prüfung.
- **Moderation: Zwei von uns entscheiden zugleich.** Die Zeile ist gesperrt, die zweite Entscheidung bekommt `40001` und sieht, was
  gilt.
- **Eltern: Jemand schreibt meinem Kind unter jede Geschichte.** Melden und Blockieren stehen an jedem Kommentar. Der Block wirkt
  sofort und überall, wo der Name steht.
- **Schummler: Ich breche die Antwort kurz vor dem Ende ab.** Die Function läuft zu Ende und bucht. Weil wir keine Antworten
  speichern, fragt dieselbe Kennung die KI genau ein weiteres Mal. Danach ist Schluss.
- **Eltern: Was liest mein Kind dort?** Die App ist laut Bedingungen ab 16. Kommentare sind geprüft, die KI kennt nur unsere
  Texte. Trotzdem sind 16- und 17-Jährige minderjährig, und Anthropic verlangt für Produkte mit Minderjährigen eigene
  Schutzmaßnahmen (J157).
- **Datenschutz: Was geht hinaus?** Frage, vorige Frage mit Antwort, unsere Texte, Sprache. Keine Kontonummer, keine IP-Adresse
  der Person, kein Standort. Der Anbieter löscht im Normalfall nach 30 Tagen, bei Verdacht auf Missbrauch bis zu zwei Jahre, und
  trainiert damit nicht ohne Erlaubnis. Im direkten Zugang gibt es keine Verarbeitung nur in der EU (J155).
- **Datenschutz: Dürfen wir Kommentare der KI zum Filtern geben?** Technisch leicht, aber es wäre eine neue Weitergabe. Deshalb
  nicht.
- **Stores:** Apple 1.2 will Filter, Melden, Blockieren und einen Kontakt, 5.1.2(i) die Erlaubnis vor der Weitergabe an eine
  fremde KI. Google Play will KI-Antworten in der App meldbar haben. Die EU-KI-Verordnung verlangt seit August 2026 den Hinweis,
  dass man mit einer KI spricht. Alles vier steht in Abschnitt 4.
- **Dairen: Schon wieder `service_role`?** Nur zwei Funktionen, wie bei P105. Ohne sie müsste die App selbst reservieren dürfen
  und käme an die Ortsblätter. Kein Tabellenrecht.
- **Dairen: Was, wenn niemand moderiert?** Dann bleibt alles wartend, nach außen passiert nichts. Das ist der Grund für die
  Prüfung vorab. Meldungen brauchen trotzdem eine Frist, die ihr einhaltet.
- **Schwer rückholbar** ist vor allem ein Satz: KI-Antworten kommen nur aus eigenen, belegten Texten. Er verdient später einen
  ADR.

## 9. Offene Fragen

- **J153 Wer sieht einen Kommentar ab wann?** (a) Erst nach Freigabe, vertraute Konten sofort. (b) Sofort, Prüfung nur bei
  Meldung. (c) Keine Kommentare, nur Herzen. **Empfehlung:** a. Einer von euch schaut einmal am Tag auf die Prüfseite. Kann das
  niemand, dann c.
- **J154 Wer darf schreiben, und bleiben die 2 Coins?** (a) Nur wer den Fakt gesammelt hat, 2 Coins nach Freigabe. (b) Jedes
  Konto, wie im Prototyp. (c) Ohne Coins. **Empfehlung:** a.
- **J155 Modell, Anbieter und Monatsbudget für Ortsfragen?** (a) Haiku 5.5 direkt bei Anthropic. (b) Sonnet 5.6, rund zwanzigmal
  so teuer. (c) Über Amazon Bedrock mit fester Region, etwa zehn Prozent Aufschlag und ein Vertrag mehr. Ob Haiku 5.5 dort in
  einer EU-Region läuft, ist nicht geprüft. **Empfehlung:** a mit 20 $ Grenze im Monat, nachdem der Fragensatz zeigt, dass Haiku
  reicht. Das sind laufende Kosten und eine Weitergabe in die USA, beides braucht dein ausdrückliches Ja.
- **J156 Woher kommt das Wissen?** (a) Ortsblätter aus der Fakten-Pipeline, geprüft wie Fakten, zuerst für die 50 Münchner. (b)
  Nur der Fakttext, dann bleibt vieles ohne Antwort. (c) Das Gedächtnis der KI wie im Prototyp, mit erfundenen Details als
  Risiko. **Empfehlung:** a. Das ist zusätzliche Arbeit in der Pipeline, ohne sie lohnt der Teil nicht.
- **J157 Fragen je Woche, und ab welchem Alter?** (a) 5 je Woche, 5 weitere für 300 Coins, ab 16 wie die ganze App, vorher
  juristisch geprüft. (b) Wie a, aber die Einwilligung verlangt „Ich bin mindestens 18“. (c) 10 Fragen für immer wie im
  Prototyp. **Empfehlung:** a. Sagt die Prüfung nein, dann b.
- **D48 Vertrag Kommentare:** Tabellen und Funktionen aus Abschnitt 5 so in Ordnung, samt Erweiterung von `content_reports`
  und `list_open_reports` und dem Anlass `comment_visible`, dessen Quelle Konto und Fakt ist? Und hängt sich das Aufräumen nach
  sechs Monaten später an den geplanten Lauf aus P105? **Empfehlung:** zweimal ja, als eigener PR-Entwurf.
- **D49 Vertrag Ortsfragen:** zwei Funktionen nur für `service_role`, der Schlüssel als Secret der Function, das Budgetschloss
  in der Datenbank, und das offizielle Paket `@anthropic-ai/sdk` mit fester Version in Deno? **Empfehlung:** ja. Das Paket
  bleibt hinter der Naht `AnswerModel`.

**Quellen, abgerufen am 23.12.2026:** platform.claude.com/docs (Preise, Modelle, Zitate, Datenstandort, Aufbewahrung),
privacy.claude.com, support.claude.com Artikel 9307344 (Minderjährige), Apple App Review Guidelines, Google-Play-Richtlinien zu
KI- und Nutzerinhalten. Zu Art. 50 der KI-Verordnung nur Kanzleitexte, der Gesetzestext gehört in die Rechtsprüfung.
