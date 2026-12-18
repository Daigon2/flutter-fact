# P21b Jagd nach einem Neustart fortsetzen, Weg-Hinweise

Stand 18.12.2026. Behebt E-65 („als hätte man nie aufgehört“, Janek
02.09.2026) und setzt D17 für die Weg-Hinweise um, soweit es sie gibt. Neu
gefunden und behoben: E-158.

## 1. Fortsetzen

**Nutzlast Fassung 3** (`lib/features/challenges/domain/entities/active_hunt.dart`).
Zu den Feldern der Fassung 2 kommen:

| Schlüssel | Inhalt |
|---|---|
| `stations` | je Station `factId`, `puzzleId`, `outcome` (`pending`, `solved`, `missed`, `skipped`), `coins`, `hintIndices` |
| `startedAtUs` | Beginn, UTC in Mikrosekunden |
| `finishedAtUs` | Ende oder `null`; steht genau dann, wenn keine Station mehr offen ist |

Das alte `hintIndices` oben fällt weg. `ActiveHunt.unlockedHintIndices` gibt es
weiter, abgeleitet aus der aktuellen Station.

`tryFrom` prüft zusätzlich: Stationszahl gleich Länge der Route, kein Fakt
doppelt, Ende nur ohne offene Station und nicht vor dem Beginn. Fassung 1 und 2
werden verworfen, nicht übersetzt.

**Wiederherstellen** (`HuntRunNotifier.build`, `HuntRun.resume`). Beim ersten
Lesen von `huntRunProvider` liest der Notifier die Jagd des angemeldeten
Kontos, wartet auf `allFactsProvider` und baut den Plan neu: Fakt und Rätsel in
ihrer heutigen Fassung. Drei Ausgänge:

- alles da: der Lauf steht wie vor dem Neustart, mit Ausgängen, Coins, Beginn
  und, wenn alle Stationen erledigt waren, dem Ende. Dann zeigt der
  Challenge-Reiter das Ergebnis mit der echten Dauer;
- ein Fakt, seine Koordinate oder das Rätsel fehlt, oder die Stufe ist
  unbekannt: verwerfen, Speicher leeren;
- der Bestand lässt sich nicht laden: nichts verwerfen, der nächste Start
  versucht es wieder.

Startet jemand während des Wartens eine neue Jagd, gewinnt die neue. Eine
Wiederherstellung, die erst nach einem Kontowechsel fertig wird, setzt nichts.

**„Schnitzeljagd fortgesetzt“** (`hunt.resumed`, darunter `hunt.stationOf`),
wie `app.jsx:1720-1742`: oben mittig über jedem Reiter, 4,5 Sekunden, nimmt
keine Berührung an, wird vorgelesen. Liegt in der App-Shell
(`HuntResumedToast`), die damit auch die Wiederherstellung anstößt. Fläche
`redFill` statt Markenrot, Weiß darauf sonst nur 4,2 : 1 (Regel aus P57).

## 2. Jagd je Konto (E-158)

`fact_active_challenge` galt für das ganze Gerät. Jetzt
`fact_active_challenge.<Konto>`, der Gast unter dem alten Schlüssel, über
`huntAccountProvider` und `activeHuntStoreForAccountProvider` wie bei der
Sammlung (P09b). Verhalten:

- ein anderes Konto sieht die Jagd nie, auch nicht nach einem Neustart;
- Abmelden und Kontowechsel nehmen die Jagd aus dem Zustand, das Löschen trifft
  nur den Schlüssel des verlassenen Kontos (`forgetAccount`); der Gast bekommt
  danach seine eigene Jagd zurück, falls er eine hatte;
- meldet sich ein **Gast** mitten in der Jagd an, spielt er weiter und die Jagd
  zieht in sein Konto um. Annahme nach Empfehlung, rückholbar: die PWA kennt
  nur einen Schlüssel und spielt dort auch weiter.

Der Speicher löscht seit P21b, was er beim Lesen verwirft. Vorher blieb eine
unlesbare Nutzlast liegen und wurde bei jedem Start erneut gemeldet.

## 3. Weg-Hinweise (D17)

`HuntRunStop.unlockedHintIndices` hält je Station die aufgedeckten Hinweise,
`HuntRunNotifier.unlockHint` deckt einen auf und speichert sofort; die Nutzlast
trägt sie je Station, der Neustart stellt sie wieder her.

**Was heute davon sichtbar ist: nichts, und das ist richtig.** Es gibt nach
D17 nur den ersten Hinweis, und der ist in der Quelle kostenlos und sofort
offen (`screen-map.jsx:1672`), braucht also keinen Eintrag. Die Hinweise zwei
und drei warten auf Preis und Buchung vom Server (E-44, D17). Der Weg vom
Aufdecken bis zum Neustart steht und ist getestet. Kommt ein bezahlter
Hinweis, muss die Pille nur noch `unlockHint` rufen.

## 4. Vertrag und ADR

`ActiveHuntStore` ist unverändert: lesen, schreiben, löschen einer
`ActiveHunt`. Nachtrag „2026-12-18: payload version 3“ in ADR-007. Den in E-65
und D-20 angekündigten Folge-ADR braucht es nicht: gespeichert werden nur
Kennungen, der Plan entsteht aus dem aktuellen Bestand, und genau das verlangt
ADR-007 mit „Restoring validates“.

## 5. Tests

- `test/features/challenges/application/hunt_resume_test.dart`: Neustart mitten
  in der Jagd, Weiterspielen bis zum Ende, Neustart zwischen letzter Station und
  Ergebnis, Weg-Hinweise, Meldung, fehlender Fakt, fehlendes Rätsel, fehlende
  Koordinate, Bestand nicht ladbar, Fassung 2, anderes Konto, Kontowechsel,
  Abmelden, Gast meldet sich an, neue Jagd während der Wiederherstellung,
  Wiederherstellung nach Kontowechsel, `forgetAccount`, `end()` mit Rest.
- `active_hunt_test.dart`: Fassung 3, Schlüssel und Werte, Ausgänge, UTC,
  Route und Ende, kaputte Stationen.
- `key_value_active_hunt_store_test.dart`: Löschen beim Verwerfen, Schlüssel
  je Konto.
- `account_data_wipe_test.dart`: Abmelden löscht die Jagd des Kontos und lässt
  die des Gastes stehen.
- `hunt_resumed_toast_test.dart`: Deutsch, Englisch, 4,5 Sekunden, keine
  Berührung, Kontrast.

Mutationsprobe von Hand, dreizehn Mutanten. Drei überlebten zuerst
(Generationsprüfung, `forgetAccount`, doppeltes Aufdecken) und bekamen eigene
Tests; danach alle getötet. Geprüft: Rätselprüfung in
`resume` aus, Koordinatenprüfung aus, Längen-, Doppel- und Endregel in
`tryFrom` aus, UTC-Umrechnung aus, Löschen beim Verwerfen aus, Kontoschlüssel
ignoriert, Generationsprüfung aus, `end()` ohne Restprüfung, Umzug des Gastes
aus, `forgetAccount` ohne Kontoprüfung, doppeltes Aufdecken.

## 6. Am Gerät zu prüfen

Jagd starten, eine Station lösen, App im Taskmanager beenden, neu öffnen:
Meldung oben, Pille an derselben Station, Coins im Ergebnis gleich.
