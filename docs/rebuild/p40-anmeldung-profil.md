# P40 Anmeldung und Profil

Stand 16.12.2026. Quelle ist die PWA vom 25.10.2026 (E9), HEAD `e24d67d`.
Kürzel: `sa` = `02_Frontend/app/screen-auth.jsx`, `app` = `app.jsx`,
`st` = `storage.jsx`, `sp` = `screen-profil.jsx`. Die Oktober-Commits:
`f1265cf` (Login-Fehler), `12f154f` (Zurück aus Login und Registrierung),
`18e043c` (Abmelden löscht Kontodaten, Passwort-Reset-Ereignis, Tutorial
erneut, Rückkehr nach dem Login), `d6ab624` und `6bec29b` (Schriftgröße,
Rechtliches). Schritte 4, 9, 10. Konto löschen bleibt P14, das Ändern des
Benutzernamens kommt nicht (Runde 2: einmalig).

## 1. Was die PWA tut

### Fehler und Zeitlimit

`authErrorText(err, lang)` (`sa:161-180`) liest Meldung, Code und Status und
prüft in dieser Reihenfolge:

| Bedingung | Schlüssel |
|---|---|
| Zeitlimit, `TypeError`, Status 0, „failed to fetch“, „network“ … (`sa:166-168`) | `auth.error.network` |
| Status 429, „rate limit“, „too many“, `over_email_send_rate_limit`, `over_request_rate_limit` (`sa:171`) | `auth.error.rateLimit` |
| „invalid login“, `invalid_credentials` (`sa:174`) | `onboarding.errInvalidLogin` |
| „email not confirmed“, `email_not_confirmed` (`sa:175`) | `login.errEmailNotConfirmed` |
| „already registered“, `user_already_exists`, `email_exists` (`sa:176`) | `onboarding.errAlreadyRegistered` |
| `weak_password`, „password should“, „password is too“, `same_password` (`sa:177`) | `auth.error.weakPassword` |
| `email_address_invalid`, „invalid email“, „unable to validate email“, „invalid format“ (`sa:178`) | `auth.error.invalidEmail` |
| alles andere (`sa:179`) | `auth.error.generic` |

Die rohe Servermeldung erscheint nie mehr (Kommentar `sa:159-160`).
Anmeldung und Registrierung zeigen denselben Sammeltext.

`authWithTimeout(promise, ms)` (`sa:183-188`): 15000 ms als Vorgabe. Die
Namensprüfung und das Setzen des Namens nehmen 8000 ms (`sa:701`, `:743`).
Anmelden (`sa:580`), Registrieren (`sa:733`), Reset-Mail (`sa:563`) und
neues Passwort (`sa:927`) laufen mit 15000 ms.

### Neues Passwort

„Vergessen?“ am Passwortfeld (`sa:624-625`) schickt
`resetPasswordForEmail(addr, { redirectTo: origin + pathname })`
(`sa:553-571`), ohne Adresse `login.errResetNoEmail`, nach Erfolg
`login.resetSent` mit `{email}`. Öffnet der Nutzer den Link, meldet Supabase
`PASSWORD_RECOVERY` (`app:569-573`), und `NewPasswordScreen` legt sich über
alles (`app:1899-1905`, `zIndex: 10001`). Der Bildschirm (`sa:907-976`):
Kicker `auth.newPw.kicker`, Titel `auth.newPw.title`, Text
`auth.newPw.body`, zwei Felder (das erste mit Ein-/Ausblenden), Knopf
`auth.newPw.save`, darunter `auth.later`. Prüfung vor dem Senden:
mindestens 6 Zeichen (`MIN_LEN`, `sa:919`, Text `auth.newPw.tooShort` mit
`{n}`), beide gleich (`auth.newPw.mismatch`). Dann
`updateUser({ password })`. Erfolg und „Später“ führen beide auf die Karte
(`app:1903`).

### Zurück und Rückkehr

Login und Registrierung bekommen `onBack={goBack}` (`app:1652-1653`), und
`goBack` ist `setRoute(prevRoute || 'map')` (`app:880`): Zurück führt dorthin,
woher man kam, vorher immer auf den Startbildschirm (`12f154f`). Nach
erfolgreicher Anmeldung geht es an `authReturnRoute` oder auf die Karte
(`app:999-1004`); gesetzt wird das Ziel nur von `requireAuth`
(`app:1017-1024`), also wenn eine Handlung ein Konto verlangt.

