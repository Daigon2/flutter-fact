# P111 Name an der Geschichte und Münzen für die Freigabe

Stand 23.12.2026. App-Teil zu P108, dazu E-283 (Rechtstexte). Keine Migration, kein neues
Paket. Der Server aus P108 ist seit dem 23.12.2026 live.

## 1. Was man sieht

| Wo | Was |
|---|---|
| Creator, Vorschau | Karte „Mit meinem Namen“ mit Schalter, ab Werk aus. Ein Schildchen wechselt zwischen „Ohne Namen“ und „Erzählt von anna_9“, die Vorschau darüber zeigt die Zeile sofort mit. |
| Creator, Vorschau | „50 Münzen, wenn jemand aus der Redaktion deine Geschichte freigibt. Für selbst freigegebene gibt es keine.“ Der Betrag kommt vom Server. |
| Eigene Geschichte, nach der Freigabe | derselbe Schalter, gilt sofort |
| Eigene Geschichte, in Prüfung | die Zeile mit dem Namen, wenn er gewählt ist, aber kein Schalter |
| Fakt-Seite und Leser im Reisebuch | „Erzählt von …“ unter dem Titel, wenn der Server einen Namen nennt. Sonst nichts, auch kein „anonym“. |

Gäste sehen im Creator den Weg zur Anmeldung und nichts davon. Die Namen an fremden
Geschichten sehen sie, denn die liefert der Server auch ohne Konto.

## 2. Vertrag, wie die App ihn benutzt

| Aufruf | Verhalten |
|---|---|
| `get_story_terms()` | Geladen, sobald der Creator aufgeht, und auf der Seite einer eigenen Geschichte. Fehler, `PGRST202`, unlesbare Werte und Gäste zählen gleich: kein Betrag und kein Schalter, außer der Name ist schon eingeschaltet (Abschnitt 3). Ging es schief, fragt der Schritt zur Vorschau einmal nach. |
| `show_author_name` in der Nutzlast | Nur als `true` und nur, wenn der Schalter in der Vorschau zu sehen und an war. Aus heißt: das Feld fehlt. Das ist laut P108 dasselbe wie nein. |
| `transition_submission` mit `withdraw` | Darf die Verfasserin in `draft` und `submitted`. Die App nutzt es, wenn nach verlorener Antwort etwas geändert wurde (Abschnitt 3). |
| `set_story_author_name` | Jeder Befehl nach einer verlorenen Antwort schickt zuerst die offene `p_operation`, auch bei anderer Wahl. Antwortet der Server darauf mit `22023`, war der alte schon da, und die neue Wahl geht mit einer frischen hinaus. |
| `list_my_submissions` | Alle Seiten über `next_cursor`, je 50. Vorher waren ältere als die letzten 50 nicht zu öffnen, und ihr Name war nicht zu ändern. |
| `fact_id`, `show_author_name` in `get_my_submission` | Den Schalter gibt es nur mit `fact_id` und im Zustand `approved`. |
| `author_name` in `public.facts` und `get_my_archived_facts()` | `Fact.authorName`, leer oder fehlend wird `null`. |

## 3. Entscheidungen

- **Die Wahl hängt am Entwurf** und übersteht Neustart, Überarbeiten und Weiterschreiben. Wer
  Titel, Text und Quelle leert, fängt etwas Neues an; dann steht der Schalter wieder auf aus.
- **Hinaus geht, was in der Vorschau zu sehen war.** Ist der Name im Entwurf an und fehlt die
  Auskunft des Servers, steht der Schalter trotzdem da, damit man ihn ausschalten kann. Einschalten
  ließ er sich nur, als der Server ihn kannte. Sagt der Server ausdrücklich nein, fehlt beides.
  Dasselbe gilt an der erschienenen Geschichte.
