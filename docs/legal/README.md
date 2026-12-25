# Rechtstexte für FACT (P89)

Stand 22.12.2026. **Alles hier sind Entwürfe für Janeks rechtliche Prüfung,
keine geprüften Rechtstexte und keine Rechtsberatung.** Veröffentlicht werden
sie auf `www.fact-guide.com`; wo genau, fragt J81 in `docs/rebuild/fragen.md`.
Die App verlinkt bis dahin weiter die alte Seite der PWA
(`lib/services/links/legal_links.dart`). Impressum und Hilfe zeigt sie seit P83
selbst an, ohne Website-Adresse (`docs/rebuild/p83-pflichtangaben.md`); die
übrigen Adressen kommen mit der Antwort auf J81.

| Seite | Deutsch | Englisch |
|---|---|---|
| Datenschutzerklärung | `datenschutz.de.md` | `privacy.en.md` |
| Nutzungsbedingungen | `nutzungsbedingungen.de.md` | `terms.en.md` |
| Impressum | `impressum.de.md` | `imprint.en.md` |
| Hilfe und Kontakt | `support.de.md` | `support.en.md` |
| Konto löschen | `konto-loeschen.de.md` | `delete-account.en.md` |

Die deutsche Fassung ist jeweils der Bezugstext. Die Löschseite beschreibt seit dem
24.12.2026 den Weg in der App und als zweiten den per E-Mail (P79). Sie löst
`docs/store/konto-loeschen.md` ab und stimmt erst, wenn P79 live ist.

## Platzhalter

Diese Werte fehlen und dürfen nicht erfunden werden:

| Platzhalter | Wer liefert | Wo |
|---|---|---|
| `[TELEFON]` | Janek | Impressum |
| `[MAILANBIETER]` | Janek (J76, Empfehlung Brevo) | Datenschutz 7 und 9.2 |
| `[SENTRY-FRIST]` | Janek (Tarif bei Sentry, P88) | Datenschutz 9.6 |
| `[AUFSICHTSBEHÖRDE]` | ergibt sich aus Janeks Wohnsitz | Datenschutz 15 |
| `[BACKUP-FRIST]`, `[PROTOKOLL-FRIST]` | Dairen (J73, D10) | Datenschutz 12, Löschseite |
| `[FRIST]` für Meldungen, `[ANTWORTFRIST]` | Janek | Bedingungen 9, Hilfe |
| `[LINK …]`, `[DATUM DER VERÖFFENTLICHUNG]` | nach J81 | überall |

## Woher die Aussagen stammen

Gelesen am 22.12.2026 in Code und Migrationen dieses Repositorys. Die Live-
Datenbank wurde nicht angesehen.