### Abmelden

`handleSignOut` (`app:1010-1015`): `Api.signOut()` mit verschlucktem Fehler,
`resetUserState()`, `fact_has_launched` entfernen, Startbildschirm.
`resetUserState` (`app:969-978`) ruft `Storage.clearUserScope()` und setzt den
Zustand zurück. Dasselbe passiert bei jedem `SIGNED_OUT` des Servers
(`app:567-568`), dort ohne `fact_has_launched`.

`clearUserScope` (`st:96-110`) löscht `fact_` plus: `user`, `coins`,
`collected`, `saved`, `userFacts`, `upvotes`, `apiKey`, `last_read`,
`read_history`, `claude_used`, `active_group_session`, `active_challenge`,
`guest_progress_owner`, `hint_spend`, `kiosk_owned`, `kiosk_equipped`,
`co_players`, `commented_facts`, `collected_at`, `stats`, `weekly_buys`,
`showcase`, `seen_medals`, `claude_bonus`, `daily_answers`,
`daily_bonus_paid` und alle `fact_comments_*`. **Bleibt**, laut Kommentar
`st:97-98`: Sprache, Theme, Avatar, Audio-Einstellungen, gesehene Intros.
Dazu `fact_device_seen` und damit der Neulingsstatus (`app:81-85`), die
Schriftgröße („Geräte-Einstellung, kein Kontobezug“, `st:143`) und die
offenen Profilbereiche (`fact_prof_open_*`, `sp:1282`).

Der Bestätigungsdialog (`sp:2220-2260`): `profil.signOutConfirmTitle`,
`profil.signOutConfirmBody`, `common.cancel`, `profil.signOut`.

### Profil

* **Aufklappbare Bereiche** (`ProfSection`, `sp:1280-1306`): Kopfzeile mit
  Symbol, Titel und Pfeil, mindestens 58 px hoch, `aria-expanded`; der
  Zustand je Bereich liegt am Gerät unter `fact_prof_open_<id>`, Vorgabe zu.
  Bereiche: Medaillen (`sp:1820`), Rangliste (`sp:1832`), Mitspieler
  (`sp:1839`), Audio (`sp:2047`), Rechtliches (`sp:2155`).
* **Einstellungen** (`sp:1844-2045`, nicht aufklappbar): Benutzername,
  Sprache, Design, Schriftgröße, Avatar, Tages-Ballon, Tutorial erneut.
* **Schriftgröße** (`sp:1954-1967`): zwei Knöpfe `profil.textSizeNormal` und
  `profil.textSizeLarge`, `aria-pressed`. Gespeichert als `fact_text_scale`
  (`st:144-149`). Wirkung: `html[data-text-scale="large"] .fs-scale
  { zoom: 1.15; }` (`styles.css:391-393`), also Faktor **1,15** auf
  Lese-Bildschirmen, die Karte ausdrücklich nicht.
* **Tutorial erneut** (`sp:2031-2042`, `app:1297-1303`):
  `Storage.setTourShown(false)`, Tour an, Karte.
* **Rechtliches** (`sp:2155-2179`): Datenschutz (`privacy.html`, neuer Tab),
  Impressum nur bei `FACT_IMPRESSUM_READY === true` (heute aus), Konto
  löschen (seit P14, `docs/rebuild/p14-konto-loeschen.md`).
* **Abmelden** (`sp:2181-2206`): angemeldet ein roter Umrissknopf mit
  Dialog, als Gast „Anmelden / Konto erstellen“ zum Startbildschirm.
* **Benutzername** (`sp:1850-1918`): Inline-Ändern mit Sperre. Kommt
  nicht (Runde 2).

### Aus P37

Passwortstärke `auth.pw.s0` bis `s4` (`sa:106-120`, Punkte `sa:691`).
Einwilligung `signup.consent` mit `{privacy}` als Link (`sa:878-886`),
Fehler `signup.errAcceptTerms` (`sa:729`).

## 2. Was gebaut wird

