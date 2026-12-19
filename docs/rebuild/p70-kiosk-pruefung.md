# P70 Unabhängige Prüfung des Kiosks

Stand 19.12.2026. Geprüft wurden die Migration
`20261219090000_kiosk_level_rewards.sql`, ihre RPCs und die App-Seite aus
P44a bis P44d. Der Prüfer hat den Code nicht gebaut und nur gelesen; er fand
vier Fehler und fünf Testlücken. Jeder Fehler hat zuerst einen roten Test
bekommen, dann den Fix. Register: E-202 bis E-205.

## Befunde und Fixes

**1. Münzpille veraltet nach einem wiederholten Kauf (mittel, E-202).**
`KioskPurchaseNotifier.buy` setzte das Guthaben aus der Antwort. Bleibt ein
Kauf ohne Antwort, hält der Notifier die Operation, und der zweite Versuch
schickt sie wieder. Der Server antwortet dann über `command_begin` mit der
Quittung des ersten Versuchs, also auch mit dem Guthaben von damals. Wer
zwischendurch gesammelt hat, sah danach weniger Münzen, als er hat.
Fix: nach dem Kauf liest `progressProvider(account)` neu.
Test: `kiosk_providers_test.dart`, „ein wiederholter Kauf nimmt nicht das
alte Guthaben der Quittung“ (rot: 900 statt 1100).

**2. Level-Münzen fehlen in der Pille (niedrig, E-203).** `collect_fact`
meldet das Guthaben vor der Level-Zahlung. Neu gelesen wurde nur, wenn die
Abfrage der Level-Münzen gelang und einen Hinweis ergab. Ohne Merkzettel am
Gerät und bei einem Fehler der Abfrage blieb die Pille um die Level-Münzen zu
niedrig. Fix: `LevelUpNoticeNotifier` liest neu, sobald das Level im
angezeigten Stand steigt, auf jedem Weg. Tests: „scheitert die Anfrage, liest
der Aufstieg das Guthaben trotzdem neu“ und „ohne Merkzettel liest der
Aufstieg das Guthaben trotzdem neu“ (beide rot: 1010 statt 1110).

**3. Wettlauf mit der Konfiguration (niedrig, E-204).** `pay_level_rewards`
las die Regel ohne Sperre, der Claim-Trigger prüft sie danach mit
`for share`. Ändert `configure_level_reward_rule` die Regel dazwischen,
scheitert das ganze Sammeln mit 23514. Fix: neue Migration
`20261219100000_level_rewards_rule_lock.sql`, die Funktion liest mit
`for share of c`; sonst wortgleich (security invoker, `search_path=''`,
dieselben Rechte). Die gemergte Migration bleibt unverändert. Test:
`99_kiosk_p70.test.sql` prüft die Sperre in der Funktion (rot ohne die neue
Migration). Die Gleichzeitigkeit selbst lässt sich mit pgTAP nicht prüfen.
Nebenbei dokumentiert (`p44-kiosk.md`, „Level aus und wieder an“): wer ein
Level erreicht, während es auf 0 steht, bekommt es nach dem Wiedereinschalten
beim nächsten XP-Zuwachs nachgezahlt.

**4. Besitz verschwindet, wenn ein Teil auf Entwurf zurückgeht (niedrig,
E-205).** `ownedItemKeysProvider` las den Besitz aus `get_kiosk`, und das
zeigt nur aktive Teile. Ein gekaufter Sticker fiel damit aus dem Reisebuch.
Fix ohne SQL: `get_my_customization` liefert `owned_items` ohne Filter nach
Status. `KioskEquipment.ownedKeys` liest sie, der Provider nimmt sie plus den
Besitz aus dem Katalog (der nach einem Kauf zuerst neu liest). `get_kiosk`
bleibt für die Ladenliste, wie es war. Tests: Adapter liest `owned_items`
auch für einen Entwurf, Provider behält ein Teil, das im Katalog fehlt (beide
rot vor dem Fix).

## Testlücken in pgTAP, geschlossen

Neue Datei `supabase/tests/database/99_kiosk_p70.test.sql`, 21 Tests:

- ein aktives Teil auf einem Platz im Entwurf steht nicht im Kiosk und ist
  nicht zu kaufen;
- wer ein Teil schon hat, bekommt bei geändertem Preis keinen 40001 und zahlt
  nichts;
- ein Level aus und wieder an: nichts beim Einschalten, Nachzahlung beim
  nächsten Zuwachs;
- der Insert-Pfad des Triggers zahlt (über `collect_fact` reichen 10 XP nie
  für ein Level, darum direkt als Laufzeitrolle);
- die Antwort von `collect_fact` beim Aufstieg nennt das Guthaben ohne die
  Level-Münzen, das Konto hat sie schon;
- der Besitz in `get_my_customization` bleibt, wenn das Teil auf Entwurf geht;
- `pay_level_rewards` bleibt security invoker mit leerem `search_path`, nur
  `fact_runtime` darf sie ausführen.

Nicht testbar mit pgTAP: zwei gleichzeitige Transaktionen.

## Was gehalten hat

Doppelkauf ist ausgeschlossen, kein Konto kommt ins Minus, ein abweichender
Preis und ein Entwurf werden abgelehnt, Gäste und fremde Konten sind
blockiert. Die Kiosk-RPCs sind security definer mit `search_path=''` und
nur für `authenticated` freigegeben; die Guard-Zweige sind
wortgleich, die App bucht nichts optimistisch und zeigt keine internen
Fehlertexte.

## Rückweg

App: die vier Stellen in `kiosk_providers.dart` und im Adapter zurücknehmen.
Datenbank: `pay_level_rewards` aus `20261219090000_kiosk_level_rewards.sql`
ohne `for share of c` wieder einspielen.
