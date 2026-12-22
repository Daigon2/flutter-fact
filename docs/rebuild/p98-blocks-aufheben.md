# P98 Blocks aufheben und Bewegung reduzieren

Stand 22.12.2026. Behebt E-245 (ein Block ließ sich in der App nicht aufheben)
und E-271 (nahe Ballons bewegten sich trotz reduzierter Bewegung). Neu: E-273 bis
E-277, Frage J93. Keine Migration, kein neues Paket. Der Server-Teil von P84
(`get_my_blocks`, `unblock_user`) reichte unverändert. Er ist noch nicht in der
Produktion (D35), bis dahin sagt die Seite „noch nicht freigeschaltet“.

## 1. Blockierte Personen

| Teil | Wo | Verhalten |
|---|---|---|
| Seite | `BlockedPeoplePage`, Route `/profile/blocked` | Eintrag „Blockierte Personen“ im Profil unter „Rechtliches & Konto“, nur mit Konto. |
| Liste | `myBlocksProvider` | `get_my_blocks`, je Konto geladen, neueste zuerst. |
| Aufheben | `ModerationNotifier.unblock` | Fragt nach, ruft `unblock_user`, sagt danach, was geschah. |
| Neuladen | `reloadHiddenByBlock` in `moderation_composition.dart` | Geschichten: alle Fakten und eine offene Akte. Person: Rangliste und Spielerkarten. |
| Hinweis beim Blockieren | `moderation.undoLater`, `moderation.undoWhere` | Vorher „Das kannst du später wieder aufheben.“, danach der Weg dorthin. |

Zustände der Seite: lädt, leer, Fehler mit „Nochmal versuchen“, ohne Konto mit
„Anmelden“. Ein eigenes Signal für „offline“ hat die App nicht; der Satz zum
Fehler nennt die Verbindung. Nach 15 Sekunden ohne Antwort gilt eine Anfrage als
gescheitert, das gilt jetzt auch für Melden und Blockieren.

### Was die Seite zeigt und was nicht

Der Server nennt bei einem Block auf der Spielerkarte den Namen, bei einem Block
an einer Geschichte nur deren Titel. Die Seite zeigt genau das: „bert“ oder
„Verfasser von „Der Mönch““. Stünde bei der Geschichte ein Name, verriete der
Block, wer sie geschrieben hat. Käme trotzdem einer an, lässt ihn
`blockedEntryFrom` fallen, dafür gibt es einen Test. Datum und Fakt-Nummer liefert
der Server auch; sie helfen niemandem beim Aufheben und werden nicht gezeigt.

### Entscheidungen

1. **Dieselbe Kennung beim zweiten Versuch.** Die Operationskennung bleibt je
   Block im Notifier, bis der Server geantwortet hat. Wer nach einem Funkloch noch
   einmal tippt, schickt denselben Befehl.
2. **`removed: false` ist ein Erfolg.** Der Block war dann schon weg, etwa auf
   einem zweiten Gerät aufgehoben.
3. **Eine unlesbare Liste ist ein Fehler.** „Du hast niemanden blockiert“ steht
   nur da, wenn der Server wirklich eine leere Liste schickt. Einzelne unlesbare
   Zeilen fallen weg und gehen als `moderation.unreadable_blocks` an die Diagnose.
4. **Das Neuladen hängt am Notifier, nicht an der Seite.** Verlässt jemand die
   Seite während der Anfrage, stehen die Inhalte trotzdem wieder da. Beim
   Blockieren fehlte genau das (E-274), dort ist es jetzt auch so.
5. **Nach dem Aufheben steht kurz „Lädt …“** statt der alten Liste, sonst bliebe
   der Eintrag noch einen Moment stehen und ließe sich noch einmal antippen.

## 2. Bewegung reduzieren

Der nahe Ballon steht jetzt still und zeigt nach vorn. Er folgt weiter der Karte
und lässt sich antippen, der Taktgeber läuft nicht. Ein Umschalten bei offener
Karte wirkt sofort, in beide Richtungen.

**Der größere Fund lag daneben (E-273).** `MediaQuery.disableAnimations` kommt in
Flutter nur aus `AccessibilityFeatures.disableAnimations`, und das meldet Android.
Das iPhone meldet „Bewegung reduzieren“ als `reduceMotion`, und davon weiß
`MediaQuery` nichts (Flutter 3.44.1, `media_query.dart:318`, `window.dart:961`).
Auf dem iPhone hätte also keine einzige Animation der App die Einstellung
beachtet, auch nicht die, die danach fragen. `AppReducedMotion` in `app.dart`
führt beides zusammen, damit gilt es überall.

Kleine Stellen, die die Einstellung nicht beachteten und es jetzt tun:

| Stelle | Vorher | Jetzt |
|---|---|---|
| Münzflug beim Sammeln (`fact_collect_burst.dart`) | zehn Münzen fliegen, die Zahl steigt | nur die Zahl, sie steht still |
| Meldung über dem Challenge-Reiter (`challenge_toast.dart`) | gleitet und wächst in 250 ms | sofort da |
| Sprung zur Quellenliste (`fact_page.dart`) | fährt 300 ms | sofort da |
| Pfeil an „Stadtkenner“ (`medal_section.dart`) | dreht 200 ms | kippt sofort |

Nicht angefasst:

- **Kamerafahrten der Karte** (`map_camera_driver.dart`). Das ist die größte
  verbleibende Bewegung (E-276). Ob sie springen sollen, ist auch eine Frage der
  Orientierung, deshalb kein Nebenbei.
- **Die laufende Figur** auf der Karte: eine 3D-Ansicht mit eigenem Ablauf, die
  den Zustand beim Gehen zeigt. Nicht untersucht.
- **Rote Knöpfe** (`primary_button.dart`, sinken 80 ms lang um 4 Pixel ein) und die
  Rahmenfarbe der Anmeldefelder (`auth_field.dart`, `username_field.dart`): keine
  Bewegung über den Bildschirm.
- **Ladekreise** und die Seitenübergänge von Flutter.

`map_sparkle_burst.dart` fragt selbst nicht nach, sein Aufrufer
`fact_collect_overlay.dart` tut es.

## 3. Tests

- Domäne `blocked_entry_test.dart`, Adapter `supabase_blocks_test.dart`, Notifier
  `my_blocks_test.dart`, Seite `blocked_people_page_test.dart`, Verdrahtung
  `reload_hidden_by_block_test.dart` und `bootstrap_test.dart`, Weg aus dem Profil
  `profile_page_test.dart`, Kontowechsel `account_switch_test.dart`.
- 21 gezielte Fehler in Domäne, Adapter, Kennung und Neuladen eingebaut, jeder hat
  einen Test rot gemacht.
- Bewegung: `fact_balloon_overlay_test.dart`, `app_reduced_motion_test.dart`,
  `app_locale_test.dart` und je ein Test an den vier kleinen Stellen.
- Die Seite ist gerendert und angesehen: hell und dunkel, deutsch und englisch, 320
  Pixel mit doppelter Schrift, dazu Dialog, Fehler und Gast.

## 4. Was offen bleibt

- Kein Lauf gegen einen echten Server, weil die Migration dort fehlt.
- Nichts davon am Gerät gesehen, auch nicht „Bewegung reduzieren“ auf dem iPhone.
- Archivierte Geschichten einer blockierten Person bleiben im Reisebuch (E-275).
- Nach dem Anmelden gelten die Blocks des Kontos auf der Karte erst nach dem
  nächsten Laden der Fakten (E-277).
- Wortlaut der neuen Texte: J93.