| Aussage | Quelle |
|---|---|
| Gäste haben kein Konto auf dem Server, sammeln lokal | Kein `signInAnonymously` in `lib/`; `collect_fact` verlangt ein registriertes Konto (`private.command_begin`, `20261021225158_editorial_puzzles.sql:262-266`); Gastspeicher `lib/features/facts/data/key_value_collected_facts_store.dart` |
| Gast-Sammlung geht beim Anmelden ins Konto, nur Nummern | `lib/features/collection/application/collection_sync.dart:39-65`, `record_offline_collection(p_fact_id, p_operation)` in `20261022102352_collection_progression_foundation.sql:101`; J2 |
| Registrierung: E-Mail, Passwort, Name, optional Heimatort | `signUpWithPassword` in `lib/features/identity/data/datasources/remote/supabase_auth_remote_data_source.dart:366-399` |
| Name und Heimatort zuerst als Zusatzangabe am Login, Heimatort danach entfernt | ebenda `:689-790` (`pendingUsernameMetadataKey`, `pendingHomeCityMetadataKey`, `updateUser(data: {hometown_city_id: null})`); den Namen entfernt niemand |
| Tabellen eines Kontos | `app.profiles`, `app.account_preferences`, `private.user_roles`, `private.audit_log`, `private.command_receipts` (`20261021225153_foundation.sql:39-71`); `app.collected_facts`, `app.saved_facts`, Journale und Summen (`20261022102352_…:3-70`); Ausrüstung und Medaillen (`20261023094152_…:16-44`); `app.daily_account_settings`, `app.daily_answers` (`20261209120552_daily_content.sql:7,62`); `app.puzzle_attempts` (`20261216110000_puzzle_answers.sql:15`); `app.puzzle_hint_purchases` (`20261216130000_puzzle_hints.sql:53`); `app.fact_submissions`, `app.media_assets` (`20261021225158_…:2,25`); Verzeichnis in `docs/rebuild/p14-konto-loeschen.md` Abschnitt 2 |
| Benutzername 3 bis 24 Zeichen, `a-z0-9_`, eindeutig, nur einmal vergeben | `username_format` und Kommentar „Initial assignment only“ in `20261021225153_foundation.sql:43-47` |
| Quittungen mit Prüfsumme und Ergebnis | `private.command_begin`/`command_finish`, `20261021225158_…:262-282` (SHA-256 der Argumente, Ergebnis als `jsonb`) |
| Standort beim Sammeln: Breite, Länge, Genauigkeit, Messzeit, 50 m, 30 m | `private.collect_fact` und `check_collection_measurement`, `20261023124500_discovery_rewards.sql:94-122`; gespeichert wird `collected_facts` mit `confirmed_at`, die Koordinaten nur in der Prüfsumme |
| Der eingestellte Ort geht beim Einreichen mit und wird gespeichert, voreingestellt der eigene Standort (P99) | `CreatorSubmitter.submit` in `lib/features/creator/application/creator_providers.dart` (`draft.place`), `StoryDraft.payload` (`latitude`, `longitude`), `creator_position_provider.dart`; gespeichert in `app.fact_submissions.draft_payload`, bei Freigabe Ort des Fakts (`20261022102402_identity_editorial_compatibility.sql:36`) |
| Kein Standort im Hintergrund | `AndroidManifest.xml` nur `ACCESS_FINE_LOCATION` und `ACCESS_COARSE_LOCATION`; `Info.plist` nur `NSLocationWhenInUseUsageDescription` |
| Rangliste: Name, Punkte, Platz, Ausrüstung, Medaillen; Stadt und Woche; auch ohne Konto lesbar | `get_player_card` (`20261023094152_…:192-205`), `20261218110000_ranking_city_week.sql` Kopf und `:149` (`to anon`) |
| Ausblenden versteckt auch die Spielerkarte | Zeilenregel `visible_player` (`20261216160000_read_access.sql:167`) |
| Der Benutzername steht nur an einer Geschichte, wenn die Person ihn einschaltet, und lässt sich danach ändern (P108, P111) | `show_author_name` in der Nutzlast, `private.story_author_credits`, `private.story_author_name` und `set_story_author_name` in `20261222180000_creator_stories.sql`; `public.facts.author_name` ist sonst `null`, `author_id` liefert die Sicht nicht. Angezeigt wird immer der heutige Name aus `app.profiles`. Eine Kopie bleibt in den Quittungen: `command_finish` legt die Antwort von `set_story_author_name` samt `author_name` in `private.command_receipts` ab, je Umschalten eine Zeile. Block: `private.story_author_name` und `private.story_blocked` |
| Moderation vor Veröffentlichung | Zustände `draft`, `submitted`, `approved`, `rejected`, `withdrawn` in `app.fact_submissions`; Anzeige „abgelehnt“ in `lib/features/creator/presentation/widgets/my_stories_section.dart:177` |
| Zeitzone wird gespeichert | `set_daily_timezone` in `lib/features/daily/data/supabase_daily_repository.dart:28`, `lib/services/time_zone/platform_time_zone.dart`, `app.daily_account_settings.timezone` |
| Keine Käufe gegen Geld | Keine Bezahl-Abhängigkeit in `pubspec.yaml`; Kiosk kauft mit Coins (`buy_cosmetic_item`) |
| OpenFreeMap | `assets/map/fact_map_style.json`, `fact_map_style_night.json` (Kacheln, Schriften, Symbole von `tiles.openfreemap.org`) |
| Adresssuche: Text ab drei Zeichen, Sprache, Kartenmitte auf eine Nachkommastelle, IP-Adresse, kein eigener Standort; nichts am Gerät gespeichert (P107) | `PlaceQuery` in `lib/features/creator/domain/place_search.dart`, `lib/features/creator/data/photon_place_search.dart`; Wahl des Anbieters in `lib/app/creator/place_search_choice.dart`. **Gilt nur, solange Photon der Anbieter ist** |
| Fußweg: gerundeter Standort und Ziel über die eigene Edge Function an openrouteservice, ohne IP-Adresse und Konto, nichts gespeichert, höchstens zehn Anfragen je gezeigtem Weg, nicht über zehn Kilometer; auch an unseren Server geht keine Sitzung, nur der öffentliche Schlüssel (`guestFunctionsProvider` in `lib/services/supabase/supabase_providers.dart`) (P41) | `WalkingQuestion` in `lib/features/discovery/domain/walking_routes.dart`, `lib/features/discovery/application/way_route.dart`, `supabase/functions/walking-route/`; `docs/rebuild/p41-fussweg.md` |
| Fußweg über einen Rundgang: gerundeter Startpunkt und Orte der Stopps, sonst wie oben; höchstens zehn Anfragen je Planen, der Weg liegt nur im Arbeitsspeicher der App; Rückweg mit gerundetem Startpunkt (P142) | `WalkingQuestion.tour` und `coarseWalkingPoint` in `lib/features/discovery/domain/walking_routes.dart`, `lib/features/tours/application/tour_walk.dart`, `lib/app/tours/`; `docs/rebuild/p142-rundgang-fussweg.md` |
| Adresssuche mit `PLACE_SEARCH=ors`: über die eigene Edge Function; Text und Treffer zehn Minuten verwendet, gelöscht mit der nächsten Suche oder dem Ende der Instanz (P109) | `lib/features/creator/data/server_place_search.dart`, `supabase/functions/place-search/memory.ts` |
| Bilder der Stadt-Einführungen kommen mit der App, kein Abruf bei Wikimedia | seit P95: `assets/city/`, `lib/features/city/application/city_pictures.dart`; `city_pictures_test.dart` sperrt Netzbilder unter `lib/features/city`. Links in den Nachweisen öffnen nur auf Tipp (`city_picture_credit.dart`) |
| Keine weiteren fremden Hosts außer Kartenkacheln und Adresssuche; openrouteservice fragt nur der Server | `Image.network` steht nur noch in `lib/features/facts/presentation/pages/fact_page.dart` für Bilder zu Fakten; keine Migration liefert dafür eine Adresse (siehe unten). Schriften liegen in `assets/fonts/`, Three.js in `assets/avatar/three.min.js`, kein Netzaufruf in `assets/avatar/index.html` |
| Sprachausgabe auf dem Gerät | `flutter_tts` in `lib/services/speech/flutter_tts_speech_service.dart` |
| Teilen über das System, Link ohne Person | `lib/services/share/share_links.dart`, `share_plus_link_sharer.dart`; J80 |
| Gerätespeicher | Schlüssel `fact_*` in `lib/**/key_value_*_store.dart`; Trennung je Konto `storageKeyFor` |
| Keine Analyse, keine Werbung | `pubspec.yaml` ohne Analyse-Paket; `lib/services/diagnostics/` schreibt nur auf die Konsole |
| Absturzberichte ohne Konto, Gerätekennung, Mail und Koordinaten; ohne DSN aus | `lib/services/crash_reporting/`, `docs/rebuild/p88-absturzberichte.md` (P88) |
| Löschen in der App: sofort geschlossen, Rest meist in einer Stunde, Wahl für die Geschichten, Passwort | `supabase/migrations/20261223119000_account_deletion.sql`, `supabase/functions/delete-account/`, `lib/app/account/account_deletion.dart`; J346 |
| Was gelöscht wird und was bleibt | `private.erase_closed_account` in derselben Migration, geprüft Zeile für Zeile in `supabase/tests/database/99_konto_loeschen_weg.test.sql` |
| Löschen per E-Mail, ein Monat, Rückfrage an die Adresse des Kontos | `docs/operations/konto-loeschen-von-hand.md`, `lib/services/links/legal_links.dart`, `profil.deleteByMail*` in `lib/core/localization/app_strings_supplement.dart`; J67, J72 |
| Mindestalter 16 | J69, P90 |
| Betreiber, Website, Support-Adresse | J70, J71 |
| Melden und Blockieren | gebaut in P84 (`docs/rebuild/p84-melden-blockieren.md`), Server live seit 23.12.2026; was gespeichert wird und wer es sieht: `app.content_reports`, `app.user_blocks`, `list_open_reports` ohne Meldenden in `20261222120000_report_block.sql`; Absatz in Datenschutz 5 und Zeile auf der Löschseite seit P85 (E-256) |

