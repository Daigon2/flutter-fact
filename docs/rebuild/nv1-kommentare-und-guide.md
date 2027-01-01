# Kommentare, Herzen und Fragen zum Ort (P129, P130)

Stand 23.12.2026, am selben Tag von außen nachgeprüft. Die App-Seite der Kommentare (P129a bis P129e) ist gebaut, hinter dem
Schalter `comments`: was steht und was beim Bauen anders wurde, sagt Abschnitt 10. Die Ortsfragen stehen in
Abschnitt 11, ihr Teil in der Datenbank in Abschnitt 12. Pfade mit `pwa:` meinen `02_Frontend/app/` im Lese-Repo. Fälle, Tests und Texte in beiden Sprachen: `nv1-kommentare-faelle.md`.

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
| E-448 | **Unser Rahmen für Functions trägt keine Ortsfrage.** `_shared/http.ts` nimmt höchstens 2.048 **Byte** an, Rückfrage samt voriger Antwort sind gut 7.000. Er reicht das Token der Person nicht weiter, und `guestFunctionsProvider` in der App schickt gar keins mit. Jeden unerwarteten Fehler nennt er `upstream_down`. Der erste Entwurf wollte ihn unverändert nehmen. | `_shared/http.ts:55-95`, `supabase_providers.dart`, gelesen | Größe je Function, Anfragekopf an `answer`, neue Kürzel. In der App `EdgeFunctionCall` mit den Functions der angemeldeten Sitzung |
| E-449 | **Ein einziger Beleg deckte vier erfundene Sätze.** Der erste Entwurf zeigte jede Antwort, die irgendwo ein Zitat trägt. Die Schnittstelle liefert aber Blöcke mit und ohne Beleg im Wechsel und sichert nur zu, dass die Stelle im Dokument existiert, nicht, dass sie den Satz stützt. | Anthropic, Seite „Citations“, gelesen 23.12.2026 | Beleg je Satz, Zahlen werden verglichen, der Rest wird im Fragensatz gemessen |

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
| **belegt** | der Satz trägt mindestens ein Zitat aus Fakttext oder Ortsblatt, und seine Zahlen stehen in der zitierten Stelle | wahr |
| **Beleg** | der Absatz unserer Texte, auf den sich die Antwort stützt | Quelle (die fremde Seite dahinter) |
| **Vorrat** | freie Fragen der Woche plus gekaufte | Coins, und das Budget (unser Geld) |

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
| sichtbar | sichtbar | Moderation „angesehen“ | `approved_at`, offene Meldungen dazu werden geschlossen |
| gelöscht, mit offener Meldung | gelöscht | Moderation „angesehen“ | Meldung geschlossen, sonst nichts |
| gelöscht, mit offener Meldung | gelöscht | Moderation „entfernen“, mit Grund | `refused_at`, Meldung geschlossen |
| abgelehnt, entfernt | sichtbar | Moderation nach Widerspruch | `refused_at` wieder leer, Coins, falls noch nie gezahlt |
| wartend, sichtbar, abgelehnt, entfernt | gelöscht | die Person, jederzeit | Text weg, die Zeitpunkte bleiben |
| abgelehnt, entfernt | gelöscht | sechs Monate nach der Entscheidung | Text und Notiz weg |

Gelöscht ist das Ende. Jeder andere Zustand hat einen Weg hinaus. Jede andere Bewegung ist `40001`. Löscht jemand einen gemeldeten
Kommentar, bevor die Moderation ihn liest, bleibt die Abschrift in der Meldung, und „entfernen“ trägt nur noch `refused_at` ein:
wegräumen rettet kein Vertrauen. War die Meldung unbegründet, schließt „angesehen“ sie ohne Folgen. Weil gelöschte Zeilen ihre Zeitpunkte behalten, zählen auch frühere Freigaben weiter.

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
  erscheint nur, wenn der Fakt ein gültiges Ortsblatt hat. Vor dem Sammeln steht dort ein Hinweis statt des Feldes.
- **Einwilligung vor der ersten Frage:** „Hier antwortet eine KI. Deine Frage und unsere Texte zu diesem Ort gehen dafür an
  Anthropic in den USA. Schreib nichts Persönliches hinein.“ Mit „Einverstanden“ und „Lieber nicht“. Sie gilt für das Konto,
  also auch auf dem zweiten Gerät, und für genau diesen Wortlaut: ändert sich Anbieter oder Text, steigt die Fassung, und die
  App fragt neu. Wer sie in den Einstellungen widerruft, stellt keine Frage mehr. Eine Frage, die schon unterwegs ist, lässt
  sich nicht zurückholen, ihre Antwort erscheint noch. Gekaufte Fragen bleiben liegen, bis die Person wieder zustimmt.
- **Kennzeichnung:** über jeder Antwort steht „KI-Antwort“, darunter „Aus: Ortsblatt, Bau des Turms“ mit Link zur Quelle.
  Daneben „Antwort melden“ mit dem Satz, dass Frage und Antwort dabei an uns gehen.
- **Wahr bleiben:** die KI bekommt nur Fakttext und Ortsblatt als Dokumente mit eingeschalteter Zitierfunktion. Der Server prüft
  danach im Code, nicht mit einer Bitte im Prompt:
  1. Er zerlegt die Antwort in Sätze. Unbelegte Sätze am Anfang oder Ende („Gute Frage!“) fallen weg.
  2. Steht ein unbelegter Satz mittendrin, bleibt nichts übrig, oder enthält der Text einen Link, eine Mailadresse oder eine
     Telefonnummer, gibt es keine Antwort.
  3. Jede Zahl in Ziffern muss in der zitierten Stelle **desselben** Satzes stehen. 1488 aus einer Stelle, die 1468 nennt,
     fällt damit auf. „Vor 538 Jahren“ auch, obwohl es stimmt: lieber eine Antwort zu wenig.

  Keine Antwort heißt: „Dazu steht in unseren Texten nichts. Frag gern etwas anderes zu diesem Ort.“ Das kostet keine Frage. Ob
  ein Satz ohne Zahl zu seiner Stelle passt oder nur zur Hälfte belegt ist, kann der Code nicht sehen. Das misst der Fragensatz aus P130c.
- **Warum ein Ortsblatt nötig ist:** in vier gemessenen Datensätzen des Prototyps hat ein Fakt im Mittel 700 bis 1.000 Zeichen.
  Wer den Text gerade gelesen hat, fragt nach etwas, das nicht darin steht. Allein auf dieser Grundlage käme meist „steht nicht
  in unseren Texten“ (J156).