- **Nach verlorener Antwort fragt eine geänderte Fassung zuerst nach dem Stand.** Unverändert geht
  dieselbe Kennung noch einmal hinaus. Sonst:

  | Stand auf dem Server | Was die App tut |
  |---|---|
  | Entwurf | neue Fassung speichern, dann einreichen. Das Speichern hebt den Stand, ein verspätetes Einreichen der alten scheitert daran. |
  | Entwurf, aber anderswo geändert | nichts überschreiben, Fehler melden. Der nächste Tipp legt eine neue an, bei einer Überarbeitung nicht: der Server zählt den anderen Entwurf schon als die eine neue Fassung (`23505`). Dann sagt die App, dass es unter „Meine Geschichten“ eine neuere gibt und der Text hier bleibt. |
  | bei der Redaktion | zurückziehen und als neue einreichen. Zurückgezogene zeigt „Meine Geschichten“ nicht. |
  | zurückgezogen | als neue einreichen |
  | zurückgegeben | anhalten, den Grund zeigen, den Text behalten. Erst der nächste Tipp reicht ihn als Überarbeitung ein (P112). |
  | erschienen | Nichts mehr zu ersetzen. Ist der Schalter jetzt aus, nimmt die App den Namen dort weg. Die letzte Seite sagt, dass die frühere Fassung erschienen ist und ob der Name dabeisteht. Ist er erst jetzt an, schaltet sie ihn nicht nebenbei öffentlich. Der geänderte Text lässt sich dort kopieren (P112). |

  Vor jedem dieser Schritte liegt der erneuerte Versuch am Gerät. Fehlt wieder eine Antwort oder
  startet die App neu, klärt der nächste Tipp den Stand noch einmal. Ein Konflikt führt auf
  denselben Weg, höchstens zweimal je Tipp.
- **Ein Konto ohne Benutzernamen bekommt keinen Schalter.** Ist der Name nur noch nicht geladen,
  steht der Schalter da und das Schildchen sagt „Mit deinem Benutzernamen“.
- **Nach verlorener Antwort bleibt der Schalter auf dem Wunsch stehen**, mit „Das ist vielleicht
  noch nicht angekommen.“ und „Nochmal versuchen“. Zurückspringen wäre eine Behauptung, die niemand
  geprüft hat. Lehnt der Server ab, springt er zurück, die Seite sagt es und liest die Geschichte
  neu, denn auch der alte Stand kann überholt sein.
- **Ein verspätetes „an“ kommt nach einem bestätigten „aus“ nicht mehr durch.** Der Server prüft
  keine Reihenfolge, führt aber jede `p_operation` nur einmal aus. Darum belegt das „aus“ zuerst die
  offene Kennung. Nachlesen allein hätte nur geholfen, wenn das „an“ vorher ankommt. Die offene
  Kennung überlebt die Seite, aber keinen Neustart der App.
- **Scheitert das Neuladen der archivierten Fakten, bleiben die bisherigen stehen**, nur für dasselbe
  Konto. Beim Wechsel und beim Abmelden sind sie weg, auch nach der Rückkehr.
- **Der Satz zum Blockieren** (P108, Abschnitt 5, Punkt 1) steht im Creator, sobald der Schalter an
  ist, auf der erschienenen Geschichte immer. Dort wirkt der Schalter sofort, also muss die Folge
  vorher zu lesen sein.
- **Gebucht wird nur auf dem Server.** Verschwindet eine eigene Geschichte aus „in Prüfung“, liest
  die App den Münzstand neu.

## 4. Rechtstexte und Store (E-283)

Beide Sprachen sagten in 8.4, Geschichten erschienen ohne Benutzernamen. Jetzt steht dort, wer
das entscheidet und wie man es ändert. Datenschutz 6 nennt, was öffentlich wird, was gespeichert
wird, die Rechtsgrundlage (Einwilligung, `[PRÜFEN]`), den Weg zurück und die Folge eines Blocks;
Abschnitt 12, dass der Name mit dem Konto geht.

Zum Löschen des Kontos ist nur belegt: der Server liest den Namen bei jedem Abruf der Geschichte aus
`app.profiles`. Trennt der neue Löschweg die Geschichte vom Profil, steht er dort nicht mehr. Diesen
Weg gibt es noch nicht (P79, D10). Ein Löschen, das nur das Login sperrt, reicht nicht, dann bliebe
der Name stehen.

