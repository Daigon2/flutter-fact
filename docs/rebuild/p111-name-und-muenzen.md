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
| `get_story_terms()` | Geladen, sobald der Creator aufgeht, und auf der Seite einer eigenen Geschichte. Fehler, `PGRST202`, unlesbare Werte und Gäste zählen gleich: kein Schalter, kein Betrag, kein Feld. Ging es schief, fragt der Schritt zur Vorschau einmal nach. |
| `show_author_name` in der Nutzlast | Nur als `true` und nur, wenn der Server den Namen kennt. Aus heißt: das Feld fehlt. Das ist laut P108 dasselbe wie nein. |
| `set_story_author_name` | Nach verlorener Antwort schickt derselbe Wunsch dieselbe `p_operation`. Wer sich inzwischen anders entscheidet, bekommt eine neue. |
| `fact_id`, `show_author_name` in `get_my_submission` | Den Schalter gibt es nur mit `fact_id` und im Zustand `approved`. |
| `author_name` in `public.facts` und `get_my_archived_facts()` | `Fact.authorName`, leer oder fehlend wird `null`. |

## 3. Entscheidungen

- **Die Wahl hängt am Entwurf** und übersteht Neustart, Überarbeiten und Weiterschreiben. Wer
  Titel, Text und Quelle leert, fängt etwas Neues an; dann steht der Schalter wieder auf aus.
- **Wer den Namen eingeschaltet hat, wartet beim Abschicken auf die Auskunft des Servers.** Sonst
  ginge die Wahl bei langsamem Netz still verloren. Kommt keine Antwort, geht die Geschichte ohne
  Namen hinaus, und er lässt sich nach der Freigabe nachtragen.
- **Ein Konto ohne Benutzernamen bekommt keinen Schalter.** Ist der Name nur noch nicht geladen,
  steht der Schalter da und das Schildchen sagt „Mit deinem Benutzernamen“.
- **Nach verlorener Antwort bleibt der Schalter auf dem Wunsch stehen**, mit „Das ist vielleicht
  noch nicht angekommen.“ und „Nochmal versuchen“. Zurückspringen wäre eine Behauptung, die niemand
  geprüft hat. Lehnt der Server ab, springt er zurück und die Seite sagt es.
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

Zum Löschen des Kontos ist nur belegt: der Server liest den Namen bei jedem Abruf aus
`app.profiles` und kopiert ihn nie. Trennt der neue Löschweg die Geschichte vom Profil, ist der
Name von selbst weg. Diesen Weg gibt es noch nicht (P79, D10). Ein Löschen, das nur das Login
sperrt, reicht nicht, dann bliebe der Name stehen.

Dieselbe falsche Aussage stand in `eintrag-google-play.md` (zweimal), in `README.md` der
Rechtstexte und sinngemäß in den Bedingungen, Abschnitt 9. Hilfe- und Löschseiten stimmen.

## 5. Funde

| Nr. | Fund | Stand |
|---|---|---|
| E-310 | Nach einem Block auf der Spielerkarte luden nur Rangliste und Karten neu. `author_name` hängt am selben Block, der Name wäre also an schon geladenen Geschichten stehen geblieben. | behoben, auch beim Aufheben |
| E-311 | Der Dialog „Verfasser blockieren?“ sagte „Wer das ist, erfährst du dabei nicht“. An einer Geschichte mit Namen stimmt das nicht. | Text in beiden Sprachen berichtigt |
| E-312 | Nach einer Freigabe las die App den Münzstand nicht neu, die Münzen erschienen erst beim nächsten Sammeln, Kauf oder Neustart. | behoben für den Fall, dass die Entscheidung der App auffällt (App kommt nach vorn, Liste lädt neu) |
| E-313 | Steht ein Benutzername inzwischen auf der Verbotsliste, bestätigt der Server `show_author_name: true` mit `author_name: null`. Die eigene Seite zeigt dann „Erzählt von …“, andere sehen nichts. | offen, selten |
| E-314 | Solange die Redaktion prüft, lässt sich die Wahl in der App nicht ändern: abgeschickte Geschichten kann die App nicht zurückziehen, der Server könnte es (`withdraw`). Öffentlich ist in der Zeit nichts. Der Datenschutztext verweist auf eine Mail. | offen, siehe J107 |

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

Die Vorschau und die eigene Geschichte liefen hell und dunkel, auf Deutsch und Englisch, bei 320
Punkten Breite mit doppelter Schrift durch die Prüfung auf Tippflächen, Beschriftung und Kontrast.
Die eigene Geschichte lief mit doppelter Schrift nur auf Englisch.

## 8. Nicht geprüft

- Kein Lauf gegen den echten Server und keiner auf einem Telefon.
- Kein echter Vorleser, nur der Semantikbaum im Test.
- Fakt-Seite und Leser mit Namen bei doppelter Schrift: die Zeile bricht um, gemessen ist es nicht.
- Kontolöschung mit Namen, weil es den Löschweg nicht gibt.
- Die Rechtstexte hat keine Fachperson gelesen.