- **Sprache:** die KI antwortet in der Sprache der App, egal in welcher gefragt wurde. Gibt es das Ortsblatt nur in der
  Grundsprache des Fakts, bekommt sie dieses, und die Überschrift am Beleg bleibt in dessen Sprache.
- **Korrigiert, archiviert:** ein Ortsblatt gehört zu einer Fassung des Fakts. Wird der Fakt korrigiert, gilt es erst wieder nach
  neuer Freigabe, sonst widerspräche die KI dem neuen Text. Archivierte Fakten beantworten nichts mehr.
- **Fakten aus der Community:** ihr Text geht nicht an die KI, nur das Ortsblatt. Ein in einer Geschichte versteckter Befehl träfe
  sonst andere Leute. Ohne Ortsblatt keine Ortsfragen.
- **Vorrat:** 5 freie Fragen je Woche, 5 weitere für 300 Coins, höchstens zweimal je Woche. Die Woche beginnt Montag 0 Uhr in
  **einer** Zeitzone für alle (Einstellung, Start `Europe/Berlin`). Die Uhr des Handys oder die Stadt des Fakts würden zu
  doppelten Wochen einladen. Die App zeigt den Zeitpunkt in Ortszeit. Erst werden die freien verbraucht. Gekaufte verfallen
  nicht. Gezählt wird nur eine Frage mit Antwort (J157).
- **Rückfrage:** schickt genau das vorige Paar mit und ist eine eigene Frage.
- **Bremsen gegen Dauerfeuer:** 10 Versuche je Stunde und 20 in 24 Stunden, auch die ohne Antwort.
- **Verlorene Antwort:** App beendet, Funkloch, Zeitgrenze. Frage und Kennung liegen auf dem Gerät, das Feld bleibt gesperrt, bis
  „Noch einmal holen“ oder „Verwerfen“. Dieselbe Kennung fragt die KI neu und kostet nichts extra. Hatte der Server schon eine
  Antwort gebucht, geht das genau einmal.
- **Antwort bleibt** auf dem Gerät, je Fakt die letzte, höchstens 20. Der Prototyp warf sie beim Umblättern weg, bei einer
  bezahlten Antwort wäre das ärgerlich. Abmelden und Kontowechsel löschen sie. Auf dem Server liegt weder Frage noch Antwort,
  nur dass gefragt wurde. Ausnahme ist eine Meldung.
- **Gast:** Hinweis und Weg zur Anmeldung wie im Prototyp, die Frage bleibt als Entwurf stehen.
- **Budget leer oder Anbieter gestört:** „Die Ortsfragen machen gerade Pause. Deine Fragen bleiben dir.“ Der Kiosk verkauft dann
  keine. Er verkauft auch keine ohne Einwilligung, sonst kauft jemand etwas, das er nicht nutzen will.
- **Ende für immer:** stellen wir die Ortsfragen ein, bekommt jede Person für übrige gekaufte Fragen ihre Coins zurück, je Frage
  den gezahlten Anteil, aufgerundet. Abschnitt 7 der Nutzungsbedingungen sagt, dass wir nichts wegnehmen, was schon jemandem
  gehört.

**Lebenslauf einer Ortsfrage.** Eine Kennung kann mehrere Versuche haben. Jeder Versuch hat eine Nummer, damit das späte Ergebnis
des ersten nicht den zweiten abschließt.

| Von | Ereignis | Nach | Vorrat | Budget |
|---|---|---|---|---|
| neu | `begin` erlaubt es | reserviert | eine Frage zurückgelegt | Höchstpreis zurückgelegt |
| reserviert | Antwort belegt | beantwortet | eine Frage weg | tatsächlicher Preis |
| reserviert | nichts belegt, `refusal`, `max_tokens`, leer | ohne Antwort | zurück | tatsächlicher Preis |
| reserviert | Anbieter meldet einen Fehler | gescheitert | zurück | 0 |
| reserviert | Zeitgrenze, Verbindung weg | gescheitert | zurück | Höchstpreis, denn ob der Anbieter abrechnet, wissen wir nicht |
| reserviert | 2 Minuten ohne `finish` | gescheitert, ohne Lauf, nur gerechnet | zurück | Höchstpreis |
| gescheitert durch Ablauf | `finish` kommt doch noch | bleibt gescheitert | bleibt zurück | tatsächlicher Preis |
| ohne Antwort, gescheitert | dieselbe Kennung noch einmal | reserviert, nächster Versuch, in der jetzigen Woche | eine Frage zurückgelegt | Höchstpreis |
| beantwortet | dieselbe Kennung zum ersten Mal wieder | wird wiederholt | bleibt weg, nichts Neues | Höchstpreis |
| wird wiederholt | Antwort, auch eine leere | beantwortet, keine Wiederholung mehr | bleibt weg | tatsächlicher Preis |
| wird wiederholt | gescheitert | beantwortet, Wiederholung bleibt offen | bleibt weg | wie oben |
| reserviert, jünger als 2 Minuten | dieselbe Kennung | `55000 still running` | nichts | nichts |

Dass eine leere Wiederholung die Frage nicht zurückgibt, ist Absicht. Sonst fragte jemand erst richtig und dann mit derselben
Kennung Unsinn, und hätte alles umsonst.

| Zahl | Wert | Woher |
|---|---|---|
| Länge der Frage | 300 Codepunkte, mindestens 3 | zwei bis drei Sätze, eigener Vorschlag |
| Länge der Antwort | bis 120 Wörter verlangt, 1.200 Codepunkte Grenze | liest sich im Stehen |
| Ortsblatt | höchstens 12.000 Codepunkte, mit dem Fakttext zusammen 16.000 | hält den Preis klein |
| `max_tokens` | 1.500 | Nachdenken zählt mit, der Entwurf hatte 1.000 bei gerechneten 1.200 |
| Zeitgrenze Modell / Function / App | 20 / 35 / 40 Sekunden | jede Stufe länger als die innere |
| Reservierung | 2 Minuten | deutlich über der App-Grenze |
| Versuche | 10 je Stunde, 20 in 24 Stunden | mehr als 15 bezahlbare je Woche |
| Meldung | eine je Kennung, 500 Codepunkte Notiz | wie P84 |

### Kosten

Preise laut offizieller Preisliste, abgerufen am 23.12.2026, je Million Token Eingabe und Ausgabe: Haiku 5.5 0,10 und 0,50 $
(bis 100.000 Token Eingabe), Sonnet 5.6 2 und 10 $, Opus 5.6 4 und 20 $.

