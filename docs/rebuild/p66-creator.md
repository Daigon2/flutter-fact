# P66 Creator ohne Foto

> **Die Oberfläche hier ist abgelöst** (P107, `p107-ort-suche.md`): anderer Ablauf,
> Kategorie freiwillig, keine Sperre bis fünf Funde. Abschnitt 2 zu den doppelten
> Einreichungen und Abschnitt 3 zur Nutzlast gelten weiter.

Stand 19.12.2026. Baut Schritt 50 ohne Foto (D23): eine eigene Geschichte
schreiben und einreichen, „Meine Geschichten“ im Reisebuch und den Hinweis im
Profil. Quelle ist die PWA vom 25.10.2026 (`screen-creator.jsx`,
`app.jsx:1278-1295`, `screen-wallet.jsx:1134-1166`,
`screen-profil.jsx:1780-1817`), der Server sind Dairens Migrationen, ohne
Änderung.

## 1. Was gebaut ist

| Teil | Wo | Quelle |
|---|---|---|
| Creator in drei Schritten: Ort und Wissen, Quelle, Vorschau | `lib/features/creator/presentation/pages/creator_page.dart`, Route `/creator` | `screen-creator.jsx`, vier Schritte mit Foto (J58) |
| Standort aus GPS, zehn Sekunden, „Erneut versuchen“; seit P99 auch auf der Karte wählbar (`p99-ort-waehlen.md`) | `creator_position_provider.dart` | `screen-creator.jsx:94-125` |
| Prüfung: Titel Pflicht und höchstens 120, Kategorie Pflicht, Text ab 80 Zeichen, Nutzlast höchstens 64 KB | `domain/story_draft.dart` | `screen-creator.jsx:17`, `:412`, `:457-462`; Server `octet_length(p_payload::text)>65536` |
| Einreichen über `save_submission` und `transition_submission` (`submit`) | `application/creator_providers.dart`, `data/supabase_submission_repository.dart` | `app.jsx:1278-1295` schrieb direkt in `facts` |
| Entwurf je Konto am Gerät, das Abmelden löscht ihn | `data/key_value_creator_draft_store.dart`, `accountScopedKeys` | `fact_creator_draft` ohne Konto (E-174) |
| Ohne Konto der Weg zur Anmeldung | `CreatorPage`, `CreatorProfileHint` | Konto-Blatt über `requireAuth` (`app.jsx:864-866`) |
| „Meine Geschichten“ unter den Gemerkten, vom Server, mit fünf Zuständen | `presentation/widgets/my_stories_section.dart` | `screen-wallet.jsx:1134-1166`, nur aus dem Gerät |
| Hinweis im Profil: gesperrt bis 5 Funde, Gast zur Anmeldung, Konto in den Creator | `presentation/widgets/creator_profile_hint.dart` | `screen-profil.jsx:1555`, `:1780-1817` |

Die Stadt an der Einreichung setzt `lib/app/creator/creator_city.dart` aus
`city` ein: die nächste Stadt mit Mittelpunkt, höchstens 30 km entfernt
(`cityAt`). Außerhalb bleibt sie leer, ohne Rückfall auf München.

## 2. Doppelte Einreichungen

Beide Befehle verlangen eine Operationskennung (`private.command_begin`).
Dieselbe Kennung mit demselben Inhalt beantwortet der Server aus seinem Beleg,
statt den Befehl noch einmal auszuführen. Darum hängen die zwei Kennungen
(`save_operation`, `submit_operation`) am Entwurf und liegen mit ihm im
Gerätespeicher, zusammen mit der genauen Nutzlast:

- Netzfehler beim Speichern: der nächste Tipp schickt dieselbe Kennung und
  dieselbe Nutzlast. Es entsteht höchstens eine Einreichung.
- Netzfehler nach dem Speichern: Kennung und Stand der Einreichung sind
  gemerkt, der nächste Tipp reicht nur noch ein.
- Text danach geändert: neue Kennungen, aber dieselbe Einreichung
  (`p_id`, `p_expected_version`), solange sie gespeichert war.
- Konflikt (`40001`): der Versuch wird verworfen, der Text bleibt, der nächste
  Tipp legt neu an.
- Ein zweiter Tipp, während der erste unterwegs ist, schickt nichts.

Die PWA sperrte den Knopf 1,5 Sekunden (`screen-creator.jsx:208`) und
löschte den Entwurf, bevor der Server antwortete (E-175).

Eine Lücke bleibt: ging die Antwort auf das erste Speichern verloren und wird
der Text vor dem nächsten Tipp geändert, legt der nächste Tipp neu an; der
erste Entwurf bleibt als „Entwurf“ in „Meine Geschichten“ stehen.
Zurückziehen (`withdraw`) baut P66 nicht.