**Fehler.** Die Kette bleibt dreistufig: Datenschicht bildet die
`AuthException` auf eine `AuthFailure` ab
(`SupabaseAuthRemoteDataSource.translateError`), die Oberfläche die
`AuthFailure` auf einen Schlüssel (`authFailureTextKey`). Beide sind reine
Funktionen. Neu: `AuthRateLimited`, `AuthInvalidEmail`; ein Zeitlimit ist
`AuthBackendUnavailable(code: 'timeout')` und zeigt `auth.error.network`.
`same_password` gilt als abgelehntes Passwort. Der Sammeltext ist für beide
Bildschirme `auth.error.generic`, wie in der PWA.

**Zeitlimit.** 15 s für Anmelden, Registrieren und neues Passwort, 8 s für
Namensprüfung und Namen setzen, wie die PWA. Gesetzt in der Datenquelle,
also an der Stelle, die den Vendor kennt.

**Neues Passwort.** `AuthRepository.passwordRecoveries()` meldet das
Ereignis, `updatePassword` setzt das Passwort. Ein Merker in `identity`
(`passwordRecoveryProvider`) hält fest, dass ein Reset läuft; die Weiche im
Router schickt dann auf `/new-password`, bis „Speichern“ oder „Später“ ihn
löscht. Wer angemeldet ist, erreicht die Route auch ohne den Merker; ohne
Anmeldung führt sie auf die Karte (oder den Startbildschirm), weil es dann kein
Passwort zu ändern gibt.

**Der Deep Link fehlt, und das ist geprüft.** `AndroidManifest.xml` hat nur
den Launcher-Filter (Zeilen 32-35), `ios/Runner/Info.plist` kein
`CFBundleURLTypes`, und kein Aufruf übergibt `redirectTo`.
`supabase_flutter` liest eingehende Links über `app_links` selbst und meldet
dann `passwordRecovery`; es fehlen nur das Schema in beiden Plattformen und
die erlaubte Adresse im Supabase-Projekt. Native Einstellungen kommen nicht
in dieses Paket, sondern als Frage D5. Bis dahin gibt es auch keinen
„Vergessen?“-Knopf: die Mail führte ins Leere (Begründung im Kopf von
`login_page.dart`).

**Zurück.** Zurück schließt die Anmeldung schon heute (`pop`), sonst
Startbildschirm. Neu: die Anmeldung aus dem Profil trägt `returnToOrigin` und
führt nach Erfolg zurück ins Profil statt auf die Karte; der
Startbildschirm bleibt beim Weg auf die Karte. Der Rücksprung wartet ein Bild
ab (`return_to_origin.dart`): die neue Sitzung löst ein `router.refresh()` aus,
das die zuletzt gemeldete Adresse liest und die eben geschlossene Anmeldung
sonst wiederherstellt. Im Test gemessen, der Nutzer stand angemeldet vor dem
Formular.

**Abmelden.** Der Knopf läuft über `accountSignOutProvider`: erst ein letzter
Abgleich der Sammlung (höchstens 4 s, Fehler halten nichts auf), damit offline
Gesammeltes noch hochgeht, dann das Abmelden. `AuthRepository.signOut()` meldet lokal ab und widerruft die
Sitzung auf dem Server; ein Fehler des Servers bleibt unsichtbar, wie in der
PWA, weil die Sitzung am Gerät schon weg ist (`gotrue 2.27.2`,
`gotrue_client.dart:1085-1109`). Danach löscht die App-Komposition die
kontobezogenen Schlüssel (`lib/app/account/account_data_wipe.dart`). Die
Liste, mit Fundstelle:

