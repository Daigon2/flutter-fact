# P73 „Konto löschen“ ehrlich zeigen

Stand 21.12.2026. Grundlage ist D10 in `antworten-dairen-2026-12-21.md`:
`20261216120000_delete_account.sql` geht so nicht live, der produktive Weg
kommt später über einen eng begrenzten Admin-Schritt, und bis dahin darf die
App das Löschen nicht als betriebsbereit zeigen. Register: E-208 und E-209,
Textfrage J72.

## Was sich geändert hat

- **Der Eintrag bleibt.** Beide Stores verlangen das Löschen in der App, also
  steht „Konto löschen“ weiter unter „Rechtliches & Konto“, nur angemeldet.
- **Kein Server-Aufruf mehr.** Ein Tipp öffnet einen Dialog „Dein Konto
  löschen“: In der App geht es gerade nicht, man schreibt eine E-Mail an die
  Löschadresse, wir löschen innerhalb eines Monats (J67) und bestätigen es.
  Darunter wie bisher, was verloren geht und was bleibt. Kein Kästchen, kein
  „Endgültig löschen“.
- **„E-Mail schreiben“** öffnet eine vorbereitete Mail (Betreff „Konto
  löschen“, Text mit Platz für den Username) über den bestehenden
  `LinkOpener`. Geht kein Mailprogramm auf, nennt eine kurze Meldung die
  Adresse. Die Adresse im Dialog ist markierbar.
- **Englisch** hat dieselben Texte, auch die Mail.

## Ein Schalter für den Rückweg

`inAppAccountDeletionLive` in `lib/app/account/account_deletion.dart`, als
`inAppAccountDeletionProvider` gelesen. Steht Dairens neuer Löschweg, wird
er `true`, und das Profil nimmt wieder den P14-Dialog mit Server-Aufruf.

Der alte Weg bleibt vollständig im Code und in den Tests: die P14-Tests
laufen mit überschriebenem Schalter. Zusätzlich tut
`AccountDeletionNotifier.delete()` bei ausgeschaltetem Schalter nichts, damit
auch ein Aufruf am Profil vorbei den Server nicht erreicht. Der Test „der
Standard ist aus, solange D10 offen ist“ fällt beim Umschalten absichtlich.

Was bleibt, wie es war: die Nachfrage beim Start, ob ein früher begonnenes
Löschen fertig wurde (`accountDeletionFollowUpProvider`). Sie ruft nur
`accountExists` und läuft nur mit einer Markierung, die ohne Löschen nicht
entsteht.

## Bauform

- Adresse und Mail-Adresse an einer Stelle: `lib/services/links/legal_links.dart`
  (`accountDeletionEmailAddress`, `accountDeletionMailUri`). Betreff und Text
  werden mit `Uri.encodeComponent` kodiert, weil `queryParameters` Leerzeichen
  als `+` setzt und viele Mailprogramme das wörtlich zeigen (RFC 6068).
- `LinkOpener` blieb unverändert; `open` nimmt jede Adresse, auch `mailto:`.
  `url_launcher` startet sie mit `LaunchMode.externalApplication` direkt.
- Android: `<queries>` bekam `SENDTO` mit `mailto`, aus demselben Grund wie
  der `https`-Eintrag in P72. iOS braucht nichts, weil die App
  `canLaunchUrl` nicht ruft und `LSApplicationQueriesSchemes` nur dafür gilt.
- Der Dialog liegt in
  `lib/features/profile/presentation/widgets/delete_account_by_mail_dialog.dart`,
  die Route reicht den Schalter als `inAppDeletion` an `ProfilePage`.

## Offen

- **J72:** Wortlaut, echte Adresse (heute `kontakt@fact.invalid`, nach RFC 2606
  nie zustellbar) und ob die Frist von einem Monat in der App stehen soll.
- **Ohne Team-Ablauf ist die Zusage leer** (E-209): Heute kann das Team ein
  fremdes Konto nicht löschen (J67). Vor dem Store-Start braucht es den
  geprüften Ablauf, den Dairen in D10 verlangt.
- `docs/store/konto-loeschen.md` beschreibt noch das Löschen in der App. Ein
  Hinweis oben sagt das; der Abschnitt „In der App“ gilt erst nach dem
  Rückschalten.

## Tests

- `test/services/links/legal_links_test.dart`: Schema, Adresse, Kodierung von
  Leerzeichen, Umlauten und Zeilenumbrüchen, `&` und `=` im Text.
- `test/app/account/account_deletion_test.dart`: Standard aus, `delete()` ohne
  Server bei ausgeschaltetem Schalter; alle P14-Fälle mit Schalter an.
- `test/features/profile/presentation/pages/profile_page_test.dart`: Gruppe
  „Konto löschen per E-Mail (P73)“ mit Standard-Schalter (Text, Mail auf
  Deutsch und Englisch, kein Mailprogramm, Abbrechen, 320 px bei doppelter
  Schrift) und Gruppe „Konto löschen (P14)“ mit Schalter an.
