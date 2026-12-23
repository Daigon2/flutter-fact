# P116: Kleine offene Funde

Stand 23.12.2026. Fünf Zeilen aus dem Register, jede zuerst am heutigen Code nachgeprüft. Zwei davon
waren schon überholt.

| Nr. | Stand |
|---|---|
| E-276 | behoben |
| E-278 | überholt seit P107, jetzt mit Test |
| E-279 | in der App behoben, der Server bleibt bei D36 |
| E-313 | behoben |
| E-250 | Statusspalte veraltet, am Code ist nichts zu tun |
| E-345 | neu, offen |

## E-276 Kamerafahrten bei reduzierter Bewegung

Die Karte flog auch dann, wenn jemand Bewegung reduziert hat. Jetzt springt sie. `MapSurface` liest
`MediaQuery.disableAnimationsOf`, dieselbe Quelle wie seit P98, und gibt den Wert an `MapCameraHost`
weiter. Durch dessen eine Methode laufen alle Fahrten der großen Karte, also auch das Folgen und die
Neigung beim Zoomen. Umschalten wirkt sofort, ohne die Karte neu zu öffnen. Die Karte im Creator
hielt sich schon daran.

Dabei fiel ein zweiter Fehler auf, der bei Sprüngen erst richtig zählt: Drehte sich der Kompass,
bevor die Karte den Sprung gemeldet hatte, zog er sie an den alten Ort zurück. Der Host merkt sich
das Ziel jetzt vor dem Sprung.

Getestet: jede Absicht, die eine Fahrt auslösen kann, landet per Sprung am selben Ziel. Dazu das
Umschalten mitten in der Fahrt, der Kompass nach dem Sprung und die Verdrahtung in `MapSurface`.

**Nicht am Gerät gesehen.** Ein Sprung nimmt die Orientierung, wo man gelandet ist. Das gehört dort
ausprobiert. Die Gesten der Kartenbibliothek selbst (Doppeltipp, Auslaufen nach dem Wischen) regelt
die App nicht.

## E-278 Doppelte Geschichte nach einem Neustart

Der Fund stammt aus P99. Seit P107 legt „Diesen Ort nehmen“ auch den eigenen Standort in den
gespeicherten Entwurf. Nach dem Neustart gilt dieser Ort, egal was das GPS dann meldet. Der Versuch
mit seiner Kennung liegt am Gerät, bevor das erste Speichern hinausgeht, und der Server erkennt die
Kennung wieder.

Neu ist nur der Beweis, ein Test durch die ganze Seite: Standort bestätigen, schreiben, abschicken,
Antwort verlieren, App neu starten, zehn Zentimeter weiter stehen, noch einmal abschicken. Auf dem
Server liegt eine Geschichte, beide Male mit derselben Kennung. Der Test war von Anfang an grün.
Gegenprobe: ohne das Speichern der Kennung vor dem Senden zählt er zwei.

## E-279 Geschichte ohne Stadt, weil die Städteliste fehlt

Lud die Liste noch oder war sie gescheitert, ging eine Geschichte vom Marienplatz ohne Stadt hinaus,
und freigeben konnte sie niemand. Jetzt wartet das Abschicken auf die Liste, höchstens 15 Sekunden.
Ist sie vorher gescheitert, fragt die App sofort noch einmal.

Kommt sie nicht, geht nichts hinaus. Die Person liest den vorhandenen Satz „Das Senden hat nicht
geklappt. Dein Entwurf bleibt gespeichert, versuch es gleich noch einmal.“ Ohne Netz erscheint er
nach diesem einen Versuch, nicht erst nach Ablauf der Frist.

Zwei Fälle bleiben, wie sie waren: Ist die Liste da und der Ort weit weg von jeder Stadt, geht die
Geschichte ohne Stadt hinaus (D36). Ging sie an diesem Ort schon einmal mit Stadt hinaus, gilt diese,
und niemand wartet.

Getestet mit der echten Komposition aus `lib/app/creator/`, dazu der Kontowechsel während des
Wartens. Ein eigener Test in `bootstrap_test.dart` hält die Verdrahtung fest. Fehlte sie, wäre der
Fehler lautlos zurück.

## E-313 Gesperrter Benutzername auf der eigenen Seite

Steht der Benutzername inzwischen auf der Verbotsliste, sehen andere keinen Namen, die eigene Seite
zeigte ihn weiter. `get_my_submission` nennt nur die Wahl, nicht den Namen. Der erschienene Fakt
selbst sagt es aber: `public.facts.author_name` ist genau das, was andere lesen. Die Seite fragt ihn
und zeigt bei leerem Namen „Ohne Namen“, in der Vorschau und auf der Karte. Der Schalter bleibt an,
denn die Wahl gilt weiter, und lässt sich ausschalten. Ein Vorleser hört „Ohne Namen“ mit.

Solange die Antwort fehlt, der Fakt nicht zu finden ist oder ein Umschalten noch läuft, bleibt es bei
der bisherigen Anzeige.

## E-250 Anschrift im Impressum

Die echte Anschrift steht in `imprint_details.dart`, und `imprint_page_test.dart` sperrt den
Platzhalter. Der Text der Zeile sagt das auch, nur die Statusspalte steht noch auf „offen“. Sie
gehört auf „behoben“.

## Neuer Fund

**E-345, Schwere 1, offen: Ein verworfener Entwurf kann beim Server liegen bleiben.** Geht die Antwort
auf das erste Speichern verloren und beginnt die Person danach eine neue Geschichte, kennt die App
die Nummer der alten nicht. `CreatorDraft.replace` zieht nur zurück, was eine Nummer hat. Gemessen am
Testserver: ein Entwurf angelegt, kein Zurückziehen. Eingereicht ist er nicht. Der Server führt ihn
in der Liste der eigenen Einreichungen, wo er sich löschen lässt. Beheben ließe es sich, indem die
App das alte Speichern mit derselben Kennung wiederholt, so die Nummer erfährt und dann zurückzieht.

## Fragen an Janek

**J117: Soll eine Geschichte warten, wenn die Städteliste nicht zu bekommen ist?** Gebaut ist: ja, sie
bleibt als Entwurf liegen, und die Person versucht es noch einmal. Die Alternative wäre, sie ohne
Stadt anzunehmen, freigeben könnte sie dann niemand. Empfehlung: so lassen, bis der Server die Stadt
selbst bestimmt (D36).

**J118: Soll die Karte sagen, warum trotz eingeschaltetem Schalter kein Name erscheint?** Gebaut ist
nur „Ohne Namen“, ohne neuen Text. Empfehlung: ein Satz, etwa „Dein Benutzername ist nicht mehr
erlaubt, deshalb steht er hier nicht.“ Englisch: „Your username is no longer allowed, so it isn’t
shown here.“