## Offene Punkte `[PRÜFEN]`

Gezählt über alle zehn Seiten: 112 Stellen, 56 je Sprache (Datenschutz 29,
Bedingungen 14, Hilfe 5, Impressum 5, Löschseite 3; Stand nach P79, mit den
Stellen zu Sentry aus P88, zur Adresssuche aus P107, zu openrouteservice aus P41
und P109 und zum Namen an der Geschichte aus P111, ohne die zu Wikimedia). Inhaltlich
sind es diese:

**Vor dem Veröffentlichen zwingend:**

1. **Region des Supabase-Projekts.** Im Repository steht sie nirgends. Die
   Erklärung sagt „EU“; das muss im Dashboard stimmen. Dazu Vertragspartner und
   Auftragsverarbeitungsvertrag.
2. **Mailanbieter** (J76) mit Sitz, Serverstandort und Vertrag.
3. **Löschweg** (P79): Die Löschseite erst veröffentlichen, wenn die Migration, die
   Function und der stündliche Lauf live sind und ein Testkonto gelöscht wurde.
4. **Fristen** für Sicherungen, Server- und Anmeldeprotokolle (J73, D10) und
   Support-Mails.
5. **Melden und Blockieren** (P84): Abschnitt 9 der Bedingungen und der
   Hilfe-Absatz erst, wenn es in der App ist. Dazu die Pflichten nach dem DSA
   (Art. 16, 17) für einen Anbieter dieser Größe.