Eine Kopie gibt es doch: `command_finish` speichert die Antwort von `set_story_author_name` in
`private.command_receipts`, beim Einschalten mit `author_name`. Lesen kann das niemand von außen,
aber der Löschweg muss auch diese Zeilen erfassen, und die Tabelle lässt weder Ändern noch Löschen
zu. Steht so in `dairen-todo.md` und in beiden Datenschutztexten.

Dieselbe falsche Aussage stand in `eintrag-google-play.md` (zweimal), in `README.md` der
Rechtstexte und sinngemäß in den Bedingungen, Abschnitt 9. Hilfe- und Löschseiten stimmen.

## 5. Funde

| Nr. | Fund | Stand |
|---|---|---|
| E-310 | Nach einem Block auf der Spielerkarte luden nur Rangliste und Karten neu. `author_name` hängt am selben Block, der Name wäre also an schon geladenen Geschichten stehen geblieben. | behoben, auch beim Aufheben und für die archivierten Fakten im Reisebuch |
| E-311 | Der Dialog „Verfasser blockieren?“ sagte „Wer das ist, erfährst du dabei nicht“. An einer Geschichte mit Namen stimmt das nicht. | Text in beiden Sprachen berichtigt |
| E-312 | Nach einer Freigabe las die App den Münzstand nicht neu, die Münzen erschienen erst beim nächsten Sammeln, Kauf oder Neustart. | behoben für den Fall, dass die Entscheidung der App auffällt (App kommt nach vorn, Liste lädt neu) |
| E-313 | Steht ein Benutzername inzwischen auf der Verbotsliste, bestätigt der Server `show_author_name: true` mit `author_name: null`. Die eigene Seite zeigt dann „Erzählt von …“, andere sehen nichts. | offen, selten |
| E-314 | Solange die Redaktion prüft, lässt sich die Wahl in der App nicht ändern: einen Knopf zum Zurückziehen gibt es nicht. Die App zieht nur selbst zurück, wenn nach verlorener Antwort etwas geändert wurde. Öffentlich ist in der Zeit nichts. Der Datenschutztext verweist auf eine Mail. | offen, siehe J107 |

## 6. Fragen an Janek

- **J105 Wortlaut.** „Mit meinem Namen“, „Erzählt von …“ (englisch „Show my name“, „Told by …“)
  und der Münzsatz. Empfehlung: so lassen.
- **J106 Satz zum Blockieren am Schalter.** „Blockiert dich jemand an dieser Geschichte,
  verschwinden für diese Person auch deine Geschichten ohne Namen. Daran kann sie merken, von wem
  die sind.“ Er ist ehrlich, macht die Karte aber länger. Empfehlung: behalten.
- **J107 Zurückziehen während der Prüfung.** Empfehlung: für den Start bei der Mail bleiben und
  den Knopf nachreichen, wenn jemand danach fragt.

## 7. Geprüft

Erst rot, dann Code, in drei Runden: Entwurf, Adapter und Mapper, dann die Anwendungsschicht, dann
Oberfläche und Verdrahtung. Rot hieß meistens, dass es Feld oder Klasse noch nicht gab.
Der Vertrag wird gegen den Text der Migration geprüft. Gegenproben: 24 gezielte Fehler in Entwurf,
Adapter, Mapper, Providern und Verdrahtung, alle von einem Test gefunden.

Nach einer unabhängigen Prüfung kam eine zweite Runde dazu. Der schwerste Fund: ging beim Einreichen
die Verbindung verloren und schaltete jemand danach den Namen aus, reichte die App die alte Fassung
mit Namen ein. Ein Test hatte genau das festgeschrieben. Jetzt laufen „Befehl kam nie an“ und „nur
die Antwort fehlt“ je mit an, aus, neuem Text, Neustart und einer weiteren verlorenen Antwort bei
jedem Schritt, dazu ein alter Befehl, der mittendrin ankommt.
Weitere 25 gezielte Fehler in den neuen Stellen, alle von einem Test gefunden.