Annahmen, geschätzt und nicht gemessen. **Üblich:** halb volles Ortsblatt, Fakttext, Anweisung und Frage 4.000 Token, Antwort mit
kurzem Nachdenken 400. **Höchstpreis:** volles Ortsblatt mit Rückfrage 8.000, Ausgabe bis zur Grenze 1.500. Ein Monat hat 4,33
Wochen. Der erste Entwurf rechnete mit 2.600 bis 3.000 Token Eingabe und nannte das eine Obergrenze. Mit vollem Ortsblatt
stimmte das nicht.

| Modell | je Frage | 1.000 Nutzer, je 3 Fragen die Woche | 1.000 Nutzer, alle schöpfen 15 aus |
|---|---|---|---|
| **Haiku 5.5** | 0,06 bis 0,16 Cent | 8 bis 20 $ im Monat | 39 bis 101 $ |
| Sonnet 5.6 | 1,2 bis 3,1 Cent | 156 bis 403 $ | 779 bis 2.013 $ |
| Opus 5.6 | 2,4 bis 6,2 Cent | 312 bis 805 $ | 1.559 bis 4.027 $ |

20 $ im Monat reichen mit Haiku also mindestens für 12.900 Versuche, auch wenn jeder den Höchstpreis kostet. Tagesgrenze 2 $.
Beträge in US-Dollar und Cent, ohne Steuern. Zwischenspeichern beim Anbieter lohnt nicht: es spart nur, wenn binnen fünf Minuten
zwei Leute zum selben Fakt fragen.

**Drei Schlösser vor der Rechnung:** Monats- und Tagesbetrag in unserer Datenbank, darüber eine Ausgabengrenze beim Anbieter, und
Guthaben ohne automatisches Nachladen. Jeder Versuch legt seinen Höchstpreis zurück, bevor er hinausgeht. So überziehen auch
hundert gleichzeitige Fragen das Budget nicht. Die Grenze beim Anbieter antwortet mit Status **400**, nicht 429, und leeres
Guthaben mit 402. Beides ist eine Pause und keine kaputte Frage, siehe Abschnitt 5.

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
| `get_comment_news()`, `mark_comment_news_seen(p_fact_id, p_until)` | Konto | `server_time` und `stories[]` mit `fact_id`, `submission_id`, `count` je eigener Geschichte mit Neuem | `42501` |
| `list_comments_for_review(p_queue, p_cursor, p_limit)` | `moderator`, `admin` | `pending`, `reported`, `unchecked` oder `refused` (abgelehnt und entfernt, jüngste Entscheidung zuerst): Text oder Abschrift, Treffer der Liste, Fakt mit Titel, Benutzername, Zahl der Ablehnungen in 90 Tagen, offene Meldungen. Ohne E-Mail, ohne die Meldenden | `42501`, `22023` |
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

Seit dem 24.12.2026 gebaut, als Vorschlag. Diese Tabellen sagen, was gebaut ist; was dabei anders wurde und warum, steht in
Abschnitt 12.

| Tabelle | Spalten und Regeln |
|---|---|
| `private.place_sheets` | `fact_id`, `language_code`, `fact_revision` (gilt nur, solange sie `published_revision` gleicht), `sections jsonb` (Überschrift, Text, Name und Link der Quelle), zusammen höchstens 12.000 Codepunkte, mit dem Fakttext 16.000, `status`, `version` |
| `private.place_questions` | `operation_id`, `user_id`, `fact_id`, `kind` (`free`, `extra`), `state`, `attempt`, `repeated`, `week` (Beginn), Zeiten. **Kein Text**, auch keine Prüfsumme davon, denn kurze Fragen ließen sich erraten |
| `private.place_question_attempts` | `operation_id`, `attempt`, Beginn, Ende, Ergebnis, Token, `reserved_micro`, `cost_micro` (Millionstel Dollar). Ohne Konto und ohne Fremdschlüssel: diese Zeilen überleben das Löschen eines Kontos, sonst sänke damit das verbrauchte Budget. 13 Monate |
| `private.place_question_purchases` | `user_id`, Zeit, Fragen, gezahlte Coins, `questions_left`. Die Summe davon ist das Guthaben. Verbraucht wird die älteste zuerst, daraus folgt die Rückzahlung |
| `private.place_question_settings` | eine Zeile: `enabled`, `consent_version`, `timezone`, Wochenzahl, Paketgröße, Preis, Pakete je Woche, `model`, Preise je Million Token, Höchstwerte für Ein- und Ausgabe, Tages- und Monatsbudget, `paused_until`, `paused_reason` |
| `private.place_answer_reports` | Konto, Fakt, Kennung der Frage (eindeutig), Frage, Antwort, Grund, Notiz, Zustand. Text weg sechs Monate nach der Entscheidung, spätestens nach zwölf |
| `app.account_consents` | `user_id`, `kind`, `version`, `given_at`, `withdrawn_at`. Neue Zeile je Vorgang, damit sich die Einwilligung nachweisen lässt |

| Funktion | Wer | Zweck |
|---|---|---|
| `get_place_question_status(p_fact_id)` | alle | ohne Fakt (`null`) nur der Stand des Kontos, für den Schalter in den Einstellungen; `available`, `paused`, `consent_version`, `consent_given`, `collected`, `free_left`, `extra_left`, `renews_at`, `pack_size`, `pack_price`, `packs_left`, `server_time`. Für Gäste ohne die Zahlen |
| `set_consent(p_kind, p_version, p_given, p_operation)` | Konto | geben und widerrufen. Alte Fassung: `40001` |
| `begin_place_question(p_user, p_fact_id, p_language, p_operation)` | nur `service_role` | prüft und reserviert, liefert Versuch, Modell, Höchstwerte und Dokumente |
| `finish_place_question(p_operation, p_attempt, p_outcome, p_input_tokens, p_output_tokens)` | nur `service_role` | schließt genau diesen Versuch ab, zweimal gesendet ändert nichts. `p_outcome` ist `answered`, `unanswered`, `failed`, `unknown` oder `blocked` |
| `buy_place_questions(p_shown_price, p_operation)` | Konto | Coins und Gutschrift in einem Schritt, Muster `buy_cosmetic_item`. `40001` Preis geändert, `55000` zu wenig Coins, Pause oder keine Einwilligung, `54000` Wochengrenze |
| `report_place_answer(p_question, p_text, p_answer, p_reason, p_details, p_operation)` | Konto | nur zu einer eigenen beantworteten Frage und nur einmal. Frage und Antwort kommen vom Gerät und können gefälscht sein, sie sind ein Hinweis und kein Beweis |
| `list_place_answer_reports()`, `decide_place_answer_report(p_id, p_decision, p_operation)` | Moderation | `sheet_wrong`, `answer_wrong` oder `no_issue`. Eine Zeile auf der Prüfseite aus P129e |
| `get_place_question_health()` | Moderation | Verbrauch und Budget des Monats, Anteil ohne Antwort, Pause samt Grund |
| `save_editor_place_sheet`, `publish_place_sheet`, `get_editor_place_sheets` | Redaktion | Ortsblätter speichern, freigeben, lesen |
| `retire_place_questions(p_reason, p_operation)` | nur Dairen, von Hand | schaltet ab und zahlt übrige Fragen in Coins zurück, alles oder nichts, ein zweiter Lauf zahlt nichts |