| Schlüssel | Fundstelle | Löschen? | Grund |
|---|---|---|---|
| `fact_collected.<Konto>` | `key_value_collected_facts_store.dart:47`, `:51-52` | ja | Liste des Kontos; der Server hat sie. Gelöscht wird nur, was der Server bestätigt hat (`confirmedCollectionProvider`); der Rest bleibt für das nächste Anmelden liegen. Abweichung von der PWA, die solche Funde verliert. |
| `fact_active_challenge` | `key_value_active_hunt_store.dart:49` | ja | PWA `active_challenge` |
| `fact_has_launched` | `key_value_first_launch_store.dart:20` | ja, nur beim Abmelden über den Knopf | `app:1013`; danach Startbildschirm |
| `fact_saved.<Konto>` | `key_value_collected_facts_store.dart`, `savedStorageKey` | ja | Merkliste des Kontos (P09c). Am Gerät liegt nur, was der Server bestätigt hat, deshalb geht nichts verloren |
| `fact_saved` (Gast) | ebenso | nein | gehört dem Gast; der Abgleich leert sie beim Anmelden |
| `fact_collected` (Gast) | `key_value_collected_facts_store.dart:47` | nein | gehört dem Gast, nicht dem Konto; der Abgleich leert sie beim Anmelden |
| `fact_tour_shown`, `fact_device_seen`, `fact_first_launch_at` | `key_value_tour_store.dart:21`, `:27`, `:30` | nein | Gerät (`app:85`) |
| `fact_audio_mode` | `key_value_audio_mode_store.dart:22` | nein | Audio-Einstellung (`st:98`) |
| `fact_map_orient` | `key_value_map_orientation_store.dart:10` | nein | Geräteeinstellung |
| `fact_loc_primed` | `key_value_location_prime_store.dart:10` | nein | Freigabe gehört dem Gerät |
| `fact_lang` | `key_value_language_preference_store.dart:40` | nein | Sprache (`st:98`) |
| `fact_text_scale` | neu, `key_value_text_size_store.dart` | nein | `st:143` |

Münzen, Level und Sammlung im Speicher hängen schon am Kontoschlüssel der
Sitzung und lesen beim Wechsel neu (P09, P09b). Die laufende Jagd im
Speicher (`huntRunProvider`) wird beim Löschen beendet.

Beendet der Server die Sitzung (`SIGNED_OUT`, `app:567`), bleibt
`fact_has_launched` stehen, wie in der PWA. Seit P121 (E-690) bleibt dann auch
unter dem Schlüssel des Kontos liegen, was es nur auf diesem Handy gibt, siehe
`p59-kontowechsel.md`.

Der Dialog stellt seine beiden Knöpfe untereinander statt wie die PWA
nebeneinander: bei 320 px und „Groß“ ist nebeneinander kein Platz.

**Profil.** Neuer Bildschirm statt des Platzhalters: Einstellungen
(Sprache, Schriftgröße, Tutorial erneut), aufklappbarer Bereich
Rechtliches, Abmelden mit Dialog oder als Gast „Anmelden / Konto
erstellen“. Medaillen, Rangliste, Mitspieler und Audio kommen mit ihren
Paketen (P23, P10); Design und Avatar haben noch keine Einstellung im
Neubau. Der Benutzername erscheint nicht, weil der Neubau noch kein Profil
liest; ändern lässt er sich ohnehin nicht. Der Aufklappzustand gilt für die
Sitzung, nicht dauerhaft am Gerät (die PWA merkt ihn sich, reine
Bequemlichkeit).

**Rechtliches.** Ohne `url_launcher` kann die App keine Adresse öffnen, und
ein neues Paket ist eine Freigabe (Frage D6). Bis dahin zeigt die Zeile
„Datenschutz“ die Adresse als markierbaren Text; ein Knopf, der nichts tut,
kommt nicht. Das Impressum bleibt verborgen wie in der PWA.

**Schriftgröße.** Faktor 1,15 wie die PWA, gespeichert als
`fact_text_scale`. Angewandt über `MediaQuery.textScaler` in der App-Wurzel
und **multipliziert** mit der Systemeinstellung, damit die
Bedienungshilfe des Telefons nicht verloren geht. **Abweichung:** die PWA
vergrößert nur Lese-Bildschirme. Hier wirkt der Faktor überall, wo Text
nicht ausdrücklich fest ist; die Kartenbeschriftungen (MapLibre) und die
Bedienelemente über der Karte, die schon heute `TextScaler.noScaling`
tragen, bleiben unverändert.

**Aus P37.** Die Passwortstärke liest `auth.pw.s0` bis `s4`; die
Einwilligung nimmt `signup.consent` und setzt `signup.agbPrivacy` als
hervorgehobenen Teil an `{privacy}`. Antippbar wird der Teil mit D6.

## 3. Offen

* Am Gerät: der Rücksprung aus der Mail (erst nach D5), „Groß“ in der Akte und
  über der Karte, Abmelden im Flugmodus.
* Fragen D5 (Deep Link für den Reset) und D6 (`url_launcher`).