Die Serverschritte dahinter liefen am 23.12.2026 per SQL gegen die lokale Datenbank mit allen 35
Migrationen, 16 Prüfungen, alle wie erwartet: Entwurf ohne Namen neu speichern und einreichen, ein
altes Einreichen prallt ab (`40001`), Zurückziehen macht den Weg für eine neue Fassung frei, auch
bei einer Überarbeitung (vorher `23505`), nach der Freigabe geht Zurückziehen nicht mehr, und ein
spätes Einschalten des Namens mit verbrauchter Kennung prallt ab (`22023`). Der Dart-Code selbst
sprach dabei nicht mit der Datenbank.

Die Vorschau und die eigene Geschichte liefen hell und dunkel, auf Deutsch und Englisch, bei 320
Punkten Breite mit doppelter Schrift durch die Prüfung auf Tippflächen, Beschriftung und Kontrast.
Die eigene Geschichte lief mit doppelter Schrift nur auf Englisch.

## 8. Nicht geprüft

- Kein Lauf gegen den echten Server und keiner auf einem Telefon.
- Ist ein verlorenes Einreichen noch unterwegs und tippt danach niemand mehr auf „Abschicken“, kann
  die alte Fassung ankommen, auch mit Namen. Die Person sieht sie dann unter „Meine Geschichten“ in
  Prüfung. Verhindern kann das nur der Server.
- „Meine Geschichten“ zeichnet alle Zeilen auf einmal; mit Hunderten hat das niemand gemessen.
- Kein echter Vorleser, nur der Semantikbaum im Test.
- Fakt-Seite und Leser mit Namen bei doppelter Schrift: die Zeile bricht um, gemessen ist es nicht.
- Kontolöschung mit Namen, weil es den Löschweg nicht gibt.
- Die Rechtstexte hat keine Fachperson gelesen.

## 9. Nachtrag P112

- **Listen nach jedem Fehlschlag.** Auch wenn „Abschicken“ scheitert, lädt die App „Meine Geschichten“
  und die Ballons neu. Vorher blieb eine schon zurückgezogene Fassung als „in Prüfung“ stehen.
- **Zurückgegeben (E-316).** Die App holt den Grund, legt ihn an den Entwurf und hält an. Es steht
  danach alles so wie beim Überarbeiten: der Schritt mit dem Text, „Hinweis der Redaktion“ daneben,
  dazu einmal ein Fenster, das sagt, was passiert ist. Lässt sich der Grund nicht laden, geht nichts
  hinaus, und der nächste Tipp versucht es wieder.
- **Schon erschienen (E-315).** Der geänderte Text bleibt, bis jemand die letzte Seite mit „Fertig“
  oder „Meine Geschichten“ verlässt, und lässt sich dort kopieren. Die Zurück-Geste und ein Neustart
  löschen ihn nicht. Wer ihn dann noch einmal abschickt, landet wieder auf dieser Seite, denn der
  Entwurf kennt die erschienene Einreichung. Dauerhaft behalten wäre schlechter: für eine
  erschienene Geschichte gibt es keine neue Fassung, der Entwurf könnte also nie hinaus und stünde
  jeder neuen Geschichte im Weg.
- **Überarbeitung, anderswo geändert.** Die Meldung kommt jetzt beim ersten Tipp, vorher stand dort
  erst „hat nicht geklappt“. Wer die andere Fassung unter „Meine Geschichten“ löscht, kann seine
  abschicken.
- **Offene Kennung nach einem Kontofehler.** Lehnt der Server das „aus“ ab, während ein „an“ noch
  unterwegs sein kann, bleibt dessen Kennung offen. Der Schalter sagt dann „vielleicht noch nicht
  angekommen“ statt „hat nicht geklappt“, und der nächste Versuch belegt sie. Einen Neustart der App
  überlebt sie weiterhin nicht.

Erst rot, dann Code. Gegen den Server lief davon nichts, nur gegen den nachgebauten im Test.