**Reihenfolge in `begin_place_question`** und Fehler: Konto offen, sonst `42501`. Eingeschaltet und nicht in Pause, sonst `55000
paused`. Fakt veröffentlicht mit gültigem Ortsblatt, sonst `55000 no sheet`. Gesammelt, sonst `55000 fact not collected`.
Einwilligung in der gültigen Fassung, sonst `55000 consent required`. Zustand der Kennung (`still running`, `already answered`),
eine Kennung zu anderem Fakt oder Konto ist `22023`. Versuche, sonst `54000` mit Zeitpunkt im Detail. Vorrat, sonst `55000 no
questions left`. Budget, sonst `55000 paused`. Erst eine Sperre je Konto, dann eine für das Budget, immer in dieser Reihenfolge.
Ohne sie nähmen zwei Geräte dieselbe letzte Frage.

- **Vorrat** ist gerechnet: Wochenzahl minus beantwortete und gerade reservierte freie Fragen dieser Woche, nie unter null. Senkt
  jemand die Wochenzahl mitten in der Woche, nimmt das niemandem etwas weg, es kommt nur nichts dazu.
- **Aufbewahren:** wer wann zu welchem Fakt gefragt hat, brauchen wir für Woche, Wiederholung und Meldung. Jede Frage
  löscht alle Zeilen, die älter als 60 Tage sind, auch die anderer Konten. Mit einem geplanten Lauf (D48, D64) geht das auch ohne neue Frage.
- **Hingenommen:** wird der Fakt zwischen Buchung und Wiederholung archiviert oder korrigiert, gibt es die verlorene Antwort nicht
  mehr, und die Frage bleibt gezählt. Dafür müssten zwei seltene Dinge in derselben Minute passieren.
- **Budget** ist die Summe der Versuche von heute und diesem Monat, laufende mit `reserved_micro`.
- **`blocked`** heißt: der Anbieter lehnt uns ab (400, 401, 402, 403, 404, oder 429 mit `enforced_spend_limit_reached`). Dann
  steht `paused_until` für 15 Minuten, damit weder Kiosk noch App weiter anbieten, was nicht geht. Der Grund steht in
  `get_place_question_health()`, denn protokolliert wird nichts und sonst merkte es niemand.
- **Konto löschen:** `erase_closed_account` löscht Fragen, Guthaben, Käufe, Einwilligungen und Meldungen. Läuft gerade eine Frage,
  findet `finish` nur noch den Versuch und bucht dessen Preis.
- **`begin_place_question` gehört nicht in die Hand der App**, sonst liest jemand damit alle Ortsblätter aus.

### Edge Function `ask-place`

`POST {fact_id, language, question, previous?, operation_id}` mit dem Token der Person, höchstens 8.192 Byte. Ablauf: Form prüfen,
Token bei `/auth/v1/user` prüfen (Gast und anonyme Sitzung abweisen), `begin`, Modell fragen, Beleg prüfen, `finish`, antworten.
Modell, Anweisung und Budget stehen auf dem Server. Erfolg ist immer Status 200 mit `{outcome: "answered", sentences, sources,
status}` oder `{outcome: "unanswered", status}`, damit „keine Antwort“ kein Fehler ist. `status` erspart der App die zweite Frage
nach dem Vorrat.

| Kürzel | Status | Wann |
|---|---|---|
| `sign_in_required` | 401 | kein oder abgelaufenes Token, Gast, geschlossenes Konto |
| `consent_required` | 403 | keine Einwilligung oder alte Fassung |
| `not_collected`, `no_sheet` | 409 | Fakt fehlt in der Sammlung, Ortsblatt fehlt oder gilt nicht mehr |
| `no_questions_left`, `still_running`, `already_answered` | 409 | siehe Lebenslauf |
| `limit_reached` | 429 | zu viele Versuche, mit `retryAfter` |
| `paused` | 503 | ausgeschaltet, Budget leer, Anbieter lehnt uns ab |
| `upstream_down` | 502 | Anbieter gestört oder zu langsam, die Frage ist zurück |

- **Aufruf:** `claude-haiku-5-5`, `output_config.effort: "low"`, `max_tokens: 1500`. Fakttext und jeder Abschnitt des Ortsblatts
  sind je ein Dokument als Klartext mit `citations: {enabled: true}`, die Schnittstelle teilt sie selbst in Sätze. Alle Dokumente
  müssen es eingeschaltet haben. Zitate und erzwungenes JSON schließen sich aus (400), und eine Bitte um JSON im Prompt senkt die
  Zahl der Zitate. `title` und `context` sind nicht zitierbar, dort steht deshalb nichts, was als Beleg gelten soll.
- **Nicht mitschicken:** `temperature`, `top_p`, `top_k`, eine vorgeschriebene Antwort oder `fallbacks`. Haiku 5.5 lehnt jedes
  davon mit 400 ab.
- **Antwort lesen:** nach `type`, nie nach Position, denn sie beginnt oft mit einem leeren `thinking`-Block. Nur `end_turn` zählt.
  `refusal`, `max_tokens` und alles Unbekannte heißt keine Antwort.
- **Satz für Satz:** Grenzen kommen aus `Intl.Segmenter`, dazu eine feste Liste von Abkürzungen (St., Nr., Dr., ca., Jh., v. Chr.,
  z. B.) und Ordnungszahlen vor Kleinwort, Monat oder Jahrhundert. Ein Block mit Zitat in
  einem Satz genügt nicht als Beleg (E-492), was stattdessen gilt, steht in Abschnitt 11. Trennt sie zu oft, gibt es keine Antwort,
  also irrt sie zur sicheren Seite. Tausenderpunkte zählen beim Vergleich der Zahlen nicht, Dezimalkommas schon (E-491).
- **Zeit und Wiederholung:** das Paket wiederholt von sich aus zweimal, auch nach einer Zeitgrenze. Aus 20 Sekunden würde so eine
  Minute und aus einem Preis drei. Deshalb `maxRetries: 0`, `timeout: 20000` und `logLevel: "off"`, denn auf der Stufe `debug`
  schreibt es Fragen und Antworten ins Protokoll.