## 3. Die Nutzlast

In den Feldern, die `approve_new_fact_submission` liest
(`20261022102402_identity_editorial_compatibility.sql:36-44`):

```json
{"city_id": "…", "category_id": "hist", "latitude": 48.1, "longitude": 11.5,
 "texts": [{"language_code": "de", "title": "…", "body": "…"}],
 "sources": [{"position": 1, "citation": "…"}]}
```

Ohne Stadt fehlt `city_id`, ohne Quelle ist `sources` leer. Die Freigabe auf
dem Server lehnt beides ab, und sie verlangt Englisch, das der Creator nicht
abfragt. Das ist D27. Die Größe misst die App wie `jsonb::text`, also mit
einem Leerzeichen nach jedem Doppelpunkt und Komma (`jsonbTextBytes`).

## 4. Bewusst anders als die Quelle

- **Kein Foto** (D23), deshalb drei Schritte statt vier (J58).
- **Keine Adresse von Nominatim** (`screen-creator.jsx:104-117`): die Quelle
  schickt jeden Standort an einen fremden Dienst. Hier steht der Name der
  Stadt oder „Dein Standort“.
- **Keine Wikipedia-Vorschläge** zur Quelle (`screen-creator.jsx:218-231`):
  ebenfalls ein fremder Dienst mit dem Titel als Suchwort. Die Quelle tippt
  man selbst.
- **Keine Münzen**: `creator.baseCoins`, `creator.sourceCoins`,
  `creator.sourceHint`, `creator.pendingTitle`, `creator.submittedToast` und
  `wallet.myStoryPendingHint` versprechen 12 plus 5 Münzen nach der Freigabe.
  Eine solche Regel gibt es auf dem Server nicht
  (`20261023124500_discovery_rewards.sql:3`). Neue Texte in J59.
- **Nicht auf der Karte**: die Quelle setzt die Geschichte sofort als „In
  Prüfung“ auf die Karte (`app.jsx:1283-1287`) und sagt das in
  `creator.reviewNote`. Hier steht sie nur in „Meine Geschichten“; nach dem
  Einreichen führt der Knopf dorthin (J59).
- **Koordinaten mit S und W** südlich und westlich (E-176).
- **Gewählte Kategorie** mit Rand und Tönung statt weißer Schrift auf der
  Kategoriefarbe; Weiß auf Gelb oder Hellblau hält keine 4,5 : 1.
- **Das violette Band** ist dunkler (`#7C3AC0` bis `#6B2FA8` statt
  `#A855F7`), damit die weiße Schrift 6,5 : 1 hält.
- **Textlänge in Zeichen**, nicht in UTF-16-Einheiten: ein Emoji zählt einmal.

## 5. Neue Texte (Ergänzung, DE und EN)

| Schlüssel | Englisch |
|---|---|
| `creator.reviewPending` | Our editors will review your story. Until it’s approved, only you can see it, under “My stories” in your travel book. |
| `creator.submittedThanks` | Thanks! Your story has been submitted and is now being reviewed. |
| `creator.submitFailed` | Sending didn’t work. Your draft is saved, so just try again in a moment. |
| `creator.tooLong` | Your text is too long to send. Please shorten it a little. |
| `wallet.myStoryDraft` | Draft |
| `wallet.myStoryRejected` | Not approved |
| `wallet.myStoryWithdrawn` | Withdrawn |
| `wallet.myStoriesFailed` | Your stories couldn’t be loaded. Are you online? |

## 6. Tests

- `test/features/creator/domain/story_draft_test.dart`: Prüfung, Grenzen,
  Nutzlast, Länge wie `jsonb::text`, Versuch und Kennungen.
- `test/features/creator/data/supabase_submission_repository_test.dart`:
  Parameter und Antworten der vier Funktionen, Fehlercodes, Kontowechsel,
  Vertrag gegen die Migrationen (Signaturen, Antwortfelder, Zustände, 64 KB).
- `test/features/creator/application/creator_providers_test.dart`: Entwurf je
  Konto, Einreichen, Wiederholen ohne Doppel, Konflikt, Doppeltipp.
- `test/features/creator/presentation/creator_page_test.dart`: Ablauf,
  Fehlersatz, GPS abgelehnt und abgelaufen, Zustände, Hinweis, vier
  Barrierefreiheitsprüfungen hell und dunkel.
- `test/app/account/account_data_wipe_test.dart` und
  `account_switch_test.dart`: der Entwurf geht mit dem Konto, die Liste auch.

Nicht gelaufen: Einreichen gegen die lokale Datenbank (`supabase db reset`,
`test db`). P66 ändert kein SQL; die Kante zum Server deckt der Vertragstest
gegen die Migrationen ab. Am Gerät nicht angesehen.