6. **Bedingungen bei der Registrierung annehmen** (E-241). P90 hat nur das
   Mindestalter gebaut; die Bedingungen folgen, sobald sie eine Adresse haben
   (J81, J82).
7. **Sentry** (P88, gebaut am 22.12.2026, ohne DSN aus): Abschnitt 9.6
   veröffentlichen, sobald das Projekt besteht. Vorher dort die IP-Speicherung
   abschalten, den Vertrag zur Auftragsverarbeitung schließen und
   `[SENTRY-FRIST]` eintragen. Einwilligung oder Schalter: J87.

   **Adresssuche** (P107, P109): Vor dem Start wechselt der Anbieter. Mit
   `PLACE_SEARCH=ors` entfällt Datenschutz 9.8, und die Absätze zur Adresssuche in 9.9 gelten.
   Dazu die Angaben in beiden Store-Formularen anpassen. Der Satz unter dem Suchfeld
   wechselt von selbst.

   **Fußweg** (P41): Mit HeiGIT klären, ob ein Vertrag zur Auftragsverarbeitung
   nötig ist, was protokolliert wird und ob die gewerbliche Nutzung im freien
   Kontingent erlaubt ist.

**Rechtliche Einschätzung durch Janek oder eine Fachperson:**

8. Rechtsgrundlagen, besonders „sichtbar in der Rangliste“ als Grundeinstellung
   (J22) und berechtigtes Interesse bei OpenFreeMap.
9. Drittlandübermittlung je Anbieter (Data Privacy Framework oder
   Standardvertragsklauseln).
10. Haftungsklausel, Änderungsklausel (Zustimmungsfiktion), Umfang der
    Nutzungsrechte an eingereichten Geschichten, § 36 VSBG. Dazu der Name an der
    Geschichte (P111): ob die Einwilligung am Schalter genügt und ob „aus“ als
    Verzicht auf die Urheberbezeichnung reicht (§ 13 UrhG).
11. Impressum: Geschäftsbezeichnung „Renova Studio“ ja oder nein, Telefon,
    Umsatzsteuer-Identifikationsnummer, Aufsichtsbehörde.
12. Ob ein Datenschutzbeauftragter nötig ist (nach heutigem Stand nein).

**Technisch nachzuprüfen:**

13. OpenFreeMap: Betreiber, Serverstandort, Protokolle.
14. Sprachausgabe unter Android: ob manche Stimmen Text an Google senden.
15. ~~Ob die App ihre Version anzeigt.~~ Erledigt mit P83: unter Rechtliches
    und in der Support-Mail.
16. Passwort-Mail funktioniert erst mit D5.

## Funde aus dieser Arbeit

Im Register in `REBUILD_STATUS.md` als E-238 bis E-241:

- **E-238** Die Standort-Erklärkarte sagt, der Standort gehe nur beim Sammeln an
  FACT. Der Creator schickt ihn aber mit jeder Geschichte und speichert ihn, und
  die Sammlung selbst zeigt, wann man wo war.
- **E-239** Die Bilder der Stadt-Einführungen kommen direkt von Wikimedia
  (USA); in keinem Datenschutztext erwähnt. Behoben mit P95: die Bilder kommen
  mit der App.
- **E-240** Die Wochenrangliste je Stadt zeigt öffentlich, in welcher Stadt
  eine Person in dieser Woche gespielt hat. Der Hinweis bei der Registrierung
  nennt nur Name, Punkte und Platz.
- **E-241** Die Registrierung fragt nur die Datenschutzerklärung ab, nicht die
  Nutzungsbedingungen, und formuliert sie als Einwilligung.

Kleiner Punkt ohne eigenen Eintrag: Der gewünschte Benutzername bleibt als
`name` in den Zusatzangaben des Logins stehen, auch wenn er nie vergeben wurde
(etwa weil er schon belegt war). Er verschwindet erst mit dem Konto. Die
Erklärung nennt das in Abschnitt 3.

Nicht in den Texten, weil heute nicht wirksam: Bilder zu Fakten
(`hint_media`) erscheinen nie (D4). Kommen sie, gehört ihre Herkunft in
Abschnitt 9: die Akte lädt sie dann aus dem Netz, und die Pipeline nennt als
Quelle Wikimedia (E-268).

## Schreibregeln

Für jede Überarbeitung gelten die Regeln aus Janeks globalen Anweisungen: keine
Gedankenstriche als Pause, keine gleich gebauten Dreierreihen, keine
Floskeln oder Modewörter, wechselnde Satzlänge, echte Umlaute.