- **`finish`** wird bei einem Fehler einmal wiederholt. Klappt es nicht, bekommt die Person ihre Antwort trotzdem, und die
  Reservierung läuft ab. Der ganze Ablauf hängt an `EdgeRuntime.waitUntil`. Ob eine Function weiterläuft, wenn das Handy die
  Verbindung schließt, sagt die Dokumentation von Supabase nicht. Darauf verlässt sich hier nichts, der Ablauf nach zwei Minuten
  fängt es auf.
- **Eingeschleuste Befehle:** Frage und voriges Paar gehen als JSON in **einer** Nachricht der Person hinaus, nie als Anweisung und
  nie als Aussage der KI. Eine gefälschte vorige Antwort ist damit nur ein Zitat der Person. Die KI hat keine Werkzeuge, kein
  Geheimnis und keine fremden Daten. Im schlimmsten Fall überlistet jemand seine eigene Antwort, und auch die muss durch die
  Prüfung je Satz. Unsere eigenen Texte sind der gefährlichere Weg, denn sie träfen alle: nur freigegebene Ortsblätter, keine
  Texte aus der Community, und das Importwerkzeug weist unsichtbare Zeichen (Liste aus P129) zurück.
- **Was hinausgeht:** Frage, voriges Paar, unsere Texte, Sprache. Keine Kennung der Person, auch nicht im Feld `metadata`.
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
  Future<PlaceQuestionResult> ask(PlaceQuestion question); // Fakt, Text, Sprache, voriges Paar, operationId
  Future<void> setConsent(int version, {required bool given, required String operationId});
  Future<PlaceQuestionStatus> buyPack({required int shownPrice, required String operationId});
  Future<void> report(PlaceAnswer answer, ReportReason reason, {String? details, required String operationId});
}
```

Beide Module sind tief: hinter `post` liegen Vertrauen, Wortliste, Grenzen und Coins, die App lernt nur den Zustand kennen.
Jeder Port hat von Anfang an zwei Adapter, Supabase und Fake, die Naht ist also echt. In der Edge Function gibt es zwei weitere
Nähte: `AnswerModel` (Anthropic und eine feste Antwort für Tests, später vielleicht ein anderer Anbieter) und `QuestionLedger`
(`begin`, `finish`). Das Paket des Anbieters steht nur in `index.ts`, damit `node --test` den Rest ohne es ausführt, wie heute bei
`walking_route.ts`. Die Prüfung der Belege ist eine reine Funktion `supportedAnswer(blocks, documents)`.

- **Fehler** sind ein `CommentFailure` mit einem Grund aus der Liste in Abschnitt 5, dazu `offline`, `unclear` (Zeitgrenze oder
  Verbindung mitten im Aufruf weg) und `notAvailableYet` (`PGRST202`, die Migration fehlt). Beim letzten fehlt der Abschnitt, die
  App zeigt keinen Fehler. Einen unbekannten Zustand oder Grund aus einem neueren Server zeigt sie als „Wird noch geprüft“
  beziehungsweise ohne Grund.
- **Wo die offenen Antworten sitzen:** J153 ist `review_mode`, J154 sind `write_rule` und die Belohnungsregel. Die App kennt nur
  `state`, `can_comment` und `coins_possible`. „Nur Herzen“ (J153 c) ist `comments_enabled = false`, darum tragen Herz und
  Kommentar getrennte Schalter.
- **Ortsfragen, offene Antworten:** J155 sind `model`, Preise und Budget in den Einstellungen und der Adapter hinter
  `AnswerModel`. J156 ist, ob es zu einem Fakt ein Ortsblatt gibt. J157 sind Wochenzahl, Paket, Preis und die Fassung der
  Einwilligung. „10 für immer“ (J157 c) braucht als Einziges eine zweite Zählweise, sie sitzt allein in der Funktion für den Vorrat.
- **Ortsfragen, Einbau:** `EdgeFunctionCall` mit den Functions der angemeldeten Sitzung, nicht `guestFunctionsProvider`, und 40
  statt 15 Sekunden. Für den Kauf das Muster aus `kiosk_providers.dart` mit gemerkter Kennung. Entwurf, offene Frage und letzte
  Antworten sind Schlüssel des Kontos in `accountScopedKeys`.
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
| P129e | Prüfseite für die Moderation mit den vier Listen, dazu E-447 im Meldeblatt | Widget-Test mit Fake (Fälle E) | P129a |
| P129f | Migration nach Abschnitt 5, als PR-Entwurf | pgTAP über die öffentlichen Funktionen (Fälle F) | D48 |
| P129g | Supabase-Adapter, Rechtstexte | derselbe Vertragssatz gegen den lokalen Stapel (Gate 5e) | P129b bis P129f |
| P130a | Bauteil Ortsfragen mit Fake auf beiden Seiten: Einwilligung, Antwort, Beleg, keine Antwort, verlorene Antwort, Pause, Gast, Melden | Vertragssatz und Notifier am Port, Widget-Test (Fälle G) | frei, P124 |
| P130b | Function `ask-place` mit fester Antwort, dazu E-448 in `_shared/http.ts` | `node --test` an `supportedAnswer`, `AnswerModel` und `QuestionLedger` (Fälle H) | frei |
| P130c | Fragensatz: 60 Fragen zu 10 Fakten mit erwarteten Antworten, davon 20, auf die es keine gibt, und 10 Versuche zu überlisten. Bezahlter Lauf, geschätzt unter 2 $ für Haiku und Sonnet zusammen | von Hand je Modell, Schwellen in Fälle K | J155, J156, eigenes Ja vor dem Lauf |
| P130d | Migration nach Abschnitt 5, als PR-Entwurf | pgTAP über die öffentlichen Funktionen (Fälle I) | D49 |
| P130e | Supabase-Adapter, Rechtstexte, Ortsblätter im Importwerkzeug, Kauf im Kiosk, zwei Zeilen auf der Prüfseite | derselbe Vertragssatz gegen den lokalen Stapel, Widget-Test Kiosk (Fälle J) | P129e, P130a bis P130d |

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
- **Schummler: Ich breche die Antwort kurz vor dem Ende ab.** Bucht die Function noch, fragt dieselbe Kennung die KI genau ein
  weiteres Mal. Bucht sie nicht mehr, war es eine Frage, die niemand gesehen hat. **Und wenn ich beim zweiten Mal etwas anderes
  frage?** Das geht, wir speichern den Text nicht und können es nicht merken. Mit veränderter App werden aus 15 Fragen so 30, das
  kostet uns je Konto höchstens 10 Cent im Monat zusätzlich, und 20 Versuche in 24 Stunden bleiben die Grenze.
- **Schummler: Neues Konto, wieder fünf.** Geht. Jeder Fakt will erst gesammelt sein, und das Budget deckelt alle zusammen. Dass
  dann ehrliche Leute in der Pause stehen, ist der Preis der harten Grenze. `get_place_question_health()` zeigt es.
- **Produkt: Zu streng, dann kommt nie eine Antwort.** Möglich, deshalb misst P130c auch, wie viele gute Antworten die Prüfung
  verwirft. Sind es mehr als 15 von 100, kommt zuerst das größere Modell dran. Hilft das nicht, wird die Regel für Zahlen vor dem
  Start neu entschieden, nicht danach.
- **Produkt: Verrät die KI die Rätsel?** Nur, was in unseren Texten steht, und die hat man da schon gelesen. Das Ortsblatt nennt
  keine Lösung, das gehört in seine Freigabe.
- **Eltern: Was liest mein Kind dort?** Die App ist laut Bedingungen ab 16. Kommentare sind geprüft, die KI kennt nur unsere
  Texte. Trotzdem sind 16- und 17-Jährige minderjährig. Anthropic erwartet für Produkte mit Minderjährigen eigene
  Schutzmaßnahmen, einen sichtbaren Satz zum Jugendschutz auf der Website und den Hinweis auf die KI, und prüft das stichprobenartig
  (J157). Schreibt ein Kind in Not dort hinein, bekommt es „Dazu steht in unseren Texten nichts“. Ob stattdessen eine
  Notrufnummer erscheinen soll, gehört in dieselbe Prüfung.
- **Datenschutz: Was geht hinaus?** Frage, vorige Frage mit Antwort, unsere Texte, Sprache. Keine Kontonummer, keine IP-Adresse
  der Person, kein Standort. Der Anbieter löscht binnen 30 Tagen. Schlägt seine Missbrauchserkennung an, behält er Frage und
  Antwort bis zu zwei Jahre und die Einstufung bis zu sieben. Er trainiert damit nicht ohne Erlaubnis. Im direkten Zugang gibt es
  keine Verarbeitung nur in der EU (J155).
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
  so teuer. (c) Dasselbe Modell mit Verarbeitung in der EU, über Amazon Bedrock oder Google Cloud, zehn Prozent Aufschlag und ein
  Vertrag mehr. Beide haben EU-Endpunkte und führen Haiku 5.5, ob beides zusammen geht, steht nur in ihrer Konsole.
  **Empfehlung:** a mit 20 $ Grenze im Monat und 2 $ am Tag, nachdem der Fragensatz zeigt, dass Haiku
  reicht. Das sind laufende Kosten und eine Weitergabe in die USA, beides braucht dein ausdrückliches Ja.
- **J156 Woher kommt das Wissen?** (a) Ortsblätter aus der Fakten-Pipeline, geprüft wie Fakten, zuerst für die 50 Münchner. (b)
  Nur der Fakttext, dann bleibt vieles ohne Antwort. (c) Das Gedächtnis der KI wie im Prototyp, mit erfundenen Details als
  Risiko. **Empfehlung:** a. Das ist zusätzliche Arbeit in der Pipeline, ohne sie lohnt der Teil nicht.
- **J157 Fragen je Woche, und ab welchem Alter?** (a) 5 je Woche, 5 weitere für 300 Coins, ab 16 wie die ganze App, vorher
  juristisch geprüft. (b) Wie a, aber die Einwilligung verlangt „Ich bin mindestens 18“. (c) 10 Fragen für immer wie im
  Prototyp. **Empfehlung:** a. Sagt die Prüfung nein, dann b. Dazu gehört: stellen wir den Dienst ein, gibt es für übrige
  gekaufte Fragen die Coins zurück.
- **D48 Vertrag Kommentare:** Tabellen und Funktionen aus Abschnitt 5 so in Ordnung, samt Erweiterung von `content_reports`
  und `list_open_reports` und dem Anlass `comment_visible`, dessen Quelle Konto und Fakt ist? Und hängt sich das Aufräumen nach
  sechs Monaten später an den geplanten Lauf aus P105? **Empfehlung:** zweimal ja, als eigener PR-Entwurf.
- **D49 Vertrag Ortsfragen:** Tabellen und Funktionen aus Abschnitt 5, davon zwei nur für `service_role`, der Schlüssel als
  Secret der Function, das Budgetschloss in der Datenbank, die Rückzahlung `retire_place_questions`, und das offizielle Paket
  `@anthropic-ai/sdk` mit fester Version in Deno (unterstützt ab Deno 1.28)? **Empfehlung:** ja. Das Paket bleibt hinter der Naht
  `AnswerModel`. Der Schlüssel bekommt beim Anbieter einen eigenen Arbeitsbereich mit eigener Ausgabengrenze.

**Quellen, abgerufen am 23.12.2026:** platform.claude.com/docs (Preise, Modelle, Zitate, Fehler, Grenzen, Datenstandort,
Aufbewahrung, Paket für TypeScript, Bedrock, Google Cloud), supabase.com/docs (Functions: Grenzen, Hintergrundarbeit),
privacy.claude.com, support.claude.com Artikel 9307344 (Minderjährige), Apple App Review Guidelines, Google-Play-Richtlinien zu
KI- und Nutzerinhalten. Zu Art. 50 der KI-Verordnung nur Kanzleitexte, der Gesetzestext gehört in die Rechtsprüfung.

## 10. Kommentare: was gebaut ist (P129a bis P129e, 23.12.2026)

Alles hinter `NEW_FEATURES=comments`. Ist der Schalter aus, gibt es keinen Knopf, keine der beiden Seiten und keine Anfrage
(`test/app/comments/comments_wiring_test.dart`, gegen die ganze App). Der Fake hält den Vertrag aus Abschnitt 4 und 5;
`test/features/comments/comment_contract.dart` ist so geschrieben, dass P129g denselben Satz gegen den lokalen Stapel laufen
lässt. Der Supabase-Adapter ist da und gegen erfundene Antworten geprüft, gegen einen echten Server noch nie.

**Formen, auf die sich der Adapter verlässt.** Für P129f genauso bauen oder hier ändern:

- Lesende Funktionen liefern das Objekt direkt, schreibende in `{"data": {…}}` wie `report_content`.
- `can_comment.reason` benutzt dieselben Namen wie `message` bei `post_comment`.
- Zeile in `items[]` und `mine[]`: `id, text, language, state, created_at, visible_at, is_mine, username, is_author, reason, note`.
- Zeile in `get_my_comments`: `id, fact_id, titles {de, en}, text, state, created_at, reason, note`, Hülle `items[], next_cursor`.
- Zeile in `list_comments_for_review`: `id, text, reported_text, language, state, created_at, fact_id, fact_title, username,
  hits[], recent_refusals, open_reports`.

**Beim Bauen entschieden**, nach der Regel aus `refine-feature`:

| Lage | Entscheidung | Warum |
|---|---|---|
| Widerspruch gegen eine Ablehnung | vierte Liste „Abgelehnt“ (`refused`) mit „Doch zeigen“ | mit drei Listen hatte `restore` keinen Ort: niemand käme an einen abgelehnten Kommentar wieder heran |
| gemeldet, dann von der Person gelöscht, Meldung unbegründet | „Angesehen“ schließt die Meldung | sonst gäbe es nur „Entfernen“, und das kostet ein harmloses Konto sein Vertrauen |
| neue Kommentare in „Meine Geschichten“ | der Hinweis nennt auch `submission_id` | die Liste kennt nur Einreichungen, nicht die Fakten daraus |
| Verfasserin hat ihre Geschichte nie gesammelt | Feld und Kommentare stehen auch auf der Seite der eigenen Geschichte | auf der Akte sähe sie aus der Ferne nur den ersten Absatz und keine Kommentare |
| Hinweis gesehen | sobald die Kommentare der Geschichte geladen sind, egal auf welcher der beiden Seiten | |
| Gastherzen beim Anmelden, eines gibt es im Konto schon (C3) | wird trotzdem geschickt, der Server ändert nichts | der Vertrag kennt keine Liste der eigenen Herzen |
| Verbindung gescheitert | „Kein Netz“ nur, wenn die Anfrage das Handy nachweislich nie verließ (Name nicht aufgelöst, Verbindung abgelehnt, Netz nicht erreichbar) oder der Server mit einem Fehler geantwortet hat. Abgerissen, Zeitgrenze, Status 502 und 504, unlesbare Antwort: „unklar“ | sonst schickte jemand denselben Text ein zweites Mal mit neuer Kennung |
| noch einmal senden, wieder kein Netz | bleibt gesperrt | der Ausgang des ersten Versuchs ist weiter offen |
| 20 Entwürfe voll | einer mit offenem Ausgang fällt zuletzt weg | er trägt die Kennung |
| Benutzername gewählt, Antwort verloren | beim nächsten Versuch fragt die App nach dem eigenen Namen und nimmt ihn | `set_username` lehnt den zweiten Versuch mit `55000` ab |
| „Meine Kommentare“ ohne Netz | der Eintrag im Profil steht trotzdem da | sonst fehlte bis zum nächsten Start der einzige Weg zum eigenen Text |
| Kommentar unter einer archivierten Geschichte | ohne angefangenen Text fehlt das Feld ganz, mit einem steht er gesperrt da | |
| Satz beim Blockieren | nennt Kommentare nur, wenn der Schalter an ist | in Version 1 gibt es keine |

**Was fehlt, bis es an gehen kann:** die Migration (P129f, D48), der Vertragssatz gegen den lokalen Stapel und die Rechtstexte
(P129g), die vier Punkte „Von Hand“ aus `nv1-kommentare-faelle.md`, und J153 und J154. Dazu ein Satz bei der Registrierung:
unter dem Namensfeld steht „Sichtbar in der Rangliste“, mit Kommentaren steht der Name auch dort.

## 11. Ortsfragen: was gebaut ist (P130a und P130b, 23.12.2026)

Die App-Seite steht hinter `NEW_FEATURES=ai-guide`. Ist der Schalter aus, gibt es kein Bauteil, keine Zeile in den Einstellungen und
keine Anfrage (`test/app/place_questions/place_questions_wiring_test.dart`, gegen die ganze App). Auch mit Schalter zeigt sie noch
nichts, denn der Weg zum Server kommt erst mit P130e. Geprüft ist sie gegen einen Fake im Speicher. Sein Vertragssatz
(`place_question_contract.dart`, G17) ist so geschrieben, dass P130e ihn gegen den lokalen Stapel laufen lassen kann.

Die Function `ask-place` ist fertig und mit `node --test` geprüft, aber nirgends eingespielt. Kein Anbieter wurde je gefragt, es gab
keinen Schlüssel und keine Kosten. Die Antworten der Claude-Schnittstelle in den Tests sind nach der Dokumentation selbst
geschrieben. `index.ts`, die einzige Datei mit dem echten Paket, ist hier weder übersetzt noch gestartet worden, weil Deno fehlt.

**Formen, auf die sich die Function verlässt.** Für P130d genauso bauen oder hier ändern:

- `begin_place_question` liefert `{attempt, model, max_output_tokens, documents: [{kind, heading, text, language, source_name,
  source_url}]}`. `kind` ist `fact` oder `sheet`. Bei einem Fakt aus der Community fehlt der Fakttext schon hier, die Function kann
  das nicht erkennen.
- `finish_place_question` liefert den Stand wie `get_place_question_status`. Tokenzahlen dürfen `null` sein.
- `54000` trägt den Zeitpunkt als ISO-Text im Detail.
- `get_place_question_status(null)` gibt den Stand des Kontos ohne Fakt. Das fehlte im ersten Vorschlag.
- Antwort an die App: `{outcome: "answered", sentences: [{text, sources: [Nummer]}], sources: [{kind, heading, language, name, url}],
  status}` oder `{outcome: "unanswered", status}`. `status` darf `null` sein, dann fragt die App selbst nach.

**Was ein Satz braucht, damit er stehen bleibt.** Ein Block mit Zitat muss ganz in ihm liegen; einer, der über zwei Sätze reicht,
zählt für keinen von beiden. Die zitierte Stelle muss wörtlich in unserem Dokument stehen. Zahlen, Einheiten, Verneinungen und
erkennbare Namen müssen zu ihr passen, und Wörter außerhalb der zitierten Blöcke müssen in ihr vorkommen oder Füllwörter sein. Sind
Antwort und Stelle in derselben Sprache, muss außerdem ein Drittel der übrigen Wörter übereinstimmen, sonst zitiert ein Gedicht
irgendetwas. Ein Satz ohne Beleg fällt am Anfang und am Ende weg. Steht er in der Mitte oder passt ein belegter Satz nicht zu seiner
Stelle, gibt es gar keine Antwort.

**Was die Prüfung nicht kann**, und was P130c deshalb messen muss: ein falsches Verb, vertauschte Rollen oder zwei vertauschte
Jahreszahlen aus derselben Stelle, und ein einzelner erfundener deutscher Name ohne ankündigendes Wort davor.

**Funde beim Bauen**

- **E-490:** eine halbe Ersatzzeichen-Folge in der Frage ist gültiges JSON, aber kein gültiger Text. Der Anbieter hätte mit 400
  geantwortet, wir hätten das als `blocked` gelesen, und **eine Person hätte die Ortsfragen für alle 15 Minuten lang abschalten
  können**. Die Function weist solche Fragen jetzt ab, die App lässt die Hälften weg.
- **E-491:** „Kommas zählen beim Vergleich nicht“ machte aus 1,5 eine 15. Dezimalkommas zählen jetzt.
- **E-492:** „belegt, wenn ein Block mit Zitat in ihm liegt“ ließ halb belegte Sätze durch und Blöcke, die zwei Sätze umfassen.
- **E-493:** die Zeichenpositionen im Zitat zählen womöglich anders als JavaScript. Die Stelle wird deshalb nach ihrem Wortlaut
  gesucht.
- **E-494:** eine englische Antwort auf ein deutsches Ortsblatt lässt sich nur an Zahlen, Daten und Namen prüfen. Fehlt all das im
  Satz, gibt es keine Antwort. Englische Fragen gehen deshalb öfter leer aus, bis das Ortsblatt in beiden Sprachen da ist (J167).

**Beim Bauen entschieden**, nach der Regel aus `refine-feature`:

| Lage | Entscheidung | Warum |
|---|---|---|
| Kennung einer Frage | dieselbe, solange der Ausgang offen ist, sonst eine neue. Beim zweiten Versuch schließen nur `no_sheet`, `not_collected`, `no_questions_left`, `already_answered` und 400 ab | jeder andere Grund sagt nur etwas über den zweiten Versuch, der erste kann gezählt haben |
| Frage offen, zweiter Versuch gestört | „unterwegs verloren“ bleibt stehen, nie „wurde nicht gezählt“ | das wüsste die App nicht |
| „Verwerfen“ | Feld ist leer und frei | |
| neue Fassung der Einwilligung, die diese App nicht kennt (G4) | Satz, dass die App ein Update braucht, ohne „Einverstanden“ | den Text liefert die App. Sonst stimmte jemand einem Text zu, den er nie gesehen hat |
| Stand unbekannt | nichts geht hinaus | ohne ihn weiß die App nicht, ob eine Einwilligung da ist |
| Gast mit gesammelter Geschichte | Feld und Kasten „Anmelden“; bricht er ab, bekommt das nächste Konto seinen Text nicht | |
| gesammelt, aber noch nicht abgeglichen | eigener Satz mit „Noch einmal“ | „Sammle sie zuerst“ wäre falsch |
| Vorrat | steht unter dem Feld, nicht in der Überschrift wie im Prototyp | bei großer Schrift passt beides nicht nebeneinander |
| Weg zum Kiosk | nur wenn keine Frage mehr da ist und diese Woche noch ein Paket verkauft wird. Bis P130e hat der Kiosk kein Angebot | |
| Zeitpunkt bei „zu viele“ | Uhr des Geräts plus `retryAfter`, aufgerundet auf Minuten; der Wochentag kommt vom Server | |
| Schalter in den Einstellungen | fehlt für Gäste und solange es die Funktion nicht gibt. Ein erteiltes Ja bleibt immer widerrufbar | |
| kein Ortsblatt mehr oder kein Netz | letzte Antwort und offene Frage bleiben lesbar | |
| Tipp neben das Feld im Buch | blättert nicht um | die Seite blättert sonst auf jeden Tipp |

**Für P130e:** eine Antwort mit Status 5xx ohne unser eigenes `error` heißt „unklar“ und behält die Kennung. Mit `upstream_down` ist die
Frage zurück, und die nächste bekommt eine neue.

**Was fehlt, bis es an gehen kann:** die Messung mit echten Antworten (P130c, braucht Janeks Ja), die Migration (P130d, D49), der
Adapter, der Kauf im Kiosk, die Prüfseite, das Werkzeug für Ortsblätter und die Rechtstexte (P130e), dazu die vier Punkte „Von
Hand“ aus `nv1-kommentare-faelle.md`.

**Zwei Dinge für Janek.** J167: gibt es Ortsblätter von Anfang an auf Deutsch und Englisch? Empfehlung: ja, wegen E-494. Und beim
Satz „Noch einmal holen kostet nichts“ stimmt eine Kleinigkeit nicht: kam die Frage nie an, zählt sie beim zweiten Mal ganz
normal. „Noch einmal holen zählt nicht doppelt“ träfe es immer.

## 12. Ortsfragen: der Teil in der Datenbank (P130d, 24.12.2026)

Gebaut als Vorschlag D49, nicht angenommen und nirgends eingespielt: `supabase/migrations/20261223160000_place_questions.sql`, Text
für Dairen in `p130d-vorschlag-ortsfragen.md`. Die Fälle I1 bis I15 stehen in `99_ortsfragen.test.sql`. Dazu lief `ask-place` zum
ersten Mal wirklich, auf dem lokalen Stapel und mit fester Antwort. Eine KI wurde nicht gefragt.

**E-578: `ask-place` startete nicht.** `fact_id as number <= 0` liest Node als Vergleich, die Edge Runtime als Anfang einer
Typangabe. Jede Anfrage hätte `BOOT_ERROR` ergeben, bei 113 grünen Tests. Jetzt stehen Klammern da, und ein Test sucht nach dem
Muster. Die Lehre: eine Function gilt erst als fertig, wenn sie einmal in der Edge Runtime geantwortet hat.

**Anders als geplant**

- **Kein eigenes Guthaben.** Es ist die Summe der übrigen gekauften Fragen. Zwei Zahlen für dasselbe könnten nur voneinander abweichen.
- **Ein Weg für Ortsblätter.** Der Plan hatte nur die Tabelle, ohne Prüfung und Protokoll. Speichern macht ein veröffentlichtes Blatt
  wieder zum Entwurf. Unsichtbare Zeichen werden abgewiesen, denn darin ließe sich ein Befehl an die KI verstecken.
- **Das Blatt nennt seine Quellen selbst.** Es darf mehr nutzen als der Fakt, und nach einer Korrektur haben dessen Quellen neue Kennungen.
- **Aufgeräumt wird für alle.** Sonst blieben die Zeilen derer liegen, die nie wieder fragen.
- **Eine Meldung nimmt genau das Blatt zurück, das geantwortet hat.** Ist es inzwischen verbessert, bleibt es stehen.
- `finish` liefert nach dem Löschen des Kontos `null` und bucht nur noch den Preis.
- `available` verlangt ein Blatt in der Grundsprache des Fakts. Nur ein englisches reicht nicht, sonst stünde das Feld für deutsche
  Leser da und führte zu „kein Ortsblatt“.

**Offen:** Dairens Ja (D49, D63, D64), Janeks Ja zu einer echten KI (J155), die Messung (P130c) und P130e.
