# P94 Teilen als Link mit `share_plus`

Stand 22.12.2026. Grundlage ist J49: Janek hat `share_plus` freigegeben, Teilen
als Link in Version 1, als Bild danach. Website aus J71. Register: E-224 und
E-225, offene Frage J80.

## Was sich geändert hat

- **Akte:** oben rechts ein Teilen-Knopf neben dem Lesezeichen, wie in der PWA
  (`screen-fact.jsx:446-466`, Abstand 8). Geteilt wird „FACT · {Titel}“ und
  darunter `https://www.fact-guide.com/fact/<facts.id>`. Ohne Titel steht nur
  „FACT“ vor dem Link.
- **Geschichte des Tages:** „Teilen“ rechts neben „Stadt für meine Reise
  merken“, wie in der Quelle (`daily-story.jsx:899-915`); ohne bekannte Stadt
  steht der Knopf allein. Er erscheint erst mit der Auflösung. Geteilt wird
  „FACT · Geschichte des Tages: {Anreißer}“ und darunter
  `https://www.fact-guide.com/daily/<daily_stories.id>`. Titel, Geschichte und
  Lösung gehen nie mit.
- **Gäste dürfen teilen.** Die PWA fragt an keiner der beiden Stellen nach
  einem Konto.
- **Ohne Teilen-Menü** kommt der Text in die Zwischenablage, und die App sagt
  „Link kopiert.“ (Akte) oder „Text kopiert“ (Tagesgeschichte), beides
  Schlüssel der PWA. Geht auch das nicht, steht der Link selbst als Hinweis da,
  wie `showToast(url)` in der Quelle.

## Die Adressen

| Was | Adresse | Kennung |
|---|---|---|
| Fakt | `https://www.fact-guide.com/fact/<id>` | `facts.id`, bigint |
| Tagesgeschichte | `https://www.fact-guide.com/daily/<id>` | `daily_stories.id`, UUID, über alle Fassungen gleich |

Englische Pfadwörter, weil derselbe Link in jeder Sprache geteilt wird. Keine
Abfrage, kein Fragment, keine Nutzerkennung, keine Sprache: der Link sagt, was
geteilt wird, nie wer teilt. Beide Kennungen bekommt die App ohnehin über
öffentliche Abfragen. Gebaut in `lib/services/share/share_links.dart`, die
Kennung geht über `pathSegments` und kann damit nicht aus ihrem Pfadstück
ausbrechen.

Die Website liefert diese Seiten noch nicht aus. Bis dahin endet ein geteilter
Link auf einer Fehlerseite von `www.fact-guide.com`. Was dort gebraucht wird,
steht als J80 in `docs/rebuild/fragen.md`.

## Bauform

`lib/services/share/` ist das einzige Verzeichnis, das `share_plus` kennt
(Regel 29, `tool/check_architecture.dart`, Test in
`test/tool/check_architecture_test.dart`). Dieselbe Form wie der Link-Dienst
aus P72:

- `link_sharer.dart`: Vertrag `LinkSharer.share(ShareMessage)` mit Ergebnis
  `opened`, `copied` oder `failed`, wirft nie. Der Standard
  `unavailableLinkSharer` meldet `failed`.
- `share_plus_link_sharer.dart`: der Adapter, eingesetzt in
  `lib/app/bootstrap.dart`.
- `share_providers.dart`: `linkSharerProvider`.
- `share_links.dart`: die zwei Adressen.

Drei Entscheidungen im Adapter, im Quelltext von `share_plus 13.3.1`
nachgelesen:

1. **Text mit Link statt `ShareParams.uri`.** `SharePlus.share` wirft, wenn
   `uri` und `text` zusammen kommen. Mit `uri` allein holt iOS die Seite für
   eine Vorschau ab, und die gibt es noch nicht.
2. **`subject` ist der Satz ohne Link**, für Mail-Programme.
3. **`sharePositionOrigin`** ist das Rechteck des Knopfs. Ohne Angabe hängt das
   iPad das Menü in die Bildschirmmitte.

## Paket

`share_plus: 13.3.1` ohne Caret, die neueste stabile Fassung laut pub.dev am
22.12.2026. Neu in `pubspec.lock` sind genau drei Pakete: `share_plus`,
`share_plus_platform_interface` 7.2.0 und `cross_file` 0.3.5+5. Android und
iOS brauchen keinen Eintrag in Manifest oder `Info.plist`.

## Texte

Neu ist nur `fact.shareText` in `app_strings_supplement.dart`, Deutsch und
Englisch gleich: „FACT · {title}“. Die PWA teilt nur den Titel; der Satz folgt
dem Muster von `daily.shareText` und ist vorläufig (J80). `fact.shareAria`,
`fact.linkCopied`, `daily.share`, `daily.shared` und `daily.shareText` kommen
unverändert aus der PWA.

## Tests

- `test/services/share/share_links_test.dart`: beide Adressen, keine Abfrage,
  kein Fragment, ausbruchsichere Kennung, unmögliche Kennungen, der stille
  Standard.
- `test/services/share/share_plus_link_sharer_test.dart`: Parameter an
  `share_plus`, Rückfall auf die Zwischenablage bei `PlatformException` und
  `MissingPluginException`, `failed`, wenn beides scheitert.
- `test/features/facts/presentation/pages/fact_page_test.dart`, Gruppe
  „Teilen“: Text, Link und Ankerrechteck als Gast, englisch, ohne Titel,
  kopiert, gescheitert, Lage neben dem Lesezeichen.
- `test/features/daily/presentation/daily_page_test.dart`, Gruppe „Teilen“:
  erst nach der Auflösung, Anreißer statt Titel, kopiert, gescheitert.
- `test/app/bootstrap_test.dart`: der Adapter ist eingesetzt, ohne Override
  bleibt der Standard.

Am Gerät nicht geprüft: das echte Teilen-Menü auf Android und iOS, und das
iPad-Popover. Der Debug-Build für Android ist gebaut.

## Danach

- Tagesgeschichte als Bild (J49, zweiter Teil): Frage und eigenes Ergebnis,
  nie die Lösung, wie `dailyShareImage` der PWA.
- App-Links auf `/fact/*` und `/daily/*` (J49, Möglichkeit 2), sobald die
  Website die Seiten ausliefert.
