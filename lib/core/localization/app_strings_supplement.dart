import 'package:fact_app/core/localization/app_language.dart';

/// Handgepflegte Oberflächentexte, die die PWA **sichtbar anzeigt, ohne sie
/// als i18n-Schlüssel zu führen**.
///
/// ## Warum es diese Datei gibt
///
/// `CLAUDE.md` verlangt, dass jede Beschriftung über `AppStrings` kommt.
/// `tool/generate_i18n.dart` erzeugt die Tabellen dafür aus der PWA und
/// überschreibt `lib/core/localization/generated/` bei jedem Lauf. Ein von Hand
/// eingetragener Schlüssel wäre dort beim nächsten Lauf weg und würde
/// `--check` rot machen. Es gibt aber Texte, die die PWA dem Nutzer zeigt und
/// trotzdem nicht als Schlüssel führt. Für genau die ist diese Datei der
/// dritte Weg. Sie liegt **außerhalb** von `generated/`, damit der Generator
/// sie nie anfasst. Entscheidung E-39 in `REBUILD_STATUS.md`.
///
/// ## Die Gegenprüfung, die sie wieder abbaut
///
/// Ein Ergänzungs-Eintrag ist eine Notlösung, keine zweite Textquelle.
/// `tool/generate_i18n.dart` prüft deshalb in **beiden** Betriebsarten, dass
/// jeder Schlüssel von hier in der PWA wirklich fehlt. Bekommt die PWA ihn,
/// endet der Generator mit Exit-Code 1 und nennt den Schlüssel, der jetzt aus
/// der Quelle kommt und hier zu löschen ist. `AppStrings` zieht den erzeugten
/// Wert dem Ergänzungs-Wert ohnehin vor, der Umstieg wirkt also sofort und
/// nicht erst beim Aufräumen.
///
/// ## Was hier nicht hineingehört
///
/// Kein erfundener Nutzertext. Ein Schlüssel, den die PWA benutzt, aber
/// niemand je formuliert hat, braucht eine Textentscheidung und keinen
/// Eintrag. Der bekannte Fall ist `audio.dialog.volumeHint` (E-28): die PWA
/// zeigt dem Nutzer wörtlich `🔊 audio.dialog.volumeHint`. Die technische
/// Sperre dafür ist mit dieser Datei weg, der Wortlaut fehlt weiterhin.
///
/// Kein Schlüssel, der in der PWA existiert. Der gehört in die erzeugten
/// Tabellen, und der Generator setzt das durch.
///
/// Die Sprachen sind die aus [AppLanguage]. Kommt eine dazu, meldet der Test
/// in `test/core/localization/app_strings_supplement_test.dart` jede Lücke.
const Map<AppLanguage, Map<String, String>>
supplementTextsByLanguage = <AppLanguage, Map<String, String>>{
  AppLanguage.de: <String, String>{
    // Trennlinie auf Anmeldung und Registrierung (P46, E-125). Die PWA schrieb
    // das Wort fest auf Deutsch ins Markup.
    'auth.divider.or': 'oder',
    // Link aus der Rücksetz-Mail, der sich nicht einlösen ließ (P74). Die PWA
    // kennt den Fall nicht, ihr Link landet im Browser. Wortlaut vorläufig.
    'auth.resetLink.invalid':
        'Dieser Link ist abgelaufen oder wurde schon benutzt. Gib deine E-Mail ein und tippe auf „Vergessen?“, dann bekommst du einen neuen.',
    'auth.resetLink.otherDevice':
        'Öffne den Link auf dem Handy, auf dem du ihn angefordert hast. Oder gib hier deine E-Mail ein und tippe auf „Vergessen?“.',
    // Derselbe Link, während man angemeldet ist (P121, E-693).
    'auth.resetLink.invalidSignedIn':
        'Der Link für ein neues Passwort gilt nicht mehr. Du bist weiter '
        'angemeldet. Einen neuen bekommst du bei der Anmeldung über '
        '„Vergessen?“.',
    'auth.resetLink.otherDeviceSignedIn':
        'Öffne den Link für ein neues Passwort auf dem Handy, auf dem du ihn '
        'angefordert hast. Hier bist du weiter angemeldet.',
    // Nach dem Speichern des neuen Passworts (P121, E-564).
    // Mehr nimmt der Server nicht (P121, E-691).
    'auth.pw.tooLong':
        'Das Passwort ist zu lang. Möglich sind 72 Zeichen, Umlaute und '
        'Emojis zählen mehrfach.',
    'auth.newPw.doneTitle': 'Dein neues Passwort gilt',
    'auth.newPw.doneBody':
        'Melde dich ab jetzt überall damit an. Auf diesem Handy bist du schon angemeldet.',
    // Die Sitzung hat von außen geendet (P121, E-690).
    'login.sessionEnded':
        'Bitte melde dich neu an. Was du auf diesem Handy angefangen hast, ist danach wieder da.',
    // Bestätigungsmail noch einmal senden (P117, J112). Die PWA kennt den Knopf
    // nicht. „Wenn …“ mit Absicht: der Server verrät nicht, ob es das Konto
    // gibt.
    'login.confirmResend': 'Mail noch einmal senden',
    'login.confirmResendWait': 'Noch einmal senden in {n} s',
    'login.confirmResent':
        'Wenn dein Konto noch nicht bestätigt ist, kommt gleich eine neue Mail an {email}. Schau auch im Spam nach.',
    'login.confirmResendRateLimit':
        'Gerade geht keine weitere Mail raus. Warte ein paar Minuten und versuch es dann noch einmal.',
    'login.confirmResendNetwork':
        'Der Server hat nicht geantwortet. Hast du gerade Netz? Versuch es dann noch einmal.',
    // Sammeln ohne Netz (P117, J115), auf der Karte und in der Akte.
    'collect.offlineHint':
        'Ohne Netz kommt der Fund ins Reisebuch, Coins gibt es dafür nicht.',
    'fact.collectPlain': 'Fakt sammeln',
    // Woran es lag, hinter jedem Text aus `failed_text.dart` (P121, E-681).
    'failed.offline': 'Hast du gerade Netz?',
    'failed.ourSide': 'Das liegt an uns, nicht an deinem Netz.',
    // Eine Zahl, die ohne Netz weder geladen noch gemerkt ist (P117, E-330).
    // Zu sehen ist ein Strich, vorgelesen wird dieser Satz.
    'standing.unknownAria': '{what}: noch nicht bekannt',
    'standing.stale':
        'Gerade nicht aktualisiert. Das ist der Stand vom letzten Mal.',
    'standing.unknown': 'Dein Stand ließ sich nicht laden.',
    'map.coinsUnknownAria':
        'Coins: noch nicht bekannt. Tippen für eine Erklärung',
    'map.levelUnknownAria': 'Level noch nicht bekannt',
    // P121, E-502: `map.coinsExplain` der PWA verspricht Coins „für jede
    // gesammelte Geschichte“. Ohne Konto und für Funde von vor der Anmeldung
    // stimmt das nicht.
    'map.coinsWithAccount':
        'Coins bekommst du für jede Geschichte, die du vor Ort mit deinem '
        'Konto sammelst, und für gelöste Rätsel. Ausgeben kannst du sie im '
        'Kiosk im Profil. Coins sind Spielgeld, kein echtes Geld.',
    'map.coinsGuest':
        'Coins bekommst du erst mit einem Konto. Was du bis dahin sammelst, '
        'nimmst du mit, nachträglich gibt es dafür aber keine Coins. Coins '
        'sind Spielgeld, kein echtes Geld.',
    'level.guestNote':
        'Dein Level steigt erst, wenn du mit einem Konto sammelst.',
    'map.levelPop.unknown':
        'Dein Level ist noch nicht geladen. Dafür braucht die App kurz Netz.',
    'kiosk.balanceUnknown':
        'Wie viele Coins du hast, ist gerade nicht bekannt.',
    // Die PWA kennt für den Kontostand keine Einzahl („Du hast 1 Coins.“,
    // E-350, P123). Ersetzen `kiosk.balanceLine` und `kiosk.balanceAria`, bei
    // genau einem fehlenden Coin auch `kiosk.missing`.
    'kiosk.coinLine.one': 'Du hast {n} Coin.',
    'kiosk.coinLine.other': 'Du hast {n} Coins.',
    'kiosk.coinAria.one': 'Kontostand: {n} Coin',
    'kiosk.coinAria.other': 'Kontostand: {n} Coins',
    'kiosk.missingOne':
        'Dir fehlt noch 1 Coin. Sammle eine weitere Geschichte.',
    // Der Pass im Profil (P123). `profil.guestSigninBody` der PWA verspricht
    // gemeinsames Spielen und Kommentare, die es in der ersten Fassung nicht
    // gibt (E-365). `level.nextReward` nennt Coins, die ein Gast nicht
    // bekommt.
    'profil.guestBenefits':
        'Rangliste, Medaillen, Coins und eigene Geschichten gibt es mit einem '
        'kostenlosen Konto. Was du schon gesammelt hast, nimmst du mit.',
    'profil.nextLevel': 'Nächstes Level: {name}',
    // Kategorie, die diese App-Version nicht kennt: Kapitel im Reisebuch, und
    // Name in Karte und Akte, falls der Server keinen mitschickt (P48).
    'cat.unknown': 'Weitere',
    // Ersatz für einen Bildschirm, der beim Bauen scheitert (P131d).
    // `app.crash.*` der PWA bittet, eine technische Meldung zu schicken.
    'app.broken.title': 'Hier ist etwas schiefgegangen',
    'app.broken.body':
        'Das liegt an der App, nicht an dir. Was du gesammelt hast, bleibt gespeichert. Kommt die Seite wieder, schließ die App und öffne sie neu.',
    'app.broken.restart':
        'Das liegt an der App, nicht an dir. Schließ sie und öffne sie neu.',
    'app.broken.toMap': 'Zur Karte',
    'app.broken.part': 'Dieser Teil lässt sich gerade nicht anzeigen.',
    // Audio-Guide (P131a, E-421). Ersetzen `audio.help.greeting`,
    // `audio.beacon.prompt` und `audio.dialog.body` der PWA: die sagen Gesten
    // an, die es hier nicht gibt (J158), und versprechen, dass die Geschichte
    // von selbst losgeht. Von selbst kommen nur der Ton und der Name.
    'audio.help.on': 'Audio-Guide aktiviert.',
    'audio.help.off':
        'Der Audio-Guide ist gerade aus. Schaltest du ihn ein, geht es so.',
    'audio.help.how':
        'Kommst du einer Sehenswürdigkeit nahe, hörst du einen Hinweiston und ihren Namen. Öffnest du die Geschichte, lese ich sie dir vor. Anhalten und beenden kannst du mich unten auf dem Bildschirm. Viel Spaß beim Entdecken.',
    // Mini-Player (P131b). Die Knöpfe heißen wie in der PWA, dazu die beiden,
    // die es dort nur als Geste gibt, und der Fall ohne Stimme.
    'audio.player.again': 'Noch einmal von vorn',
    // Stadt-Intro aus der Geschichte des Tages (P131e). Die PWA schreibt auch
    // bei einer einzigen „1 Geschichten warten“.
    'daily.intro.countOne': 'Eine Geschichte wartet in {city}',
    'audio.player.next': 'Nächste Geschichte',
    'audio.player.noVoice':
        'Das Vorlesen klappt gerade nicht. Vielleicht fehlt deinem Handy die Stimme für diese Sprache.',
    // Stimmen ohne Namen (P121, E-558). Android meldet nur Kennungen.
    'audio.voice.numbered': 'Stimme {n}',
    'audio.voice.online': 'nur online',
    'audio.voice.accent.AT': 'österreichisch',
    'audio.voice.accent.CH': 'schweizerisch',
    'audio.voice.accent.GB': 'britisch',
    'audio.voice.accent.US': 'amerikanisch',
    'audio.voice.accent.AU': 'australisch',
    'audio.voice.accent.IN': 'indisch',
    'audio.beacon.near': '{titel}, {distance} Meter, auf {clock} Uhr.',
    'audio.dialog.bodyTrue':
        'Lass dir die Geschichten vorlesen, statt auf den Bildschirm zu schauen. Auch für blinde und sehbehinderte Menschen gemacht. Kommst du einer Sehenswürdigkeit nahe, hörst du einen Hinweiston und ihren Namen. Öffnest du die Geschichte, liest die App sie dir vor.\n\nTipp für blinde Nutzer: Schalte zusätzlich den Screen-Reader deines Geräts ein (VoiceOver beim iPhone, TalkBack bei Android).\n\nIm Profil kannst du den Modus jederzeit wieder ausschalten.',
    // Schnitzeljagd und Tutorial-Schritt 3 ohne Freunde, bis es die
    // Gruppen-Jagd gibt (P50, J35). Ersetzen `challenge.hero.desc`,
    // `tour.step7.title` und `tour.step7.body` der PWA.
    'challenge.hero.descSolo':
        'Entschlüssele Hinweise, löse Rätsel direkt vor Ort und sammle dabei Fakten.',
    'tour.hunt.title': 'Schnitzeljagd',
    'tour.hunt.body':
        'Unten bei „{tabHunt}“ startest du eine Schnitzeljagd durch die Stadt.',
    // Standort-Erklärkarte (P47, J13). Ersetzt `map.locPrime.body` der PWA,
    // der mit „Er bleibt auf deinem Gerät.“ endet. Das stimmt nicht (E-85):
    // `collect_fact` bekommt Breite und Länge.
    //
    // P121, E-676 und E-677: jede Ursache mit ihrem eigenen Satz.
    'map.gps.approximate':
        'Zum Sammeln braucht FACT deinen genauen Standort. Tippe hier, um ihn zu erlauben.',
    'map.gps.serviceOff':
        'Der Standort an deinem Handy ist ausgeschaltet. Tippe hier, um ihn einzuschalten.',
    // J173: auf der Karte und in der Systemabfrage von iOS steht der kurze
    // Text, der lange hinter dem Link. Die drei Dateien in `ios/Runner/` tragen
    // `map.locPrime.short` wörtlich, `release_config_test.dart` prüft es.
    'map.locPrime.short':
        'FACT zeigt dir Geschichten in deiner Nähe und prüft beim Sammeln, ob du vor Ort bist. Dafür braucht die App deinen Standort.',
    'map.locPrime.detailsLink': 'Was mit deinem Standort passiert',
    // Alle Fälle, in denen der Standort den Server erreicht, dieselben wie in
    // Abschnitt 4 der Datenschutzerklärung: Sammeln, Fußweg (P41), Rundgang
    // (P142), eigene Geschichte (P83, E-238). Wer den Standort an einer weiteren Stelle
    // verschickt, muss diesen Text vorher ändern. Vorläufig, J84.
    'map.locPrime.details':
        'Damit FACT dir zeigt, was um dich herum passiert ist, braucht die App deinen Standort. FACT bekommt ihn nur, wenn du etwas tust, das ihn braucht.\n\nBeim Sammeln prüfen wir damit, ob du vor Ort bist.\n\nSolange du dir mit „Weg zeigen“ einen Weg anzeigen lässt, geht er über unseren Server an den Dienst openrouteservice, der den Fußweg berechnet. Planst du einen Rundgang, geht auch dessen Startpunkt dorthin.\n\nEine Geschichte, die du selbst einreichst, speichern wir mit ihrem Ort. Das ist dein Standort, wenn du keine andere Stelle auf der Karte wählst.',
    // Tutorial, Schritt 4 nur über das Reisebuch (P47, J10).
    'tour.journal.body':
        'Im Reisebuch findest du jede Geschichte wieder, die du gesammelt hast.',
    // Schnitzeljagd, Standort bekannt, aber keine Stadt in der Nähe (P47,
    // J18). Die PWA bittet dort um den Standort, den sie schon hat (E-89).
    'challenge.hotspot.noCityHere':
        'Hier gibt es FACT noch nicht. Schieb die Karte in eine unserer Städte und starte dort.',
    // Rangliste (P10). Der Server liefert Punkte und keine Geschichten, und
    // die PWA zeigt einen Fehler als leere Liste (E-97). Eigener Wortlaut,
    // J23 in `docs/rebuild/fragen.md`.
    'ranking.points.one': '{n} Punkt',
    'ranking.points.other': '{n} Punkte',
    // P121, E-636: wofür es Punkte gibt, stand nirgends.
    'ranking.pointsNote':
        'Jede gesammelte Geschichte bringt {n} Punkte, Rätsel keine.',
    'ranking.weekNote':
        'Jeden Montag beginnt die Woche für alle wieder bei null.',
    'ranking.failed': 'Die Rangliste lässt sich gerade nicht laden.',
    'ranking.cardGone': 'Diese Person steht nicht mehr in der Rangliste.',
    // Schalter im Profil (P10b). Die PWA hat keinen, Wortlaut aus J22.
    'ranking.showMe': 'In der Rangliste zeigen',
    // Konto löschen (P14). Die PWA nennt nur Konto, Username und Rang (E-104)
    // und kennt weder einen zweiten Schritt noch einen unklaren Ausgang.
    // Eigener Wortlaut, J26 in `docs/rebuild/fragen.md`.
    'profil.deleteLosses':
        'Weg sind dann auch deine Sammlung, gemerkte Fakten, Coins, Level, Medaillen und Rätselantworten, ebenso Geschichten, die noch nicht veröffentlicht sind.',
    'profil.deleteKept':
        'Veröffentlichte Geschichten von dir bleiben in der App, aber ohne Hinweis auf dich. Sollen auch sie weg, schreib es dazu.',
    // P79, J346: die Wahl im Löschdialog, und das Passwort davor.
    'profil.deleteStories': 'Auch meine veröffentlichten Geschichten entfernen',
    'profil.deleteStoriesKept':
        'Sonst bleiben sie in der App, aber ohne Hinweis auf dich.',
    'profil.deleteStoriesGone':
        'Dann kann sie niemand mehr lesen, auch wer sie gesammelt hat. Die Coins dafür behalten alle.',
    'profil.deletePassword':
        'Gib zum Schluss dein Passwort ein. So kann niemand sonst dein Konto löschen.',
    'profil.deletePasswordLabel': 'Passwort',
    'profil.deleteWrongPassword': 'Das Passwort stimmt nicht.',
    'profil.deleteForgot': 'Passwort vergessen?',
    'profil.deleteForgotSent':
        'Wir haben dir eine E-Mail geschickt. Öffne den Link darin auf diesem Gerät und leg ein neues Passwort fest. Danach kannst du dein Konto hier löschen.',
    'profil.deleteLeftoversBody':
        'Auf diesem Gerät ließ sich nicht alles davon entfernen. Das holen wir nach, sobald du die App wieder öffnest.',
    'login.errAccountClosed':
        'Dieses Konto wird gerade gelöscht. Sobald das erledigt ist, meist innerhalb einer Stunde, kannst du dich mit derselben Adresse neu registrieren.',
    'profil.deleteUnderstood':
        'Ich weiß, dass niemand mein Konto zurückholen kann.',
    'profil.deleteRunning': 'Konto wird gelöscht …',
    'profil.deleteDoneTitle': 'Dein Konto ist gelöscht',
    'profil.deleteDoneBody':
        'Auch auf diesem Gerät liegt nichts mehr davon. Du kannst FACT als Gast weiter benutzen.',
    // P79: gesperrt ist sofort, gelöscht erst nach dem nächsten Lauf.
    // Vorläufig, Frage J226.
    'profil.deleteClosedTitle': 'Dein Konto ist geschlossen',
    'profil.deleteClosedBody':
        'Niemand kann es mehr benutzen, und auf diesem Gerät liegt nichts mehr davon. Den Rest löschen wir auf unserem Server, meist innerhalb einer Stunde, spätestens innerhalb eines Monats. Darum musst du dich nicht kümmern. Du kannst FACT als Gast weiter benutzen.',
    'profil.deleteStillThereTitle': 'Dein Konto besteht noch',
    'profil.deleteOffline':
        'Keine Verbindung, deshalb wurde nichts gelöscht. Versuch es mit Netz noch einmal.',
    'profil.deleteHasRole':
        'Du hast noch Redaktionsrechte. Lass sie dir erst vom Team entziehen, danach kannst du dein Konto hier löschen.',
    'profil.deleteUnknownTitle': 'Noch nicht sicher',
    'profil.deleteUnknownBody':
        'Es kam keine Antwort vom Server. Vielleicht ist dein Konto schon gelöscht, vielleicht auch nicht. Wir fragen in einer Minute noch einmal nach und sonst, sobald du die App mit Netz wieder öffnest. Du kannst es auch gleich noch einmal versuchen.',
    // Städte-Blatt (P42), wenn es keine Liste gibt. Die PWA hat ihre Städte im
    // Programm und kennt diese Lagen nicht. Eigener Wortlaut, J19 in
    // `docs/rebuild/fragen.md`.
    'map.cities.titleUnknown': 'Unsere Städte',
    // P65: Vorlesetext der Stadtkugel unter Zoom 11. Die PWA hat keinen.
    'map.cityOrb.aria': '{city}, {stories}. Tippen, um hinzufliegen',
    'map.cities.empty':
        'Noch ist keine Stadt freigeschaltet. Schau bald wieder vorbei.',
    'map.cities.failed': 'Die Städte lassen sich gerade nicht laden.',
    // P121, E-553: Hinweis auf der leeren Karte. Die PWA sagte dazu nichts.
    'map.stories.failed':
        'Die Geschichten laden gerade nicht. Sobald es wieder geht, kommen sie von selbst.',
    // Karte zum Ballon, Entscheidung E2: gesammelt wird erst unter 50 m
    // und mit GPS-Genauigkeit bis 30 m (`collect_fact`). Die PWA sammelt
    // bei 150 m und hat für diese Lage keinen Text. Eigener Wortlaut nach
    // Empfehlung, Einspruch in `docs/rebuild/fragen.md`. Einen Schlüssel
    // für die Restdistanz gibt es nicht (P27b): die Entfernung steht in der
    // Handlung („320 m · Weg zeigen“).
    'map.teaser.gpsTooInaccurate':
        'GPS noch zu ungenau. Kurz warten oder unter freien Himmel gehen.',
    // Karte zu einem schon gesammelten Fakt (P101, J86). Die PWA zeigt dort
    // Münzen und „Einsammeln“, beides gibt es nicht noch einmal. Wortlaut
    // vorläufig.
    'map.teaser.collected':
        'Schon gesammelt. Vor Ort kannst du die Geschichte wieder öffnen.',
    // Ein Ballon in der Nähe, nur für Vorleser (P121, E-616). Dahinter steht,
    // was auch auf der Karte zum Ballon steht. Wortlaut vorläufig.
    'map.balloon.label': 'Geschichte: {category}, {distance}, {state}',
    'map.balloon.collected': 'schon gesammelt',
    'map.balloon.open': 'noch nicht gesammelt',
    // Wie weit der gezeigte Weg noch ist (P41). Die PWA sagt nicht, dass ihre
    // Zahl die Luftlinie ist, auch neben einem Fußweg nicht.
    'map.way.onFoot': '{distance} zu Fuß',
    'map.way.beeline': '{distance} Luftlinie',
    // Hinweis unter dem Benutzernamen. Ersetzt `username.hint` der PWA
    // ("Sichtbar in der Rangliste — später änderbar"), der nicht stimmt:
    // der Name wird genau einmal gesetzt
    // (Entscheidung Runde 2, `docs/rebuild/queue.md`), und `set_username`
    // lehnt ein zweites Setzen mit 55000 ab. Die Länge 3 bis 24 ist die Regel
    // der Datenbank. Wortlaut nach Empfehlung, Einspruch in
    // `docs/rebuild/fragen.md`.
    'username.hintOnce':
        'Sichtbar in der Rangliste, 3 bis 24 Zeichen. Lässt sich später nicht ändern.',
    // P121, E-507: was am Benutzernamen nicht stimmt. Die PWA färbt nur das
    // Feld rot und sagt oben „Pflichtfeld“.
    'username.problem.space':
        'Ein Leerzeichen geht hier nicht, ein Unterstrich schon.',
    'username.problem.characters':
        'Erlaubt sind nur a bis z, Ziffern und der Unterstrich.',
    'username.problem.short': 'Mindestens 3 Zeichen.',
    'signup.errUsernameMissing': 'Bitte gib einen Benutzernamen ein.',
    // Die Suche nach der Heimatstadt ging leer aus (P121, E-562).
    'signup.cityMissing':
        'Diese Stadt ist noch nicht dabei. FACT gibt es bisher in {cities}. Du kannst das Feld auch leer lassen.',
    'signup.cityMissingMany':
        'Diese Stadt ist noch nicht dabei. FACT gibt es bisher in {n} Städten. Du kannst das Feld auch leer lassen.',
    'signup.errUsernameChecking':
        'Der Benutzername wird noch geprüft. Versuch es gleich noch einmal.',
    'signup.errUsername':
        'Der Benutzername passt noch nicht. Der Grund steht am Feld.',
    // Der Kopf einer Geschichte ohne eigenes Bild (J172). Die Zeile sagt, was
    // das Foto zeigt, damit es niemand für ein Bild des Ortes hält.
    'fact.head.viewOver': 'Blick über {city}',
    'fact.head.photoOf': 'Foto aus {city}',
    // Nur für Bildschirmleser.
    'fact.head.pictureLabel': 'Bild: {what}',
    // Das freigegebene Nutzerfoto (P127, F14).
    'fact.head.photoBy': 'Foto von {name}',
    'fact.head.communityPhoto': 'Foto aus der Community',

    // ── Rätsel-Sheet, `puzzle-sheet.jsx` ───────────────────────────────
    //
    // Vier sichtbare Texte, keiner davon mit Schlüssel in der PWA. Alle
    // vier stehen wörtlich im JSX, drei als Ternär oder Template-String
    // und einer als nackter Textknoten. Zum Präfix: `puzzle.` trägt in
    // den erzeugten Tabellen bereits das ganze Sheet, von
    // `puzzle.type.detektiv` über `puzzle.compass.N` bis
    // `puzzle.seeResults`. Die vier Namen unten sitzen also in
    // demselben Wörterbuch wie ihre Nachbarn und nicht in einem
    // eigenen.

    // ── Rätsel mit Auswertung auf dem Server (P21) ─────────────────────
    // Eigener Wortlaut. Die PWA wertet im Gerät aus und kennt weder Konto
    // noch Sperre noch einen Server, der nicht antwortet. Was sie schon
    // sagt, kommt aus ihrer Tabelle (`puzzle.*`).
    'puzzle.section.title': 'Rätsel zu diesem Ort',
    'puzzle.signInHint':
        'Mit einem Konto kannst du Rätsel lösen und Coins verdienen.',
    'puzzle.checking': 'Wird geprüft …',
    'puzzle.wrongFinal': 'Leider nicht richtig.',
    'puzzle.lockedToday': 'Ab {time} Uhr darfst du es wieder versuchen.',
    'puzzle.lockedTomorrow':
        'Morgen ab {time} Uhr darfst du es wieder versuchen.',
    'puzzle.lockedUnknown':
        'Deine Versuche sind aufgebraucht. Morgen darfst du wieder raten.',
    'puzzle.alreadySolved':
        'Das hattest du schon gelöst. Coins gibt es dafür nur einmal.',
    'puzzle.outdated':
        'Das Rätsel wurde gerade überarbeitet. Hier ist die neue Fassung, '
        'dein Versuch zählt nicht.',
    'puzzle.gone': 'Dieses Rätsel gibt es gerade nicht.',
    // Rätsel mit Bild (F4). Die PWA zeigt das Bild ohne diese Lagen.
    'puzzle.picture.loading': 'Das Bild lädt',
    'puzzle.picture.failed':
        'Das Bild lädt gerade nicht. Antworten kannst du, sobald es da ist.',
    'puzzle.picture.needsSight':
        'Dieses Rätsel lässt sich nur lösen, wenn man das Bild sieht.',
    // Die Stelle im Bild (F5), nicht in der PWA.
    'puzzle.type.spot': 'Finde die Stelle',
    'puzzle.spot.howTo':
        'Tippe auf die Stelle. Mit zwei Fingern kannst du vergrößern.',
    'puzzle.spot.confirm': 'Hier ist es',
    'puzzle.spot.useList': 'Lieber aus einer Liste wählen',
    'puzzle.spot.usePicture': 'Lieber auf das Bild tippen',
    'puzzle.spot.listOnce':
        'Mit der Liste hast du nur einen Versuch, auf dem Bild zwei.',
    'puzzle.spot.listLater':
        'Du hast schon auf das Bild getippt. Die Liste gibt es erst nach 24 '
        'Stunden wieder.',
    'puzzle.spot.usePictureAgain':
        'Du hast schon auf das Bild getippt, vielleicht auf einem anderen '
        'Gerät. Deine Wahl aus der Liste zählt deshalb nicht. Tippe die '
        'Stelle an.',
    'puzzle.spot.useListAgain':
        'Du hast schon aus der Liste gewählt, vielleicht auf einem anderen '
        'Gerät. Dein Tippen auf das Bild zählt deshalb nicht. Wähle aus der '
        'Liste.',
    'puzzle.spot.found': 'Die gesuchte Stelle ist umrandet.',
    'puzzle.unreadable':
        'Damit können wir nichts anfangen. Ist eine Zahl gefragt? Dann tipp '
        'sie als Ziffer ein. Der Versuch zählt nicht.',
    'puzzle.noReply':
        'Keine Antwort vom Server. Deine Eingabe bleibt stehen. Tipp noch '
        'einmal auf „{button}“, doppelt gezählt wird nichts.',
    'puzzle.loadFailed': 'Die Rätsel ließen sich nicht laden.',
    'puzzle.notInLanguage': 'Dieses Rätsel gibt es noch nicht auf Deutsch.',
    // Ersetzt `puzzle.showTip` der PWA („kostenlos“): seit J30 senkt ein Tipp
    // die Belohnung. Wortlaut entschieden in J78, der Betrag kommt aus
    // `PuzzleRewardRule`.
    'puzzle.hint.ask': 'Tipp anzeigen',
    'puzzle.hint.next': 'Noch einen Tipp anzeigen',
    'puzzle.hint.lowersReward':
        'Jeder Tipp senkt deine Belohnung um {n} Coins.',
    // P121, E-636: der Betrag, von dem abgezogen wird.
    'puzzle.hint.fullReward': 'Ohne Tipp bringt dir das Rätsel {n} Coins.',
    // P121, E-637: nach einem Neustart, wenn schon einer verbraucht ist.
    'puzzle.oneTryLeft': 'Du hast noch einen Versuch.',
    'puzzle.hint.buy': 'Tipp anzeigen für {price}',
    'puzzle.hint.none': 'Zu diesem Rätsel gibt es keinen Tipp.',
    'puzzle.hint.priceChanged':
        'Der Preis hat sich gerade geändert. Bezahlt hast du nichts.',
    'puzzle.hint.tooExpensive': 'Dafür hast du noch nicht genug Coins.',

    // Nach dem Rätsel einer Station.
    // Die Geschichte einer erledigten Station (E-520). Eigener Wortlaut.
    'hunt.story.read': 'Geschichte lesen',
    'hunt.story.afterPuzzle':
        'Dieser Ort gehört zu deiner Schnitzeljagd. Seine Geschichte liest du nach dem Rätsel.',
    'hunt.result.openStory':
        'Tippe auf einen Ort, um seine Geschichte zu lesen.',
    'hunt.station.total.one': 'An dieser Station: +1 Coin',
    'hunt.station.total.other': 'An dieser Station: +{n} Coins',
    'hunt.station.factHere': 'Der Fakt dieser Station liegt noch hier.',
    // Wenn der Fakt einer verpassten Station nicht gesammelt ist.
    'hunt.result.missedOnly.one': '1 verpasst',
    'hunt.result.missedOnly.other': '{n} verpasst',

    // Merken (P09c), wenn der Server nicht mitmacht.
    'fact.saveFailed':
        'Das Merken hat nicht geklappt. Prüf deine Verbindung und versuch es '
        'noch einmal.',
    'fact.unsaveFailed':
        'Der Fakt ist noch gemerkt. Prüf deine Verbindung und versuch es noch '
        'einmal.',
    'fact.saveGone': 'Diesen Fakt gibt es nicht mehr.',
    // Der Satz vor dem Link beim Teilen eines Fakts (P94). Die PWA teilt nur
    // den Titel (`screen-fact.jsx:311-316`); vorläufig gebaut nach dem Muster
    // von `daily.shareText`, Wortlaut offen als J80.
    'fact.shareText': 'FACT · {title}',
    // Die Akte eines archivierten Fakts, den dieses Konto gesammelt hat
    // (P96, J79). Die PWA kennt kein Archiv; Wortlaut vorläufig, offen in J79.
    'fact.archivedNote':
        'Archiviert. Auf der Karte steht diese Geschichte nicht mehr, in '
        'deinem Reisebuch bleibt sie.',
    // Die Akte, wenn der Fakt nicht am Gerät liegt und nicht kommt (E-141).
    'fact.loadFailed': 'Dieser Fakt ließ sich nicht laden.',
    'library.loadFailed': 'Deine Geschichten ließen sich nicht laden.',
    // Geschichte des Tages (P22). Die PWA las alles aus dem Bündel und
    // kannte weder Ladefehler noch eine leere Liste.
    'daily.loadFailed': 'Die Geschichten ließen sich nicht laden.',
    'daily.sendFailed': 'Deine Antwort ist noch nicht angekommen.',
    'daily.gone':
        'Die letzte Geschichte gibt es nicht mehr. Hier ist die nächste.',
    'daily.none': 'Gerade gibt es noch keine Geschichte. Bald kommt die erste.',
    // „1 Städte kennengelernt“ in der PWA (E-515).
    'daily.stats.cityOne': 'Stadt kennengelernt',
    // Warum es gerade keine Jagd gibt oder nur eine mit Vorbehalt (P52).
    // Auf den Dauer-Karten. Wie viele es werden, hängt an den Wegen (E-521).
    'hunt.stopsUpTo.one': 'bis zu 1 Station',
    'hunt.stopsUpTo.other': 'bis zu {n} Stationen',
    // Der Weg aus der Stationsliste zurück auf die Karte (E-522).
    'hunt.toStation': 'Weiter zu Station {n}',
    // Zwischen 50 und 150 m geht das Rätsel schon auf, da ist man noch nicht (E-523).
    'hunt.pill.nearStop': 'Fast da. Geh noch etwas näher heran.',
    // Wer weit weg steht, erfährt es vor dem Start (E-526).
    'hunt.spot.nearestStory': 'Nächste Geschichte {d} entfernt',
    'hunt.farStart.title': 'Bis zur ersten Station sind es etwa {n} Minuten',
    'hunt.farStart.text':
        'So lange gehst du vom Startpunkt aus zu Fuß. Das kommt zu deinen {m} Minuten dazu.',
    'hunt.farStart.go': 'Trotzdem starten',
    'hunt.farStart.other': 'Anderen Startpunkt wählen',
    // Kopf des Assistenten. Erst die Schwierigkeit, dann die Dauer (E-524).
    'challenge.step.both': 'Wie schwer, wie lange?',
    'hunt.gen.noneInLanguage':
        'Auf Deutsch gibt es hier noch keine passenden Rätsel.',
    'hunt.gen.allDone':
        'Hier ist gerade kein Rätsel für dich offen. Du hast sie gelöst oder '
        'musst bis morgen warten.',
    'hunt.gen.progressUnknown':
        'Wir konnten nicht nachsehen, was du schon gelöst hast. Vielleicht '
        'kommt dir etwas bekannt vor.',
    // Kein Fakt passt zu den gewählten Themen (P51). Eigener Wortlaut.
    'challenge.genre.noMatch':
        'Zu deinen Themen gibt es hier noch keine Rätsel. Wähl andere Themen '
        'oder lass die Auswahl leer.',

    // Der Zustand ohne jede Auswahl, `:3046`. Er tritt nur ein, wenn es
    // **weder** eine Nutzerposition **noch** einen Hotspot der Stadt
    // gibt.
    'challenge.hotspot.empty':
        'Für diese Stadt sind noch keine Hotspots vorhanden.',

    // Die drei Schwierigkeitsstufen, Entscheidung 3 von Schritt 39:
    // `hunt.difficulty` steht in der Quelle als roher Datenwert da (`:2828`),
    // und `puzzle_difficulty.dart` verlangt ausdrücklich, dass eine Anzeige
    // über `AppStrings` läuft und nicht über `PuzzleDifficulty.code`. Die
    // Werte sind deshalb hier hinterlegt und sichtbar identisch mit der
    // Quelle; wer künftig englische Wörter will, ändert zwei Zeilen in
    // dieser Datei und keine im Code.
    'challenge.huntPause.difficulty.leicht': 'leicht',
    'challenge.huntPause.difficulty.mittel': 'mittel',
    'challenge.huntPause.difficulty.schwer': 'schwer',

    // Die Vorlesehilfe eines Buchrückens im Reiseführer,
    // `screen-wallet.jsx:968`:
    // `aria-label={`${cityObj.name} öffnen, ${collected} von ${total}`}`.
    //
    // **Ein hartcodierter deutscher Satz für Screenreader**, ohne `t()` und
    // damit ohne Schlüssel. Er trifft genau die Nutzer, die ihn am wenigsten
    // umgehen können: wer die Seite auf Englisch liest und einen Screenreader
    // benutzt, hört Deutsch. Nach E-61 ist das ein Defekt und keine Parität,
    // deshalb steht der englische Wert übersetzt in der anderen Karte.
    //
    // Sichtbar ist auf dem Rücken selbst nur `3/12`. Diese Zeile ist die
    // einzige Stelle, an der die Zahlen als Satz vorkommen, und sie steht
    // deshalb in der Ergänzung und nicht bei der Zählerplatte.
    'wallet.shelfVolumeLabel': '{city} öffnen, {collected} von {total}',

    // Der Platzhalter der Kachel „seit" auf dem Cover,
    // `screen-wallet.jsx:551`:
    // `firstFoundTs ? wltFormatDateShort(firstFoundTs) : '—'`.
    // **Er steht heute immer da**, weil es keinen Leseverlauf mit
    // Zeitstempeln gibt; `CollectedFactsStore` speichert
    // Kennungen in Sammelreihenfolge, ohne Zeit. Die Quelle zeigt
    // an dieser Stelle dasselbe Zeichen, wenn ihr Verlauf leer
    // ist, das ist also kein Platzhalter für fehlenden Code.
    // Eigener Schlüssel und nicht der aus `challenge.huntPause.`:
    // dieser steht für ein fehlendes Datum und nicht für eine
    // fehlende Dauer, und ein Test soll das benennen können.
    // Der dritte Chip im Kopf der Kapitelliste war bis P63
    // `wallet.chaptersTotal` („~{total} gesamt“, ein Ternär aus einem
    // älteren Stand). Seit P63 steht dort `wallet.totalInCity` der PWA
    // vom 25.10.2026 (`screen-wallet.jsx:679`), ohne die Tilde.
    // Medaillen (P23). Namen, Einheiten und Stufen führt die PWA als Daten in
    // `medals.jsx` (`name`, `unit`, `FACT_MEDAL_TIERS`), nicht als Schlüssel.
    // Wortlaut von dort, ohne die weichen Trennstriche.
    'medal.name.collector': 'Geschichtensammler',
    'medal.name.globetrotter': 'Weltenbummler',
    'medal.name.riddler': 'Rätselfuchs',
    'medal.name.walker': 'Fußgänger',
    'medal.name.teamplayer': 'Teamspieler',
    'medal.name.earlybird': 'Frühaufsteher',
    'medal.name.nightowl': 'Nachteule',
    'medal.unit.collector.one': 'Geschichte',
    'medal.unit.collector.other': 'Geschichten',
    'medal.unit.globetrotter.one': 'Stadt mit 10+ Geschichten',
    'medal.unit.globetrotter.other': 'Städte mit 10+ Geschichten',
    'medal.unit.riddler.one': 'Rätsel ohne große Hinweise',
    'medal.unit.riddler.other': 'Rätsel ohne große Hinweise',
    'medal.unit.walker.one': 'km mit FACT',
    'medal.unit.walker.other': 'km mit FACT',
    'medal.unit.teamplayer.one': 'Gruppenrunde',
    'medal.unit.teamplayer.other': 'Gruppenrunden',
    'medal.unit.earlybird.one': 'Geschichte vor 8 Uhr',
    'medal.unit.earlybird.other': 'Geschichten vor 8 Uhr',
    'medal.unit.nightowl.one': 'Geschichte nach 22 Uhr',
    'medal.unit.nightowl.other': 'Geschichten nach 22 Uhr',
    'medal.tier.bronze': 'Bronze',
    'medal.tier.silver': 'Silber',
    'medal.tier.gold': 'Gold',
    'medal.tier.platinum': 'Platin',
    // Neu im Neubau: Medaillen vergibt nur der Server, also nur mit Konto.
    // Die PWA rechnet sie für Gäste lokal. Wortlaut offen in J42.
    'medal.guest': 'Medaillen verdienst du mit einem Konto.',
    // P121, E-502: das Buch zählt jeden Fund, die Medaille nur bestätigte.
    'medal.collectorNote':
        'Hier zählen nur Geschichten, die du mit deinem Konto und mit Netz '
        'gesammelt hast. Deshalb kann die Zahl kleiner sein als in deinem '
        'Buch.',
    // P121, E-635: die Grenzen aus `private.medal_values`, Ortszeit der
    // Stadt.
    'medal.earlybirdNote':
        'Es zählt die Uhr der Stadt, in der du sammelst: von Mitternacht bis '
        '8 Uhr.',
    'medal.nightowlNote':
        'Es zählt die Uhr der Stadt, in der du sammelst: von 22 Uhr bis '
        'Mitternacht.',
    'medal.loadFailed': 'Die Medaillen ließen sich nicht laden.',
    // P62: die Vitrine speichert auf dem Server und kann scheitern; die PWA
    // schreibt nur ins Gerät und kennt den Fall nicht.
    'showcase.saveFailed': 'Die Vitrine ließ sich nicht speichern.',
    // P66, P107: der Creator. Der Ablauf ist neu (Janek, 22.12.2026), die Texte
    // der PWA passen nicht mehr: sie versprechen Münzen (`creator.pendingTitle`),
    // verlangen eine Kategorie (`creator.errCategory`) und fragen alles auf
    // einmal. Die PWA meldet auch nie einen Fehler beim Senden.
    'creator.guest.title': 'Kennst du eine Geschichte?',
    'creator.guest.body':
        'Erzähl, was an einem Ort passiert ist. Du brauchst nur ein '
        'kostenloses Konto.',
    'creator.guest.signIn': 'Anmelden oder Konto erstellen',
    'creator.hint.title': 'Hier weiß ich was',
    'creator.hint.body':
        'Kennst du die Geschichte hinter einem Ort? Schreib sie auf.',
    // P121: ein angefangener Entwurf, Absagen des Servers.
    'creator.hint.draftTitle': 'Noch nicht abgeschickt',
    'creator.hint.draft':
        'Deine Geschichte „{title}“ wartet auf dich. Schreib sie zu Ende.',
    'creator.hint.draftUntitled':
        'Deine angefangene Geschichte wartet auf dich. Schreib sie zu Ende.',
    'creator.tooShort':
        'Deine Geschichte ist noch zu kurz zum Senden. Erzähl ein bisschen '
        'mehr.',
    'creator.limitReached':
        'Heute hast du schon viele Geschichten geschickt. Diese bleibt hier '
        'gespeichert, schick sie morgen ab.',
    'creator.submitFailed':
        'Das Senden hat nicht geklappt. Dein Entwurf bleibt gespeichert, '
        'versuch es gleich noch einmal.',
    'creator.tooLong':
        'Dein Text ist zu lang zum Senden. Kürze ihn bitte etwas.',
    'creator.where.question': 'Wo ist es passiert?',
    'creator.where.search': 'Adresse oder Ort suchen',
    'creator.where.searchShort': 'Suchen',
    'creator.where.address': 'Adresse suchen',
    'creator.where.clear': 'Eingabe löschen',
    'creator.where.searching': 'Einen Moment …',
    'creator.where.found.one': '{n} Vorschlag',
    'creator.where.found.other': '{n} Vorschläge',
    'creator.where.noNumber':
        'Die Nummer {number} kennt die Karte nicht. Schieb den Ballon ans '
        'richtige Haus.',
    'creator.where.nothing':
        'Dazu finden wir nichts. Versuch es ohne Hausnummer oder such den Ort '
        'auf der Karte.',
    'creator.where.offline':
        'Ohne Netz können wir nicht suchen. Die Karte kannst du trotzdem '
        'schieben.',
    'creator.where.unavailable':
        'Die Suche ist gerade nicht erreichbar. Schieb die Karte oder tipp '
        'auf die Stelle.',
    // Nennt den Anbieter und wechselt mit ihm, siehe `placeSearchCreditOf`.
    'creator.where.credit':
        'Was du hier tippst, geht an den Suchdienst Photon von komoot. '
        'Kartendaten: OpenStreetMap.',
    // P109. Die Nennung verlangt openrouteservice.
    'creator.where.creditOrs':
        'Was du hier tippst, geht über unseren Server an den Suchdienst '
        'openrouteservice. © openrouteservice by HeiGIT, Daten von '
        'OpenStreetMap.',
    'creator.where.near': 'Bei {place}',
    'creator.where.here': 'Genau hier',
    'creator.where.adjust':
        'Steht der Ballon daneben? Schieb die Karte oder tipp auf die Stelle.',
    'creator.where.map':
        'Karte. Der Ballon in der Mitte zeigt den Ort. Über die Aktionen '
        'verschiebst du die Karte.',
    'creator.place.change': 'Ort ändern',
    'creator.place.tooFar':
        'Such die Gegend und zoom dann heran, damit der Ort genau stimmt.',
    'creator.place.closer': 'Näher heran',
    'creator.place.confirm': 'Diesen Ort nehmen',
    'creator.place.ownMissing':
        'Dein Standort ist gerade nicht zu finden. Such den Ort auf der '
        'Karte.',
    'creator.place.north': '{distance} nach Norden',
    'creator.place.east': '{distance} nach Osten',
    'creator.place.south': '{distance} nach Süden',
    'creator.place.west': '{distance} nach Westen',
    'creator.place.zoomIn': 'Vergrößern',
    'creator.place.zoomOut': 'Verkleinern',
    'creator.place.outside':
        'Hier gibt es noch keine FACT-Stadt. Einreichen kannst du trotzdem, '
        'die Redaktion entscheidet.',
    'creator.place.public':
        'Nach der Freigabe sehen alle diesen Ort auf der Karte.',
    'creator.write.what': 'Was ist hier passiert?',
    'creator.write.who': 'Wer war dabei?',
    'creator.write.today': 'Was sieht man heute noch davon?',
    'creator.write.placeholder': 'Schreib es so, wie du es erzählen würdest.',
    'creator.write.start': 'Ein paar ehrliche Sätze reichen.',
    'creator.write.missing': 'Noch ein, zwei Sätze, dann geht es weiter.',
    'creator.write.care':
        'Bitte keine Telefonnummern oder Adressen von Privatleuten, und stell '
        'niemanden bloß.',
    'creator.write.next': 'Weiter',
    'creator.name.question': 'Wie heißt deine Geschichte?',
    'creator.name.placeholder': 'z. B. Das Klavier im Hof',
    'creator.name.source': 'Woher weißt du das?',
    'creator.name.optional': 'Wenn du magst.',
    'creator.name.sourcePlaceholder': 'Selbst erlebt, von Oma, aus einem Buch',
    'creator.name.sourceShown':
        'Deine Antwort steht später als Quelle bei der Geschichte.',
    'creator.name.language': 'In welcher Sprache ist sie geschrieben?',
    'creator.name.balloon': 'Welcher Ballon passt?',
    'creator.name.balloonOpen': 'Lass es offen, dann wählt die Redaktion.',
    'creator.name.missing': 'Ein Titel fehlt noch.',
    'creator.name.look': 'Ansehen',
    'creator.look.openCategory': 'Die Kategorie wählt die Redaktion.',
    'creator.look.editors':
        'Die Redaktion liest deine Geschichte, bevor sie erscheint. Sie glättet '
        'Sprache und Form, den Inhalt ändert sie nicht.',
    'creator.look.send': 'Abschicken',
    'creator.sent.tag': 'Wird geprüft',
    'creator.sent.title': 'Deine Geschichte ist unterwegs.',
    'creator.sent.body':
        'Unsere Redaktion liest sie als Nächstes. Danach erscheint sie auf der '
        'Karte, oder sie kommt mit einem Hinweis zu dir zurück. Was daraus '
        'wurde, steht im Reisebuch unter „Meine Geschichten“. Eine Nachricht '
        'bekommst du nicht.',
    'creator.sent.earlier':
        'Schon das erste Senden hatte geklappt, und die Redaktion hat sie '
        'inzwischen freigegeben, in der früheren Fassung. Was du danach geändert '
        'hast, ist nicht dabei.',
    'creator.sent.earlierTitle': 'Deine Geschichte ist schon erschienen.',
    'creator.sent.earlierNamed':
        'Dein Name steht dabei. Du kannst ihn unter „Meine Geschichten“ '
        'ausschalten.',
    'creator.sent.earlierUnnamed':
        'Dein Name steht nicht dabei. Du kannst ihn unter „Meine Geschichten“ '
        'einschalten.',
    'creator.sent.earlierText':
        'Dein geänderter Text liegt noch hier. Wenn du ihn behalten willst, '
        'kopiere ihn jetzt. Danach ist er weg.',
    'creator.sent.copy': 'Meinen Text kopieren',
    'creator.sent.copied': 'Text kopiert',
    'creator.sent.done': 'Fertig',
    'creator.returned.title': 'Deine Geschichte kam zurück',
    'creator.returned.body':
        'Schon das erste Senden hatte geklappt, und die Redaktion hat die '
        'frühere Fassung inzwischen gelesen. Dein Text ist noch da, so wie du '
        'ihn zuletzt geschrieben hast. Schau ihn dir noch einmal an und schick '
        'ihn dann ab.',
    'creator.write.note': 'Hinweis der Redaktion',
    'creator.map.center': 'Geschichte zur Kartenmitte schreiben',
    'creator.entry.title': 'Du schreibst schon an einer Geschichte.',
    'creator.entry.body':
        '„{title}“ ist noch nicht abgeschickt. Fängst du neu an, ist der Text '
        'weg.',
    'creator.entry.untitled':
        'Sie ist noch nicht abgeschickt. Fängst du neu an, ist der Text weg.',
    'creator.entry.keep': 'Weiterschreiben',
    'creator.entry.replace': 'Verwerfen und neu anfangen',
    'creator.entry.revise': 'Verwerfen und die andere überarbeiten',
    'creator.story.failedTitle': 'Das hat nicht geklappt.',
    'creator.story.failed':
        'Die Geschichte ließ sich nicht laden. Hast du gerade Netz?',
    'creator.story.note': 'Das schreibt die Redaktion',
    'creator.story.revise': 'Überarbeiten',
    // P110: eine neue Fassung ist unterwegs, und nie Abgeschicktes.
    'creator.entry.continue': 'Verwerfen und die andere weiterschreiben',
    'creator.story.newer': 'Neuere Fassung ansehen',
    'creator.story.newerTitle': 'Die hast du schon überarbeitet.',
    'creator.story.newerBody':
        'Die neuere Fassung steht im Reisebuch unter „Meine Geschichten“.',
    'creator.story.remove': 'Löschen',
    'creator.story.removeTitle': 'Geschichte löschen?',
    'creator.story.removeBody':
        'Du hast sie noch nicht abgeschickt. Danach ist der Text weg.',
    'creator.state.revised': 'Dazu gibt es schon eine neuere Fassung von dir.',
    'creator.superseded':
        'Zu dieser Geschichte gibt es schon eine neuere Fassung. Du findest '
        'sie im Reisebuch unter „Meine Geschichten“. Dein Text hier bleibt '
        'gespeichert.',
    'creator.state.draft':
        'Sie ist gespeichert, liegt aber noch nicht bei der Redaktion.',
    'creator.state.submitted':
        'Unsere Redaktion liest sie. Bis dahin siehst nur du sie.',
    'creator.state.approved':
        'Sie steht auf der Karte. Einzelne Wörter kann die Redaktion geändert '
        'haben.',
    'creator.state.rejected':
        'Noch passt etwas nicht. Überarbeite sie und schick sie wieder ab.',
    'creator.state.withdrawn': 'Sie wird nicht mehr geprüft.',
    'creator.state.live': 'So steht sie auf der Karte.',
    'creator.state.edited':
        'So steht sie auf der Karte. Die Redaktion hat den Text etwas geändert.',
    'creator.state.takenDown':
        'Die Redaktion hat sie heruntergenommen. Wer sie schon gesammelt hat, '
        'kann sie weiter lesen.',
    // P111: der Name an der Geschichte und was eine Freigabe bringt.
    'creator.byline.label': 'Mit meinem Namen',
    'creator.byline.off': 'Ohne Namen',
    'creator.byline.onUnnamed': 'Mit deinem Benutzernamen',
    'creator.byline.before':
        'Eingeschaltet sehen alle, die deine Geschichte öffnen, deinen '
        'Benutzernamen. Sobald sie erschienen ist, kannst du das jederzeit ändern.',
    'creator.byline.after':
        'Eingeschaltet sehen alle, die deine Geschichte öffnen, deinen '
        'Benutzernamen. Du kannst das jederzeit ändern.',
    'creator.byline.block':
        'Blockiert dich jemand an dieser Geschichte, verschwinden für diese '
        'Person auch deine Geschichten ohne Namen. Daran kann sie merken, von '
        'wem die sind.',
    'creator.byline.blocked':
        'Dein Benutzername ist nicht mehr erlaubt, deshalb steht er hier '
        'nicht.',
    'creator.byline.unsure': 'Das ist vielleicht noch nicht angekommen.',
    'creator.byline.refused': 'Das hat nicht geklappt. Es bleibt, wie es war.',
    'creator.coins.one':
        '{n} Coin, wenn jemand aus der Redaktion deine Geschichte freigibt. '
        'Für selbst freigegebene gibt es keinen.',
    'creator.coins.other':
        '{n} Coins, wenn jemand aus der Redaktion deine Geschichte freigibt. '
        'Für selbst freigegebene gibt es keine.',
    // P127: ein eigenes Foto zur Geschichte.
    'creator.photo.title': 'Foto dazu?',
    'creator.photo.optional':
        'Wenn du eins vom Ort hast. Ohne geht es genauso.',
    'creator.photo.yours': 'Dein Foto',
    'creator.photo.editors':
        'Die Redaktion schaut es sich mit deiner Geschichte zusammen an. Wo du '
        'es aufgenommen hast, schickt FACT nicht mit dem Foto mit.',
    'creator.photo.earlier':
        'Das Foto von deinem letzten Entwurf ist hier nicht dabei. Wähl es '
        'noch einmal aus, sonst geht die Geschichte ohne Foto hinaus.',
    'creator.photo.camera': 'Kamera',
    'creator.photo.library': 'Aus deinen Fotos',
    'creator.photo.other': 'Anderes Foto',
    'creator.photo.remove': 'Foto entfernen',
    'creator.photo.settings': 'Einstellungen',
    'creator.photo.cropTitle': 'Was soll man sehen?',
    'creator.photo.frame': 'Ausschnitt deines Fotos',
    'creator.photo.turn': 'Drehen',
    'creator.photo.left': 'Ausschnitt nach links',
    'creator.photo.right': 'Ausschnitt nach rechts',
    'creator.photo.up': 'Ausschnitt nach oben',
    'creator.photo.down': 'Ausschnitt nach unten',
    'creator.photo.zoomed': 'Vergrößerung {n} Prozent',
    'creator.photo.turned': 'Foto um ein Viertel nach rechts gedreht',
    'creator.photo.moved.left': 'Ausschnitt nach links geschoben',
    'creator.photo.moved.right': 'Ausschnitt nach rechts geschoben',
    'creator.photo.moved.up': 'Ausschnitt nach oben geschoben',
    'creator.photo.moved.down': 'Ausschnitt nach unten geschoben',
    'creator.photo.mine':
        'Ich habe das Foto selbst gemacht und ihr dürft es in FACT zeigen.',
    'creator.photo.mineMissing':
        'Dafür brauchen wir den Haken. Ohne Foto geht es auch.',
    'creator.photo.people':
        'Sind Menschen oder Kennzeichen zu erkennen? Nimm lieber ein anderes.',
    'creator.photo.keep': 'Dieses Foto nehmen',
    'creator.photo.busy': 'Foto wird fertig …',
    'creator.photo.without': 'Ohne Foto weiter',
    'creator.photo.keepOld': 'Altes Foto behalten',
    'creator.photo.trouble.title': 'Das Foto kam nicht dazu',
    'creator.photo.trouble.camera': 'Die Kamera geht gerade nicht',
    'creator.photo.trouble.denied':
        'FACT darf die Kamera auf diesem Handy nicht benutzen. Ein Foto, das '
        'du schon hast, kannst du trotzdem nehmen.',
    'creator.photo.trouble.deniedForever':
        'Die Kamera ist für FACT ausgeschaltet. In den Einstellungen kannst du '
        'sie einschalten, oder du nimmst ein Foto, das du schon hast.',
    'creator.photo.trouble.noCamera':
        'Hier ist keine Kamera zu finden. Nimm ein Foto, das du schon hast.',
    'creator.photo.trouble.unreadable':
        'Die Datei lässt sich nicht als Bild öffnen. Nimm bitte ein anderes '
        'Foto.',
    'creator.photo.trouble.tooSmall':
        'Das Bild ist zu klein und würde unscharf. Die kurze Seite braucht '
        'mindestens 600 Bildpunkte.',
    'creator.photo.trouble.tooLarge':
        'Das Bild ist zu groß für die App. Nimm bitte ein kleineres.',
    'creator.photo.trouble.notSaved':
        'Auf dem Handy war kein Platz für das Foto. Dein Text ist '
        'gespeichert. Räum etwas auf, oder mach ohne Foto weiter.',
    'creator.photo.send.title': 'Es liegt am Foto',
    'creator.photo.send.refused':
        'Dieses Foto konnten wir nicht annehmen. Deine Geschichte ist noch '
        'hier und nicht abgeschickt.',
    'creator.photo.send.limit':
        'Heute hast du schon viele Fotos geschickt, morgen geht es wieder. '
        'Deine Geschichte ist noch hier und nicht abgeschickt.',
    'creator.photo.send.missing':
        'Das Foto liegt nicht mehr auf diesem Handy. Deine Geschichte ist noch '
        'hier und nicht abgeschickt.',
    'creator.photo.send.off':
        'Fotos nehmen wir gerade nicht an. Deine Geschichte ist noch hier und '
        'nicht abgeschickt.',
    'creator.photo.send.offline':
        'Das Senden hat nicht geklappt. Geschichte und Foto bleiben auf diesem '
        'Handy, bis du sie abschickst.',
    'creator.photo.sendWithout': 'Ohne Foto abschicken',
    'creator.photo.sendLater': 'Später abschicken',
    'creator.photo.sendTomorrow': 'Morgen abschicken',
    'creator.photo.state.reserved': 'Dein Foto ist nicht angekommen.',
    'creator.photo.state.uploaded': 'Dein Foto wird geprüft.',
    'creator.photo.state.approved': 'Dein Foto ist freigegeben.',
    'creator.photo.state.published': 'Dein Foto ist zu sehen.',
    'creator.photo.state.hidden':
        'Dein Foto ist ausgeblendet, bis die Redaktion es sich angesehen hat.',
    'creator.photo.state.rejected': 'Dein Foto haben wir nicht genommen.',
    'creator.photo.state.removed': 'Die Redaktion hat dein Foto entfernt.',
    'creator.photo.state.replaced': 'Wir zeigen hier ein anderes Bild.',
    // E-816: das eigene Foto wieder wegnehmen.
    'creator.photo.removeTitle': 'Foto entfernen?',
    'creator.photo.removeBody':
        'Deine Geschichte bleibt, nur das Foto verschwindet. Zurückholen lässt '
        'es sich nicht.',
    'creator.photo.removeOpen':
        'Wer die Geschichte gerade offen hat, sieht es dort noch, bis sie '
        'wieder zu ist.',
    'creator.photo.removing': 'Foto wird entfernt …',
    'creator.photo.removed': 'Dein Foto ist weg. Die Geschichte bleibt.',
    'creator.photo.removeFailed':
        'Das hat nicht geklappt. Dein Foto ist wohl noch da, versuch es bitte '
        'noch einmal.',
    'creator.photo.removeSending':
        'Dein Foto geht gerade hinaus. Versuch es gleich noch einmal.',
    'creator.photo.removeAccount':
        'Du bist nicht mehr mit diesem Konto angemeldet. Melde dich an und '
        'versuch es noch einmal.',
    'creator.photo.reason.person': 'Darauf ist jemand zu erkennen.',
    'creator.photo.reason.plate': 'Darauf ist ein Kennzeichen zu lesen.',
    'creator.photo.reason.wrongPlace': 'Es zeigt einen anderen Ort.',
    'creator.photo.reason.notOwn': 'Es ist wohl nicht von dir.',
    'creator.photo.reason.blurry': 'Es ist unscharf.',
    'creator.photo.reason.unsuitable': 'Es passt nicht zur Geschichte.',
    'fact.toldBy': 'Erzählt von {name}',
    // P66: die Zustände, die der Server kennt und die PWA nicht zeigt.
    'wallet.myStoryDraft': 'Nicht abgeschickt',
    'wallet.myStoryRejected': 'Zurück an dich',
    'wallet.myStoryWithdrawn': 'Zurückgezogen',
    'wallet.myStoryTakenDown': 'Nicht mehr auf der Karte',
    'wallet.myStoriesFailed': 'Deine Geschichten ließen sich nicht laden.',
    // P44b: der Kiosk kauft auf dem Server. Die PWA bucht im Gerät, kennt
    // weder Gäste ohne Kauf noch einen geänderten Preis, kein Netz oder eine
    // Ablehnung, und verspricht Wirkungen, die es im Neubau noch nicht gibt
    // (J60). Seit P44c steht unter Avatar und Profil wieder die Erklärung
    // der PWA; nur Karte und Reisebuch tragen noch diesen Satz (P44d).
    'kiosk.guestHint':
        'Kaufen geht mit einem Konto. Ansehen kannst du alles auch so.',
    'kiosk.priceChanged':
        'Der Preis hat sich gerade geändert, er liegt jetzt bei {n} Coins. '
        'Abgebucht wurde nichts.',
    'kiosk.buyUnreachable':
        'Der Kauf kam nicht durch. Versuch es noch einmal, doppelt bezahlst '
        'du nicht.',
    'kiosk.buyRejected': 'Das ging gerade nicht. Abgebucht wurde nichts.',
    'kiosk.retry': 'Noch einmal versuchen',
    'kiosk.loadFailed': 'Der Kiosk ließ sich nicht laden.',
    'kiosk.equipFailed': 'Die Auswahl ließ sich nicht speichern.',
    'kiosk.cityFrom': 'Ab {n} Geschichten in {city}',
    'kiosk.item.shirt_navy': 'T-Shirt Marineblau',
    'kiosk.item.shirt_forest': 'T-Shirt Waldgrün',
    'kiosk.item.shirt_sun': 'T-Shirt Sonnengelb',
    'kiosk.item.shirt_berry': 'T-Shirt Beere',
    'kiosk.item.shirt_night': 'T-Shirt Nachtschwarz',
    'kiosk.item.shirt_gold': 'T-Shirt Gold',
    'kiosk.item.head_cap_blue': 'Kappe Blau',
    'kiosk.item.head_cap_green': 'Kappe Grün',
    'kiosk.item.head_beanie': 'Mütze',
    'kiosk.item.head_sunhat': 'Sonnenhut',
    'kiosk.item.head_tracht': 'Trachtenhut',
    'kiosk.item.head_laurel': 'Lorbeerkranz',
    'kiosk.item.head_skipper': 'Schiffermütze',
    'kiosk.item.head_tricorn': 'Dreispitz',
    'kiosk.item.head_straw': 'Strohhut',
    'kiosk.item.eyes_sun': 'Sonnenbrille',
    'kiosk.item.back_pack': 'Rucksack',
    'kiosk.item.neck_scarf_muc': 'Schal Weiß-Blau',
    'kiosk.item.neck_scarf_rom': 'Schal Rot-Gold',
    'kiosk.item.sparkle_collect': 'Funkeln beim Sammeln',
    'kiosk.item.trail_dots': 'Fußspur auf der Karte',
    'kiosk.item.trail_gold': 'Goldene Spur',
    'kiosk.item.cover_linen': 'Einband Leinen',
    'kiosk.item.cover_ink': 'Einband Tinte',
    'kiosk.item.cover_leather': 'Ledereinband mit Prägung',
    'kiosk.item.cover_gilded': 'Goldschnitt',
    'kiosk.item.sticker_muc': 'Sticker Frauenkirche',
    'kiosk.item.sticker_rom': 'Sticker Kolosseum',
    'kiosk.item.sticker_reg': 'Sticker Steinerne Brücke',
    'kiosk.item.sticker_pas': 'Sticker Dreiflüsseeck',
    'kiosk.item.sticker_pir': 'Sticker Salzpfanne',
    'kiosk.item.sticker_goe': 'Sticker Gänseliesel',
    'kiosk.item.sticker_bol': 'Sticker Zwei Türme',
    'kiosk.item.frame_simple': 'Profilrahmen Sonnenuntergang',
    'kiosk.item.frame_ocean': 'Profilrahmen Meer',
    'kiosk.item.title_flaneur': 'Flaneur',
    'kiosk.item.title_spurnase': 'Spürnase',
    'kiosk.item.title_chronist': 'Stadtchronist',
    'kiosk.item.title_legende': 'Lebende Legende',
    'kiosk.item.sticker_wei': 'Sticker Goethes Feder',
    'kiosk.item.coat_explorer': 'Entdecker-Mantel',
    // Abgelehntes Sammeln (P69, E-120). Die PWA schreibt die Ablehnung nur ins
    // Protokoll. Vorläufig, Frage J66.
    'collect.notice.clock':
        'Für diesen Fund gab es keine Coins, weil die Uhrzeit deines Handys wohl nicht stimmt. Prüf Datum und Uhrzeit in den Einstellungen, am besten auf automatisch.',
    'collect.notice.distance':
        'Für diesen Fund gab es keine Coins, weil du laut Standort mehr als 50 Meter entfernt warst.',
    'collect.notice.location':
        'Für diesen Fund gab es keine Coins, weil dein Standort zu ungenau war.',
    'collect.notice.fact':
        'Für diesen Fund gab es keine Coins, weil der Fakt gerade nicht freigegeben ist.',
    'collect.notice.account':
        'Für diesen Fund gab es keine Coins, weil du nicht mehr angemeldet bist. Melde dich wieder an, damit deine Funde zählen.',
    'collect.notice.network':
        'Für diesen Fund gab es keine Coins, weil keine Verbindung zum Server zustande kam.',
    'collect.notice.unconfirmed':
        'Dein Fund ist gespeichert, aber der Server hat ihn nicht bestätigt. Vielleicht fehlen dir dafür die Coins.',
    'collect.notice.alreadyCollected':
        'Diesen Fakt hast du schon einmal gesammelt. Coins gibt es dafür nur beim ersten Mal.',
    // P72: die Datenschutzerklärung geht nicht auf, etwa weil kein Browser
    // da ist. Die PWA kennt den Fall nicht, sie öffnet ein Browser-Tab.
    // Vorläufig, Frage J68.
    'legal.privacyOpenFailed':
        'Die Datenschutzerklärung ließ sich nicht öffnen. Du findest sie unter {address}.',
    // P73: Konto löschen per E-Mail, bis Dairens neuer Löschweg live ist
    // (D10). Die PWA hat dafür keinen Text. Vorläufig, Frage J72; die Frist
    // kommt aus J67.
    'profil.deleteByMailTitle': 'Dein Konto löschen',
    'profil.deleteByMailBody':
        'In der App geht das gerade nicht. Versuch es später noch einmal, oder schreib uns eine E-Mail an {address}. Wir fragen dann an der Adresse nach, mit der du bei FACT angemeldet bist. Sobald du dort zustimmst, löschen wir dein Konto innerhalb eines Monats und sagen dir Bescheid.',
    'profil.deleteByMailBtn': 'E-Mail schreiben',
    'profil.deleteByMailOpenFailed':
        'Das E-Mail-Programm ließ sich nicht öffnen. Schreib uns bitte an {address}.',
    'profil.deleteMailSubject': 'Konto löschen',
    'profil.deleteMailBody': 'Bitte löscht mein FACT-Konto.\n\nMein Username: ',
    // Was beim Abmelden verloren geht, weil es nur am Gerät liegt (P121,
    // E-634). Vorläufig, Frage J200.
    'profil.signOutLoses':
        'Das ist nur auf diesem Gerät gespeichert und wird beim Abmelden gelöscht:',
    'profil.signOutLoses.streak.one': 'deine Lese-Serie ({n} Tag)',
    'profil.signOutLoses.streak.other': 'deine Lese-Serie ({n} Tage)',
    'profil.signOutLoses.hunt': 'deine offene Schnitzeljagd',
    'profil.signOutLoses.trip.one': 'deine Reiseliste ({n} Stadt)',
    'profil.signOutLoses.trip.other': 'deine Reiseliste ({n} Städte)',
    'profil.signOutLoses.draft': 'die Geschichte, die du gerade schreibst',
    'profil.signOutLoses.rally': 'die Rallye, die du gerade planst',
    // P90: Mindestalter 16 bei der Registrierung (J69). Die PWA fragt das
    // Alter nicht ab (E-242). Vorläufig, Frage J82.
    'signup.ageConfirm': 'Ich bin mindestens 16 Jahre alt.',
    'signup.errConfirmAge':
        'Bitte bestätige, dass du mindestens 16 Jahre alt bist.',
    // Melden und Blockieren (P84). Die PWA kennt beides nicht, beide Stores
    // verlangen es. Wortlaut vorläufig, offen in J83.
    'moderation.reportStory': 'Geschichte melden',
    'moderation.reportPlayer': 'Melden',
    'moderation.blockAuthor': 'Verfasser blockieren',
    'moderation.blockPlayer': 'Blockieren',
    'moderation.reportStoryTitle': 'Geschichte melden',
    'moderation.reportPlayerTitle': '{name} melden',
    'moderation.reportIntro':
        'Was verstößt gegen unsere Regeln? Wir sehen uns jede Meldung an.',
    'moderation.reason.offensive': 'Beleidigend oder hetzerisch',
    'moderation.reason.sexual': 'Sexuelle Inhalte',
    'moderation.reason.violence': 'Gewalt oder Extremismus',
    'moderation.reason.spam': 'Werbung oder Spam',
    'moderation.reason.personal_data': 'Private Angaben über andere',
    'moderation.reason.impersonation': 'Gibt sich als jemand anderes aus',
    'moderation.reason.incorrect': 'Das stimmt nicht',
    'moderation.reason.other': 'Etwas anderes',
    // Ein Foto melden (P127, F14).
    'moderation.reportPhoto': 'Foto melden',
    'moderation.reportPhotoIntro':
        'Was stimmt mit dem Foto nicht? Wir sehen uns jede Meldung an.',
    'moderation.reason.depicts_me': 'Ich bin darauf zu sehen',
    'moderation.reason.my_photo': 'Das ist mein Foto',
    'moderation.reason.wrongPlace': 'Zeigt nicht diesen Ort',
    'moderation.photoHidden':
        'Danke für deine Meldung. Das Foto ist jetzt ausgeblendet, und wir sehen es uns an.',
    'moderation.photoGone': 'Das Foto ist nicht mehr zu sehen.',
    'moderation.photoGuest':
        'Zum Melden brauchst du ein Konto. Ohne Konto schreib uns eine Mail:\n{address}',
    'moderation.photoMail': 'Mail schreiben',
    'moderation.photoMailSubject': 'Foto melden ({id})',
    // P145, E-883.
    'moderation.commentMailSubject': 'Kommentar melden ({id})',
    'moderation.detailsLabel': 'Was sollen wir noch wissen? (freiwillig)',
    'moderation.send': 'Melden',
    'moderation.reported': 'Danke für deine Meldung. Wir sehen sie uns an.',
    'moderation.alreadyReported':
        'Das hast du schon gemeldet. Wir sehen es uns an.',
    'moderation.blockAuthorTitle': 'Verfasser blockieren?',
    'moderation.blockAuthorBody':
        'Du siehst keine Geschichten mehr von der Person, die diese geschrieben hat. Steht kein Name dabei, erfährst du ihn auch jetzt nicht. Die Person erfährt nichts von dir.',
    'moderation.blockPlayerTitle': '{name} blockieren?',
    'moderation.blockPlayerBody':
        '{name} verschwindet aus deiner Rangliste, und die Spielerkarte siehst du nicht mehr. {name} erfährt davon nichts.',
    'moderation.blockConfirm': 'Blockieren',
    'moderation.blockedAuthor':
        'Blockiert. Geschichten dieser Person siehst du nicht mehr.',
    'moderation.blockedPlayer': '{name} ist blockiert.',
    // Blockierte Personen (P98). Wortlaut vorläufig, offen in J93.
    'moderation.undoLater': 'Das kannst du später wieder aufheben.',
    'moderation.undoWhere':
        'Aufheben kannst du das im Profil unter „{section}“ bei „{page}“.',
    'moderation.blocks.title': 'Blockierte Personen',
    'moderation.blocks.intro':
        'Hier stehen alle, die du blockiert hast. Jeden Block kannst du wieder aufheben.',
    'moderation.blocks.empty': 'Du hast niemanden blockiert.',
    'moderation.blocks.signedOut':
        'Blockieren geht nur mit Konto. Melde dich an, dann siehst du hier deine Liste.',
    'moderation.blocks.unnamedPlayer': 'Person ohne Namen',
    'moderation.blocks.storyAuthor': 'Verfasser von „{title}“',
    'moderation.blocks.untitledStoryAuthor': 'Verfasser einer Geschichte',
    'moderation.blocks.playerScope': 'In deiner Rangliste ausgeblendet',
    'moderation.blocks.storyScope': 'Geschichten ausgeblendet',
    'moderation.blocks.lift': 'Aufheben',
    'moderation.blocks.liftLabel': 'Block aufheben: {name}',
    'moderation.blocks.liftPlayerBody':
        'Du siehst diese Person dann wieder in der Rangliste.',
    'moderation.blocks.liftStoryBody':
        'Du siehst dann wieder alle Geschichten dieser Person.',
    'moderation.blocks.lifted': 'Der Block ist aufgehoben.',
    'moderation.error.accountRequired':
        'Melden und Blockieren gehen nur mit Konto. Melde dich an und versuch es noch einmal.',
    'moderation.error.limit':
        'Du hast heute schon sehr viel gemeldet. Versuch es morgen wieder.',
    'moderation.error.notAvailableYet':
        'Melden und Blockieren sind noch nicht freigeschaltet. Versuch es in ein paar Tagen wieder.',
    'moderation.error.gone': 'Das gibt es nicht mehr.',
    'moderation.error.unavailable':
        'Das hat nicht geklappt. Prüf deine Verbindung und versuch es noch einmal.',
    // Ortsfragen (P130), hinter dem Schalter `aiGuide`. Vorläufig, bis Janek
    // darübergelesen hat; die Einwilligung prüft ein Jurist
    // (nv1-kommentare-faelle.md, Abschnitt 6).
    'placeQuestions.agree': 'Einverstanden',
    'placeQuestions.alreadyAnswered':
        'Diese Frage ist schon beantwortet. Stell sie bitte neu.',
    'placeQuestions.alreadyReported': 'Schon gemeldet.',
    'placeQuestions.answer': 'KI-Antwort',
    'placeQuestions.collectFirst':
        'Sammle die Geschichte zuerst, dann kannst du fragen.',
    'placeQuestions.consent':
        'Hier antwortet eine KI. Deine Frage und unsere Texte zu diesem Ort gehen dafür an Anthropic in den USA. Schreib nichts Persönliches hinein.',
    'placeQuestions.consentFailed':
        'Das ist nicht angekommen. Versuch es bitte noch einmal.',
    'placeQuestions.counterAria': '{n} von {max} Zeichen',
    'placeQuestions.day.1': 'Montag',
    'placeQuestions.day.2': 'Dienstag',
    'placeQuestions.day.3': 'Mittwoch',
    'placeQuestions.day.4': 'Donnerstag',
    'placeQuestions.day.5': 'Freitag',
    'placeQuestions.day.6': 'Samstag',
    'placeQuestions.day.7': 'Sonntag',
    'placeQuestions.decline': 'Lieber nicht',
    'placeQuestions.discard': 'Verwerfen',
    'placeQuestions.fetchAgain': 'Noch einmal holen',
    'placeQuestions.fromSheet': 'Aus: Ortsblatt, {heading}',
    'placeQuestions.fromStory': 'Aus: dieser Geschichte',
    'placeQuestions.left.one': '{n} Frage übrig, neue ab {day}',
    'placeQuestions.left.other': '{n} Fragen übrig, neue ab {day}',
    'placeQuestions.limit': 'Das waren viele Fragen. Weiter geht es {time}.',
    'placeQuestions.limitLater':
        'Das waren viele Fragen. Später geht es weiter.',
    'placeQuestions.linkFailed': 'Die Quelle ließ sich nicht öffnen.',
    'placeQuestions.lost':
        'Die Antwort ist unterwegs verloren gegangen. Noch einmal holen zählt nicht doppelt.',
    'placeQuestions.newVersion':
        'Der Text zur Einwilligung ist neu. Hol dir bitte die neueste Version der App, dann kannst du ihn lesen und wieder fragen.',
    'placeQuestions.none': 'Keine Fragen mehr. Neue gibt es ab {day}.',
    'placeQuestions.nothing':
        'Dazu steht in unseren Texten nichts. Frag gern etwas anderes zu diesem Ort. Diese Frage zählt nicht.',
    'placeQuestions.offline':
        'Fragen brauchen Netz. Dein Text bleibt hier stehen.',
    'placeQuestions.paused':
        'Die Ortsfragen machen gerade Pause. Deine Fragen bleiben dir.',
    'placeQuestions.purchased.one':
        'Deine {n} gekaufte Frage bleibt, falls du es dir anders überlegst.',
    'placeQuestions.purchased.other':
        'Deine {n} gekauften Fragen bleiben, falls du es dir anders überlegst.',
    'placeQuestions.report': 'Antwort melden',
    'placeQuestions.reportFailed':
        'Die Meldung ist nicht angekommen. Versuch es bitte noch einmal.',
    'placeQuestions.reportIntro':
        'Deine Frage und die Antwort gehen dabei an uns.',
    'placeQuestions.reportReason.inappropriate': 'Unangemessen',
    'placeQuestions.reportReason.other': 'Anderer Grund',
    'placeQuestions.reportReason.source_mismatch': 'Passt nicht zur Quelle',
    'placeQuestions.reportReason.untrue': 'Stimmt nicht',
    'placeQuestions.reported': 'Danke, wir sehen uns das an.',
    'placeQuestions.retry': 'Noch einmal',
    'placeQuestions.revised':
        'Diese Geschichte wurde gerade überarbeitet. Fragen gehen bald wieder.',
    'placeQuestions.setting': 'Ortsfragen an die KI erlauben',
    'placeQuestions.settingSub':
        'Deine Fragen gehen dafür an Anthropic in den USA',
    'placeQuestions.signedOut':
        'Du bist nicht mehr angemeldet. Dein Text bleibt hier stehen.',
    'placeQuestions.syncing':
        'Deine Sammlung wird noch abgeglichen. Gleich kannst du fragen.',
    'placeQuestions.today': 'heute um {time}',
    'placeQuestions.tomorrow': 'morgen um {time}',
    'placeQuestions.wait': 'Einen Moment noch.',
    'placeQuestions.yourQuestion': 'Deine Frage: {question}',
    // Kommentare und Herzen (P129), hinter dem Schalter `comments`. Vorläufig,
    // bis Janek darübergelesen hat (nv1-kommentare-faelle.md, Abschnitt 3).
    'comments.empty': 'Warst du dort? Erzähl, was dir aufgefallen ist.',
    'comments.all': 'Alle {n} Kommentare',
    'comments.coinsHint': '2 Coins, sobald dein Kommentar erscheint.',
    'comments.pending': 'Wird noch geprüft. Bis dahin siehst nur du ihn.',
    'comments.live': 'Dein Kommentar ist jetzt für alle zu lesen.',
    'comments.credited.one': '+{n} Coin',
    'comments.credited.other': '+{n} Coins',
    'comments.rejected': 'Nicht veröffentlicht',
    'comments.rejectedBecause': 'Nicht veröffentlicht: {reason}',
    'comments.removed': 'Entfernt',
    'comments.removedBecause': 'Entfernt: {reason}',
    'comments.visible': 'Für alle zu lesen',
    'comments.appeal': 'Siehst du das anders? Schreib an {address}.',
    'comments.reason.offensive': 'Beleidigend',
    'comments.reason.sexual': 'Sexueller Inhalt',
    'comments.reason.violence': 'Gewalt',
    'comments.reason.spam': 'Werbung',
    'comments.reason.personal_data': 'Private Angaben über andere',
    'comments.reason.impersonation': 'Gibt sich als jemand anderes aus',
    'comments.reason.off_topic': 'Hat nichts mit dem Ort zu tun',
    'comments.reason.outdated':
        'Ist inzwischen überholt, danke für den Hinweis',
    'comments.reason.spoiler': 'Verrät ein Rätsel',
    'comments.reason.other': 'Anderer Grund',
    'comments.failure.notCollected':
        'Sammle die Geschichte zuerst, dann kannst du schreiben.',
    'comments.failure.syncing':
        'Deine Sammlung wird noch abgeglichen. Gleich kannst du schreiben.',
    'comments.failure.usernameRequired':
        'Kommentare stehen unter deinem Benutzernamen. Such dir zuerst einen aus.',
    'comments.failure.factArchived':
        'Diese Geschichte ist archiviert. Neue Kommentare gehen nicht mehr.',
    'comments.failure.link':
        'Links gehen hier nicht. Schreib es bitte in eigenen Worten.',
    'comments.failure.repeated': 'Das hast du gerade schon geschrieben.',
    'comments.failure.factLimit':
        'Drei Kommentare je Geschichte sind die Grenze. Lösch einen, dann ist wieder Platz.',
    'comments.failure.dayLimit':
        'Zehn Kommentare am Tag sind die Grenze. Weiter geht es {time}.',
    'comments.failure.dayLimitLater':
        'Zehn Kommentare am Tag sind die Grenze. Morgen geht es weiter.',
    'comments.failure.paused':
        'Drei deiner Kommentare mussten wir ablehnen. Ab {date} kannst du wieder schreiben.',
    'comments.failure.pausedLater':
        'Drei deiner Kommentare mussten wir ablehnen. Du kannst gerade nichts Neues schreiben.',
    'comments.failure.offline': 'Kein Netz. Dein Text bleibt hier stehen.',
    'comments.failure.unclear':
        'Wir wissen noch nicht, ob dein Kommentar angekommen ist.',
    'comments.failure.accountRequired':
        'Du bist nicht mehr angemeldet. Dein Text bleibt hier stehen.',
    'comments.failure.factUnavailable': 'Diese Geschichte gibt es nicht mehr.',
    'comments.failure.disabled': 'Kommentare sind gerade abgeschaltet.',
    'comments.failure.badLength': 'Ein Kommentar hat höchstens 500 Zeichen.',
    'comments.failure.unexpected':
        'Das hat nicht geklappt. Versuch es bitte noch einmal.',
    'comments.loadFailed': 'Kommentare brauchen Netz.',
    'comments.listFailed': 'Das ließ sich nicht laden. Prüf deine Verbindung.',
    'comments.today': 'heute um {time}',
    'comments.tomorrow': 'morgen um {time}',
    'comments.retry': 'Noch einmal',
    'comments.sendAgain': 'Noch einmal senden',
    'comments.counterAria': '{n} von {max} Zeichen',
    'comments.delete': 'Löschen',
    'comments.deleteTitle': 'Kommentar löschen?',
    'comments.deleteBody': 'Das lässt sich nicht rückgängig machen.',
    'comments.deleteFailed':
        'Der Kommentar ist noch da. Prüf deine Verbindung und versuch es noch einmal.',
    'comments.nameHidden': 'Name ausgeblendet',
    'comments.you': 'Du',
    'comments.storyAuthor': 'Hat die Geschichte geschrieben',
    'comments.more': 'Mehr anzeigen',
    'comments.less': 'Weniger anzeigen',
    'comments.options': 'Melden oder blockieren: {name}',
    'comments.language.de': 'auf Deutsch',
    'comments.language.en': 'auf Englisch',
    'comments.minutesAgo.one': 'vor {n} Minute',
    'comments.minutesAgo.other': 'vor {n} Minuten',
    'comments.hoursAgo.one': 'vor {n} Stunde',
    'comments.hoursAgo.other': 'vor {n} Stunden',
    'comments.daysAgo.one': 'vor {n} Tag',
    'comments.daysAgo.other': 'vor {n} Tagen',
    'comments.likeFailed':
        'Das Herz ist nicht angekommen. Versuch es noch einmal.',
    'comments.likeLimit':
        'Für heute sind es genug Herzen. Morgen geht es weiter.',
    'comments.likeGone': 'Dieser Geschichte kannst du kein Herz mehr geben.',
    'comments.mine.title': 'Meine Kommentare',
    'comments.mine.empty': 'Du hast noch nichts geschrieben.',
    'comments.mine.signedOut':
        'Melde dich an, dann siehst du hier deine Kommentare.',
    'comments.mine.storyGone': 'Geschichte nicht mehr verfügbar',
    'comments.news.one': '{n} neuer Kommentar',
    'comments.news.other': '{n} neue Kommentare',
    'comments.newsAria': '{tab}, neue Kommentare',
    'comments.review.title': 'Kommentare prüfen',
    'comments.review.pending': 'Wartend',
    'comments.review.reported': 'Gemeldet',
    'comments.review.unchecked': 'Nicht angesehen',
    'comments.review.refused': 'Abgelehnt',
    'comments.review.empty': 'Hier ist gerade nichts zu tun.',
    'comments.review.notAllowed': 'Diese Seite ist nur für die Moderation.',
    'comments.review.notReady':
        'Die Prüfseite ist auf dem Server noch nicht freigeschaltet.',
    'comments.review.approve': 'Freigeben',
    'comments.review.reject': 'Ablehnen',
    'comments.review.remove': 'Entfernen',
    'comments.review.check': 'Angesehen',
    'comments.review.restore': 'Doch zeigen',
    'comments.review.rejectTitle': 'Kommentar ablehnen',
    'comments.review.removeTitle': 'Kommentar entfernen',
    'comments.review.reasonIntro':
        'Die Person sieht den Grund unter „Meine Kommentare“.',
    'comments.review.note': 'Notiz an die Person, sie liest das',
    'comments.review.noteNeeded': 'Bei „Anderer Grund“ braucht es eine Notiz.',
    'comments.review.hits': 'Prüfliste: {words}',
    'comments.review.refusals.one': '{n} Ablehnung in 90 Tagen',
    'comments.review.refusals.other': '{n} Ablehnungen in 90 Tagen',
    'comments.review.reports.one': '{n} offene Meldung',
    'comments.review.reports.other': '{n} offene Meldungen',
    'comments.review.deleted':
        'Inzwischen von der Person gelöscht. So stand es in der Meldung:',
    'comments.review.unnamed': 'Ohne Benutzernamen',
    'comments.review.conflict': 'Schon entschieden. Die Liste ist neu geladen.',
    'comments.review.unclear':
        'Wir wissen nicht, ob das angekommen ist. Tipp noch einmal, es zählt nur einmal.',
    'comments.name.title': 'Dein Benutzername',
    'comments.name.body':
        'Unter diesem Namen lesen andere deine Kommentare. Du kannst ihn nur einmal wählen.',
    'comments.name.save': 'Namen nehmen',
    'comments.name.failed':
        'Der Name ließ sich nicht speichern. Prüf deine Verbindung und versuch es noch einmal.',
    'moderation.blockCommentBody':
        'Du siehst keine Kommentare von {name} mehr, und {name} verschwindet aus deiner Rangliste. {name} erfährt davon nichts.',
    'moderation.reportCommentTitle': 'Kommentar melden',
    'moderation.blockUnnamedTitle': 'Person blockieren?',
    'moderation.blockUnnamedBody':
        'Du siehst keine Kommentare dieser Person mehr, und sie verschwindet aus deiner Rangliste. Sie erfährt davon nichts.',
    'moderation.blockedUnnamed': 'Die Person ist blockiert.',
    'comments.appealSubject': 'Mein Kommentar {id}',
    'moderation.blockPlayerBodyWithComments':
        '{name} verschwindet aus deiner Rangliste, und Spielerkarte und Kommentare siehst du nicht mehr. {name} erfährt davon nichts.',
    'moderation.blocks.playerScopeWithComments':
        'In Rangliste und Kommentaren ausgeblendet',
    'moderation.blocks.liftPlayerBodyWithComments':
        'Du siehst diese Person dann wieder in der Rangliste und auch ihre Kommentare.',
    'comments.name.hint':
        '3 bis 24 Zeichen: Buchstaben ohne Umlaute, Ziffern und _',
    // Namensfilter (P84): der Server lehnt den Namen ab (23514).
    'username.notAllowed': 'Nicht erlaubt',
    // P83: Pflichtangaben. Die PWA versteckt das Impressum
    // (`FACT_IMPRESSUM_READY`, `screen-profil.jsx:2162`) und hat weder Hilfe,
    // Lizenzseite, Version noch einen Kartennachweis (E-247, E-249). Der
    // Text des Impressums folgt dem Entwurf `docs/legal/impressum.de.md`;
    // alles vorläufig, J84.
    'profil.support': 'Hilfe und Kontakt',
    'profil.supportOpenFailed':
        'Das E-Mail-Programm ließ sich nicht öffnen. Schreib uns bitte an {address}.',
    'profil.supportMailSubject': 'FACT: Frage oder Problem',
    'profil.supportMailBody': 'Worum geht es?\n\n\n\nFACT-Version: {version}',
    'profil.licenses': 'Open-Source-Lizenzen',
    'profil.version': 'Version {version}',
    'imprint.operator': 'Angaben gemäß § 5 DDG',
    'imprint.country': 'Deutschland',
    'imprint.contact': 'Kontakt',
    'imprint.email': 'E-Mail: {address}',
    'imprint.responsible':
        'Verantwortlich für den Inhalt nach § 18 Abs. 2 MStV',
    'imprint.dispute': 'Verbraucherstreitbeilegung',
    'imprint.disputeBody':
        'Wir sind nicht bereit und nicht verpflichtet, an Streitbeilegungsverfahren vor einer Verbraucherschlichtungsstelle teilzunehmen.',
    'imprint.mapData': 'Kartendaten',
    'imprint.mapDataBody':
        'Kartendaten © OpenStreetMap-Mitwirkende, verfügbar unter der Open Database License. Kartenkacheln von OpenFreeMap, Kartenschema © OpenMapTiles.',
    // Kartennachweis, immer sichtbar auf der Karte (P83). Die PWA schaltet
    // ihn auf der Hauptkarte ab (`attributionControl: false`,
    // `screen-map.jsx:2934`, E-247).
    'map.attribution.show': 'Kartenquellen anzeigen',
    'map.attribution.hint': 'Öffnet die Urheberrechtsseite von OpenStreetMap',
    'map.attribution.openFailed':
        'Die Seite ließ sich nicht öffnen. Du findest sie unter {address}.',
    // Bildnachweis für alle Bilder, mit der Zurückhaltung vor einem offenen
    // Rätsel (F1, E-410, E-413). Die PWA kennt weder Lizenz noch Warnung.
    'thenAndNow.hint': 'So sah es hier früher aus',
    'thenAndNow.loadFailed': 'Das Bild lädt gerade nicht',
    'thenAndNow.retry': 'Nochmal',
    'thenAndNow.rotate': 'Drehen',
    'thenAndNow.zoomIn': 'Vergrößern',
    'thenAndNow.zoomOut': 'Verkleinern',
    'thenAndNow.curtain': 'Vorhang',
    'thenAndNow.share': 'Damals {percent} Prozent',
    'thenAndNow.guide.unknown': 'Aufgenommen mit Blick nach {direction}',
    'thenAndNow.guide.far':
        'Aufgenommen mit Blick nach {direction}, {distance} von hier',
    'thenAndNow.guide.walk': 'Noch {distance}, dann nach {direction} schauen',
    'thenAndNow.guide.hold': 'Bleib kurz stehen',
    'thenAndNow.guide.right': 'Dreh dich nach rechts',
    'thenAndNow.guide.left': 'Dreh dich nach links',
    'thenAndNow.guide.look': 'Schau nach {direction}',
    'thenAndNow.guide.aligned': 'Ungefähr hier stand die Kamera',
    'pictureCredit.author': 'Urheber: {author}',
    'pictureCredit.noAuthor': 'Urheber unbekannt',
    'pictureCredit.titleOnly': '„{title}“, Urheber unbekannt',
    'pictureCredit.noLicense': 'Lizenz nicht angegeben',
    'pictureCredit.source': 'Quelle: {name}',
    'pictureCredit.mayReveal': 'Die Quelle kann die Lösung verraten.',
    'pictureCredit.showAnyway': 'Trotzdem zeigen',
    // Bildnachweise der Stadt-Intros (P95). Die PWA zeigt nur eine Zeile ohne
    // Titel und ohne Links (E-265). Wortlaut vorläufig, J89.
    'cityintro.credit.label': 'Bildnachweis: {credit}',
    'cityintro.credit.hint': 'Öffnet den vollständigen Nachweis',
    'cityintro.credit.title': 'Bildnachweis',
    'cityintro.credit.pageTitle': 'Bildnachweise',
    'cityintro.credit.pageIntro':
        'Diese Fotos zeigt FACT in den Einführungen zu den Städten. Danke an alle, die sie freigegeben haben.',
    'cityintro.credit.titleBy': '„{title}“ von {author}',
    'cityintro.credit.editedBy': 'bearbeitet von {editor}',
    'cityintro.credit.changes': 'Ausschnitt, verkleinert',
    'cityintro.credit.changesPlates': 'Autokennzeichen unkenntlich gemacht',
    'cityintro.credit.changesTint': 'eingefärbt',
    'cityintro.credit.changesTintSome': 'auf manchen Karten eingefärbt',
    'cityintro.credit.source': 'Quelle: Wikimedia Commons',
    'cityintro.credit.original': 'Original bei Flickr',
    'cityintro.credit.license': 'Lizenz: {name}',
    'cityintro.credit.publicDomain': 'gemeinfrei',
    'cityintro.credit.publicDomainLink': 'Gemeinfrei, Erklärung des Urhebers',
    'cityintro.credit.openFailed':
        'Die Seite ließ sich nicht öffnen. Du findest sie unter {address}',
    // Die Runde mit Freunden (P126). Texte des Prototyps unter `rally.quick.*`
    // bleiben, wo sie stimmen; hier steht, was wir anders halten.
    'round.setup.body':
        'Jeder spielt auf dem eigenen Handy. Die Route beginnt in eurer Nähe.',
    'round.setup.minutes': 'Min',
    'round.setup.start.loading': 'Stationen werden geladen …',
    'round.setup.start.loadFailed':
        'Die Stationen laden gerade nicht. Prüft eure Verbindung.',
    'round.setup.start.missing':
        'Kein Standort gefunden. Wählt den Startpunkt auf der Karte.',
    'round.setup.start.vague':
        'Euer Standort ist gerade zu ungenau. Wählt den Startpunkt auf der Karte.',
    'round.setup.start.allow': 'Standort freigeben',
    'round.setup.start.pick': 'Startpunkt wählen',
    'round.setup.start.other': 'Anderer Startpunkt',
    'round.setup.start.own': 'Bei uns starten',
    'round.setup.start.here': 'Start: hier in der Nähe',
    'round.setup.start.hereBody':
        'Die anderen sehen ihn nur auf etwa 100 m genau.',
    'round.setup.start.chosen': 'Start: euer Punkt auf der Karte',
    'round.setup.start.moved': 'Start: {name}, {distance} von euch',
    'round.setup.start.movedChosen':
        'Start: {name}, {distance} von eurem Punkt',
    'round.setup.start.somewhere': 'ein guter Fleck',
    'round.setup.walk.one':
        'Etwa eine Minute zu Fuß, schon in eurer Zeit eingerechnet.',
    'round.setup.walk.other':
        'Etwa {n} Minuten zu Fuß, schon in eurer Zeit eingerechnet.',
    'round.setup.stations': 'Stationen',
    'round.setup.length': 'zu Fuß',
    'round.setup.time': 'Minuten etwa',
    'round.setup.sketch':
        '{stations} Stationen, {distance} zu Fuß, etwa {minutes} Minuten.',
    'round.setup.another': 'Andere Route',
    'round.setup.noOther': 'Mehr Stationen gibt es hier gerade nicht.',
    'round.setup.tooThin':
        'Hier gibt es zu wenige Stationen. Wählt einen anderen Startpunkt.',
    'round.setup.tooThinLonger':
        'Hier gibt es zu wenige Stationen für {n} Minuten. Wählt mehr Zeit oder einen anderen Startpunkt.',
    'round.setup.invite': 'Freunde einladen',
    'round.setup.needsAccount':
        'Dafür brauchst du ein Konto. Mitspielen geht auch ohne.',
    'round.setup.existing.title': 'Du bist schon in einer Runde',
    'round.setup.existing.body':
        'Eine neue geht erst, wenn die alte vorbei ist oder du sie verlässt.',
    'round.existing.back': 'Zurück zu deiner Runde',
    'round.setup.map.title': 'Wo startet ihr?',
    'round.setup.map.hint':
        'Schiebt die Karte, bis der Startpunkt unter der Fahne liegt. Genau diesen Punkt sehen die anderen.',
    'round.setup.map.confirm': 'Hier starten',
    'round.setup.map.own': 'In unsere Nähe',
    'round.setup.map.label': 'Karte mit dem Startpunkt in der Mitte',
    'round.sending': 'Einen Moment …',
    'round.retry': 'Noch mal versuchen',
    'round.name.tooLong': 'Höchstens {n} Zeichen.',
    'round.name.noLetter':
        'Mindestens ein Buchstabe oder eine Zahl muss dabei sein.',
    'round.name.hidden': 'Da ist ein Zeichen drin, das man nicht sieht.',
    'round.name.notAllowed': 'Diesen Namen können wir nicht nehmen.',
    'round.fail.offline': 'Eine Runde braucht Netz. Es bleibt alles stehen.',
    'round.fail.unavailable':
        'Das klappt gerade nicht. Versuch es gleich noch mal.',
    'round.fail.noStations':
        'Hier passt gerade keine Route zusammen. Wählt einen anderen Startpunkt.',
    'round.fail.already': 'Du bist schon in einer Runde.',
    'round.fail.account': 'Dafür brauchst du ein Konto.',
    'round.fail.tooMany': 'Versuch es um {time} noch mal.',
    'round.fail.update': 'Bitte aktualisiere FACT, dann kannst du mitspielen.',
    'round.fail.notFound': 'Zu diesem Code gibt es keine Runde.',
    'round.fail.full': 'Diese Runde ist voll ({n} Personen).',
    'round.fail.halfOver':
        'Die Runde ist schon über der Hälfte. Jetzt kann niemand mehr einsteigen.',
    'round.fail.removed': 'Du bist nicht mehr dabei.',
    'round.own.open.title': 'Eure Runde steht',
    'round.own.open.body': 'Schon dabei: {n}',
    'round.own.open.action': 'Zum Warteraum',
    'round.own.running.body': 'Station {n} von {total}',
    'round.own.running.done': 'Dein Team hat alle Stationen geschafft.',
    'round.own.running.action': 'Weiterspielen',
    'round.own.finished.title': 'Eure Runde ist vorbei',
    'round.own.finished.body': 'Seht nach, wie ihr abgeschnitten habt.',
    'round.own.finished.action': 'Ergebnis ansehen',
    'round.own.cancelled.title': 'Die Runde fällt aus',
    'round.own.cancelled.action': 'Ansehen',
    'round.choice.huntRuns':
        'Deine Schnitzeljagd läuft noch. Hier geht es weiter.',
    'round.signOut':
        'Du bist gerade in einer Runde. Mit dem Abmelden verlässt du sie.',
    'round.report.done': 'Danke, wir sehen uns das an.',
    'round.report.failed': 'Das ging gerade nicht. Versuch es gleich noch mal.',
    'round.trial.title': 'Probebetrieb ohne Server',
    'round.trial.answers':
        'Richtig ist hier immer die erste Auswahl, beim Kompass Norden und sonst die 7. Bei der Schätzfrage darfst du frei tippen.',
    'round.trial.addMate': 'Mitspielerin hinzufügen',
    'round.trial.nobody': 'Gerade passt niemand mehr dazu.',
    'round.trial.invite': 'Einladung bekommen',
    'round.trial.invited': 'Dein Code: {code}',
    'round.trial.noRoute':
        'Hier gibt es keine Route. Erlaube den Standort oder wähle eine andere Stadt.',
    'round.join.title': 'Deine Freunde warten',
    'round.join.body':
        'Lass dir den Code sagen oder schicken. Er hat fünf Zeichen.',
    'round.join.code': 'Code der Runde',
    'round.join.wrongCharacter': 'Das Zeichen {char} kommt in keinem Code vor.',
    'round.join.offline':
        'Zum Beitreten brauchst du Netz. Dein Code bleibt stehen.',
    'round.join.city': 'Runde in {city}',
    'round.join.start': 'Start in der Nähe von {place}',
    'round.join.minutes': '{n} Minuten',
    'round.join.stations': '{n} Stationen',
    'round.join.late': 'Die Runde läuft schon. Du steigst direkt ein.',
    'round.join.huntWaits': 'Deine Schnitzeljagd wartet so lange.',
    'round.join.guest':
        'Ohne Konto spielst du normal mit. Fakten und Coins sammelst du nur mit Konto.',
    'round.join.other': 'Du bist gerade in einer anderen Runde.',
    'round.join.switch': 'Dort gehen und hier mitmachen',
    'round.join.own': 'In dieser Runde bist du schon.',
    'round.room.title': 'Eure Runde',
    'round.room.howJoin':
        'Deine Freunde tippen in FACT auf „Spielen“ und dann auf „Mit Code beitreten“.',
    'round.room.howJoinPicture':
        'Mit der Kamera scannen. Oder in FACT auf „Spielen“ tippen und dann auf „Mit Code beitreten“.',
    'round.room.shareText':
        'Spiel mit bei unserer FACT-Rallye! Tippe in FACT auf „Spielen“, dann auf „Mit Code beitreten“. Der Code ist {code}.',
    'round.room.shareCopied': 'Einladung kopiert. Füg sie in euren Chat ein.',
    'round.room.copyFailed': 'Kopieren ging nicht. Lies den Code einfach vor.',
    'round.room.inviteMore': 'Fehlt noch jemand?',
    'round.room.nobody':
        'Noch bist du allein. Wer beitritt, taucht hier von selbst auf.',
    'round.room.joined': '{name} ist dabei.',
    'round.room.someone': 'Mitspieler',
    'round.room.missing': 'Für zwei Teams fehlt noch eine Person.',
    'round.room.oneTeam': 'Als ein Team spielen',
    'round.room.alone':
        'Du kannst allein starten. Bis zur Hälfte der Zeit kann noch jemand dazukommen.',
    'round.room.ready':
        'Alle da? Bis zur Hälfte der Zeit kann noch jemand dazukommen.',
    'round.room.waitBody':
        'Lass die App offen, dann siehst du, wenn es losgeht.',
    'round.room.leadSilent':
        '{name} meldet sich gerade nicht. Du kannst auch starten.',
    'round.room.noLead':
        'Der Gastgeber ist gegangen. Starten kann jetzt jeder von euch.',
    'round.room.tip':
        'Lass den Standort an, dann öffnen sich die Fragen von selbst.',
    'round.room.startNear': 'Start in der Nähe von',
    'round.room.showStart': 'Auf der Karte zeigen',
    'round.room.more': 'Mehr zu {name}',
    'round.room.removeInfo':
        'Wen du herausnimmst, der kommt mit diesem Code nicht mehr hinein.',
    'round.room.remove': 'Aus der Runde nehmen',
    'round.room.report': 'Melden',
    'round.room.renew': 'Neuer Code',
    'round.room.renewTitle': 'Neuen Code holen?',
    'round.room.renewBody':
        'Der alte gilt dann nicht mehr. Wer schon dabei ist, bleibt dabei.',
    'round.room.leave': 'Runde verlassen',
    'round.room.leaveTitle': 'Runde verlassen?',
    'round.room.leaveBody':
        'Bis zur Hälfte der Zeit kommst du mit dem Code zurück.',
    'round.room.leaveLeadBody':
        'Die Runde bleibt offen, starten darf dann jemand anderes. Bis zur Hälfte der Zeit kommst du mit dem Code zurück.',
    'round.room.cancel': 'Runde absagen',
    'round.room.cancelTitle': 'Runde absagen?',
    'round.room.cancelBody':
        'Sie ist dann für alle vorbei und der Code gilt nicht mehr.',
    'round.room.cancelConfirm': 'Absagen',
    'round.room.offline.title': 'Keine Verbindung',
    'round.room.offline.body':
        'Du siehst den letzten Stand. Sobald du Netz hast, geht es weiter.',
    'round.room.cancelled.title': 'Die Runde ist abgesagt',
    'round.room.cancelled.body': 'Du kannst jederzeit selbst eine aufmachen.',
    'round.room.expired.title': 'Die Runde ist abgelaufen',
    'round.room.expired.body':
        'Ein Warteraum bleibt drei Stunden offen. Macht einfach eine neue auf.',
    'round.room.gone.title': 'Diese Runde gibt es nicht mehr',
    'round.room.removed.body': 'Der Gastgeber hat dich aus der Runde genommen.',
    'round.room.ok': 'Alles klar',
    // Die Rallye mit Freunden (P126, R5). Der Prototyp verspricht an diesen
    // Stellen etwas anderes oder kennt den Fall nicht.
    'rally.team.1': 'Löwen',
    'rally.team.2': 'Füchse',
    // Geplante Runde (R16).
    'rally.team.3': 'Eulen',
    'rally.team.4': 'Bären',
    'rally.team.5': 'Igel',
    'rally.team.6': 'Otter',
    'rally.team.7': 'Falken',
    'rally.team.8': 'Dachse',
    // Der Planer (P126, R14).
    'rally.plan.card.title': 'Rallye planen',
    'rally.plan.load': 'Stationen werden geladen …',
    'rally.plan.loadFailed':
        'Die Stationen sind gerade nicht zu erreichen. Deine Antworten bleiben auf diesem Handy.',
    'rally.plan.stationCount.one': 'Eine Station',
    'rally.plan.stationCount.other': '{n} Stationen',
    'rally.plan.peopleCount.one': 'Eine Person',
    'rally.plan.peopleCount.other': '{n} Leute',
    'rally.plan.teamCount.one': 'Ein Team',
    'rally.plan.teamCount.other': '{n} Teams',
    'rally.plan.occasion.title': 'Was ist der Anlass?',
    'rally.plan.occasion.birthday': 'Geburtstag',
    'rally.plan.occasion.birthdayBody':
        'Mit Fragen über das Geburtstagskind, wenn du magst',
    'rally.plan.occasion.company': 'Firma oder Verein',
    'rally.plan.occasion.companyBody': 'Das Los kann die Abteilungen mischen',
    'rally.plan.occasion.bachelorParty': 'Junggesellenabschied',
    'rally.plan.occasion.bachelorPartyBody':
        'Weniger Stationen, mehr Luft dazwischen',
    'rally.plan.occasion.kids': 'Klasse oder Kinder',
    'rally.plan.occasion.kidsBody':
        'Je Team hält eine erwachsene Person das Handy',
    'rally.plan.occasion.justSo': 'Einfach so',
    'rally.plan.occasion.justSoBody': 'Kein besonderer Anlass',
    'rally.plan.name.birthday': 'Geburtstagsrallye',
    'rally.plan.name.company': 'Teamrallye',
    'rally.plan.name.bachelorParty': 'Junggesellenrallye',
    'rally.plan.name.kids': 'Kinderrallye',
    'rally.plan.name.justSo': 'Unsere Rallye',
    'rally.plan.people.title': 'Wie viele kommen?',
    'rally.plan.people.unit': 'Leute',
    'rally.plan.people.even': '{teams} mit je {n} Leuten.',
    'rally.plan.people.uneven': '{teams} mit {n} oder {more} Leuten.',
    'rally.plan.people.alone': '{teams} mit je einer Person.',
    'rally.plan.people.roughly': 'Genau musst du es noch nicht wissen.',
    'rally.plan.people.few':
        'Für Teams braucht ihr mindestens vier Leute. Zu zweit oder zu dritt spielt ihr einfach gleich los.',
    'rally.plan.people.quick': 'Gleich losspielen',
    'rally.plan.people.most': 'Mehr als {n} Leute passen nicht in eine Rallye.',
    'rally.plan.place.title': 'Wo trefft ihr euch?',
    'rally.plan.place.elsewhereBody':
        'Adresse suchen oder auf der Karte zeigen',
    'rally.plan.place.fewTitle': 'Zu wenig los hier',
    'rally.plan.place.few.one':
        'Rund um {place} gibt es erst eine Station. Für eine Rallye brauchst du mindestens drei.',
    'rally.plan.place.few.other':
        'Rund um {place} gibt es erst {n} Stationen. Für eine Rallye brauchst du mindestens drei.',
    'rally.plan.place.few.none':
        'Rund um {place} gibt es noch keine Stationen. Such dir einen anderen Treffpunkt aus.',
    'rally.plan.place.there': 'diesen Punkt',
    'rally.plan.place.emptyTitle': 'Hier gibt es noch keine Stationen',
    'rally.plan.place.empty':
        'In {city} hat FACT noch keine Geschichten mit Fragen. Such einen Treffpunkt in einer anderen Stadt.',
    'rally.plan.place.emptyHere':
        'In dieser Gegend hat FACT noch keine Geschichten mit Fragen. Such einen Treffpunkt woanders.',
    'rally.plan.search.title': 'Wo ist der Treffpunkt?',
    'rally.plan.pin.title': 'Zeig auf den Treffpunkt',
    'rally.plan.pin.here': 'Hier treffen wir uns',
    'rally.plan.pin.good':
        'Schieb die Karte, bis die Fahne passt. Hier gibt es genug Stationen.',
    'rally.plan.pin.few':
        'Schieb die Karte weiter. Hier gibt es zu wenige Stationen für eine Rallye.',
    'rally.plan.pin.move':
        'Schieb die Karte, bis die Fahne am Treffpunkt steht.',
    'rally.plan.time.title': 'Wie lange soll es dauern?',
    'rally.plan.time.clock':
        'Ihr trefft euch um {meet}, startet gegen {start} und seid etwa um {end} zurück.',
    'rally.plan.time.open':
        'Rechnet eine Viertelstunde dazu, bis alle da sind.',
    'rally.plan.time.fewer':
        'Mehr passende Stationen gibt es hier in der Nähe nicht.',
    'rally.plan.time.none':
        'Dafür liegen hier zu wenige Stationen beieinander. Zieh den Regler oder nimm einen anderen Treffpunkt.',
    'rally.plan.time.spoken': '{minutes}, {stations}, {distance} zu Fuß',
    'rally.plan.time.onFoot': '{distance} zu Fuß',
    'rally.plan.sum': '{distance} zu Fuß, rund {n} Minuten mit den Fragen',
    'rally.plan.row.title': 'Name',
    'rally.plan.row.occasion': 'Anlass',
    'rally.plan.row.stations': 'Stationen',
    'rally.plan.row.people': 'Leute',
    'rally.plan.row.place': 'Treffpunkt',
    'rally.plan.row.when': 'Termin',
    'rally.plan.row.time': 'Dauer',
    'rally.plan.row.phones': 'Handys',
    'rally.plan.row.peopleTeams': '{n}, in {teams}',
    'rally.plan.row.unnamed': 'Auf der Karte gewählt',
    'rally.plan.row.unset': 'Noch offen',
    'rally.plan.undo': 'Rückgängig',
    'rally.plan.newWay': 'Neu suchen',
    'rally.plan.newWayTitle': 'Neuen Weg suchen?',
    'rally.plan.newWayBody':
        'Mit diesem Treffpunkt sucht FACT andere Stationen aus. Was du selbst geschrieben hast, bleibt dabei. Mit „Rückgängig“ bekommst du den alten Weg zurück.',
    'rally.plan.copy': 'Kopieren',
    'rally.plan.copyTitle': '{title} (Kopie)',
    'rally.plan.delete': 'Rallye löschen',
    'rally.plan.deleteTitle': 'Rallye löschen?',
    'rally.plan.deleteBody':
        'Sie ist dann auf all deinen Geräten weg. Was du damit schon verabredet hast, bleibt.',
    'rally.plan.discard': 'Entwurf verwerfen',
    'rally.plan.discardTitle': 'Entwurf verwerfen?',
    'rally.plan.discardBody':
        'Er liegt nur auf diesem Handy und lässt sich danach nicht zurückholen.',
    'rally.save.title': 'Diesen Weg behalten?',
    'rally.save.body':
        'Speicher ihn als eigene Rallye. Dann kannst du ihn ändern und andere damit losschicken.',
    'rally.save.guest':
        'Mit einem Konto kannst du ihn als eigene Rallye speichern und andere damit losschicken.',
    'rally.save.save': 'Weg speichern',
    'rally.save.name': 'Runde vom {date}',
    'rally.save.doneTitle': 'Gespeichert',
    'rally.save.done': 'Du findest den Weg unter „Spielen“ bei deinen Rallyes.',
    'rally.save.open': 'Ansehen',
    'rally.save.full':
        'Du hast schon {n} Rallyes gespeichert. Lösch unter „Spielen“ eine davon, dann passt dieser Weg dazu.',
    'rally.plan.save': 'Speichern',
    'rally.plan.invite': 'Gäste einladen',
    'rally.plan.later': 'Später',
    'rally.plan.signIn': 'Anmelden',
    'rally.plan.fixFirst': 'Bevor du einlädst, muss das noch passen.',
    'rally.plan.state.sending': 'Wird gespeichert …',
    'rally.plan.state.waitingTitle': 'Kein Netz',
    'rally.plan.state.waiting':
        'Deine Änderungen liegen auf diesem Handy. Sobald du wieder Netz hast, speichert FACT sie von selbst.',
    'rally.plan.state.accountTitle': 'Dafür brauchst du ein Konto',
    'rally.plan.state.account':
        'Dein Plan liegt schon auf diesem Handy. Nach dem Anmelden geht es genau hier weiter.',
    'rally.plan.state.conflictTitle': 'Woanders geändert',
    'rally.plan.state.conflict':
        'Auf einem anderen Gerät hast du diese Rallye auch geändert. Welche Fassung soll gelten?',
    'rally.plan.state.mine': 'Diese als Kopie behalten',
    'rally.plan.state.theirs': 'Die andere nehmen',
    'rally.plan.state.goneTitle': 'Woanders gelöscht',
    'rally.plan.state.gone':
        'Auf einem anderen Gerät hast du diese Rallye gelöscht. Hier ist sie noch da.',
    'rally.plan.state.goneKeep': 'Als neue Rallye speichern',
    'rally.plan.state.goneDrop': 'Auch hier löschen',
    'rally.plan.state.fullTitle': 'Kein Platz mehr',
    'rally.plan.state.full':
        'Du hast schon {n} Rallyes gespeichert. Lösch eine davon. Bis dahin liegt diese auf diesem Handy.',
    'rally.plan.state.refusedTitle': 'Das ließ sich nicht speichern',
    'rally.plan.done.title': 'Deine Rallye steht',
    'rally.plan.done.body':
        'Du findest sie unter „Spielen“ auf jedem Handy mit deinem Konto. Änderungen speichert FACT ab jetzt von selbst.',
    'rally.plan.station.title': 'Station {n}',
    'rally.plan.station.from': 'Frage von FACT',
    'rally.plan.station.secret':
        'Die Lösung steht hier nicht. Vielleicht spielst du ja selbst mit.',
    'rally.plan.station.gone':
        'Diese Geschichte gibt es nicht mehr. Nimm einen anderen Ort oder lass die Station weg.',
    'rally.plan.station.goneShort': 'Gibt es nicht mehr',
    'rally.plan.station.swap': 'Anderen Ort nehmen',
    'rally.plan.station.earlier': 'Früher dran',
    'rally.plan.station.later': 'Später dran',
    'rally.plan.station.remove': 'Station entfernen',
    'rally.plan.station.earlierOf': 'Station {n} früher',
    'rally.plan.station.laterOf': 'Station {n} später',
    'rally.plan.station.moved': 'Jetzt Station {n}',
    'rally.plan.station.add': 'Station dazunehmen',
    'rally.plan.row.allFact': '{n}, alle von FACT',
    'rally.plan.row.allOwn': '{n}, alle von dir',
    'rally.plan.row.someOwn.one': '{all}, davon eine von dir',
    'rally.plan.row.someOwn.other': '{all}, davon {n} von dir',
    'rally.plan.arranged.title': 'Schon verabredet',
    'rally.plan.arranged':
        'Eure Verabredung behält die Stationen und Fragen vom Tag der Einladung. Was du jetzt änderst, gilt erst für die nächste.',
    'rally.plan.station.yours': 'Deine Frage',
    'rally.plan.station.yourEstimate': 'Deine Schätzfrage',
    'rally.plan.station.textOnly': 'Nur ein Text',
    'rally.plan.station.nothing': 'Keine Frage',
    'rally.plan.station.empty':
        'Hier kommen die Teams nur vorbei. Schreib ihnen etwas oder stell eine Frage.',
    'rally.plan.station.unsolved': 'Die richtige Antwort fehlt noch.',
    'rally.plan.station.own': 'Eigene Frage stellen',
    'rally.plan.station.ownChange': 'Frage ändern',
    'rally.plan.station.tip': 'Hinweis und Auflösung',
    'rally.plan.station.explanation': 'Auflösung dazu',
    'rally.plan.station.wordsOnly': 'Keine Frage, nur ein Text',
    'rally.plan.station.words': 'Text für diese Station',
    'rally.plan.station.fact': 'Wieder die Frage von FACT',
    'rally.plan.station.note': 'Nachricht für danach',
    'rally.plan.station.noteBody': 'Kommt, sobald ein Team hier fertig ist',
    'rally.plan.station.preview': 'So sehen es die Teams',
    'rally.plan.station.placeTitle': 'Ort und Reihenfolge',
    'rally.plan.station.rename': 'Ort umbenennen',
    'rally.plan.spot.unnamed': 'Dein Ort',
    'rally.plan.spot.choose': 'Eigener Ort',
    'rally.plan.spot.chooseBody': 'Du zeigst auf der Karte, wo',
    'rally.plan.spot.title': 'Wo ist die Station?',
    'rally.plan.spot.body':
        'Schieb die Karte, bis die Fahne an der richtigen Stelle steht.',
    'rally.plan.spot.here': 'Hier ist die Station',
    'rally.plan.issue.write': 'Schreiben',
    'rally.plan.issue.noEstimate':
        'Noch keine Schätzfrage. Ohne sie steht oft schon vor dem Finale fest, wer gewinnt.',
    'rally.plan.issue.noQuestion': 'An Station {n} steht noch keine Frage.',
    'rally.plan.issue.noAnswer':
        'An Station {n} fehlt noch die richtige Antwort.',
    'rally.plan.issue.noWrong':
        'An Station {n} fehlt noch eine falsche Antwort zur Auswahl.',
    'rally.plan.issue.sameAnswers':
        'An Station {n} steht dieselbe Antwort zweimal.',
    'rally.plan.issue.number':
        'Die Zahl an Station {n} ist zu groß, oder der Spielraum ist kleiner als null.',
    'rally.plan.issue.tolerance':
        'Die Zahl an Station {n} muss genau stimmen. Erlaub lieber ein bisschen Spielraum.',
    'rally.plan.issue.nothing':
        'An Station {n} gibt es noch nichts zu lesen und nichts zu lösen.',
    'rally.plan.issue.noName': 'Station {n} hat noch keinen Namen.',
    'rally.own.left.one': 'Noch ein Zeichen',
    'rally.own.left.other': 'Noch {n} Zeichen',
    'rally.own.take': 'Übernehmen',
    'rally.own.care':
        'Alle Teams lesen mit. Lass weg, was jemandem peinlich wäre.',
    'rally.own.coins': 'Eigene Fragen bringen Punkte, aber keine Coins.',
    'rally.own.question.title': 'Was willst du wissen?',
    'rally.own.question.field': 'Deine Frage',
    'rally.own.idea.title': 'Oder nimm einen Anfang:',
    'rally.own.idea.birthday.bike':
        'Wie viele Kilometer ist das Geburtstagskind letztes Jahr geradelt?',
    'rally.own.idea.birthday.year':
        'In welchem Jahr kam das Geburtstagskind in diese Stadt?',
    'rally.own.idea.birthday.lost':
        'Was hat das Geburtstagskind genau hier verloren?',
    'rally.own.idea.birthday.pet':
        'Wie hieß das erste Haustier des Geburtstagskinds?',
    'rally.own.idea.company.coffee':
        'Wie viele Tassen Kaffee trinken wir in einem Monat?',
    'rally.own.idea.company.sign': 'Was stand auf unserem ersten Firmenschild?',
    'rally.own.idea.company.longest': 'Wer ist schon am längsten bei uns?',
    'rally.own.idea.bachelorParty.messages':
        'Wie viele Nachrichten gingen in der ersten Woche hin und her?',
    'rally.own.idea.bachelorParty.met':
        'Wo haben sich die beiden kennengelernt?',
    'rally.own.idea.bachelorParty.first':
        'Wer hat zuerst „Ich liebe dich“ gesagt?',
    'rally.own.idea.kids.steps':
        'Wie viele Schritte sind es einmal um den Platz?',
    'rally.own.idea.kids.windows': 'Wie viele Fenster hat das Haus vor euch?',
    'rally.own.idea.kids.animal': 'Welches Tier versteckt sich hier?',
    'rally.own.idea.justSo.stairs':
        'Wie viele Stufen führen bis ganz nach oben?',
    'rally.own.idea.justSo.before': 'Was war früher in diesem Haus?',
    'rally.own.idea.justSo.door': 'Welche Farbe hat die Tür?',
    'rally.own.kind.title': 'Wie antworten die Teams?',
    'rally.own.kind.choice': 'Zum Auswählen',
    'rally.own.kind.choiceBody': 'Mehrere Antworten, eine stimmt',
    'rally.own.kind.text': 'Mit einem Wort',
    'rally.own.kind.textBody': 'Kleine Tippfehler zählen nicht',
    'rally.own.kind.number': 'Mit einer Zahl',
    'rally.own.kind.numberBody': 'Sie muss genau stimmen',
    'rally.own.kind.estimate': 'Schätzen',
    'rally.own.kind.estimateBody':
        'Wer am nächsten dran ist, gewinnt. Aufgelöst wird im Finale',
    'rally.own.answer.title': 'Was ist richtig?',
    'rally.own.answer.right': 'Richtige Antwort',
    'rally.own.answer.wrong': 'Falsche Antwort',
    'rally.own.answer.wrongToo': 'Noch eine falsche',
    'rally.own.answer.spelling': 'Das zählt auch',
    'rally.own.answer.number': 'Richtige Zahl',
    'rally.own.answer.range': 'So weit daneben zählt auch',
    'rally.own.answer.value': 'Echter Wert',
    'rally.own.answer.more': 'Noch eine Antwort',
    'rally.own.answer.moreSpelling': 'Noch etwas gelten lassen',
    'rally.own.answer.choiceBody':
        'Beim Spielen stehen die Antworten gemischt.',
    'rally.own.answer.textBody':
        'Groß oder klein, mit oder ohne Akzent: Das ist egal.',
    'rally.own.answer.numberBody':
        'Die Teams dürfen auch „1,5“ oder „1.5“ schreiben.',
    'rally.own.answer.estimateBody': 'Alle sehen den Wert erst im Finale.',
    'rally.own.tip.title': 'Hilfst du ein bisschen?',
    'rally.own.tip.hint': 'Hinweis',
    'rally.own.tip.hintBody': 'Wer ihn aufdeckt, bekommt weniger Punkte.',
    'rally.own.tip.explanation': 'Auflösung',
    'rally.own.tip.explanationBody':
        'Die Geschichte dahinter. Wer richtig liegt, liest sie sofort, alle anderen nach der Rallye.',
    'rally.own.words.title': 'Was sollen die Teams hier lesen?',
    'rally.own.words.field': 'Dein Text',
    'rally.own.words.body':
        'Er steht da, sobald ein Team ankommt. Zu lösen gibt es nichts, also auch keine Punkte.',
    'rally.own.words.bodyToo':
        'Er steht über der Frage, sobald ein Team ankommt.',
    'rally.own.message.title': 'Was kommt danach?',
    'rally.own.message.field': 'Deine Nachricht',
    'rally.own.message.body':
        'Ein Team liest sie erst, wenn es hier fertig ist, auch nach einer falschen Antwort.',
    'rally.own.spot.title': 'Wie heißt der Ort?',
    'rally.own.spot.field': 'Name des Orts',
    'rally.own.spot.body':
        'Die Teams sehen ihn auf dem Weg. Schreib ihn so, dass sie die Stelle finden.',
    'rally.preview.title': 'So sehen es die Teams',
    'rally.preview.body': 'Zum Ansehen, nicht zum Antippen.',
    'rally.preview.after': 'Und danach:',
    'rally.preview.fact':
        'Hier antworten die Teams, zum Tippen oder zum Auswählen.',
    'rally.plan.swap.title': 'Welcher Ort stattdessen?',
    'rally.plan.add.title': 'Welche Station kommt dazu?',
    'rally.plan.add.none': 'In der Nähe gibt es keine weiteren Stationen.',
    'rally.plan.add.full': 'Mehr als {n} Stationen gehen nicht.',
    'rally.plan.add.away': '{category}, {distance} von eurem Weg',
    'rally.plan.swap.away': '{category}, {distance} von der alten Stelle',
    'rally.plan.issue.title': 'Gib deiner Rallye noch einen Namen.',
    'rally.plan.issue.fix': 'Ändern',
    'rally.plan.issue.none': 'Deine Rallye hat noch keine Stationen.',
    'rally.plan.issue.few.one':
        'Mit nur einer Station ist es schnell vorbei. Drei oder mehr machen mehr Spaß.',
    'rally.plan.issue.few.other':
        'Mit nur {n} Stationen ist es schnell vorbei. Drei oder mehr machen mehr Spaß.',
    'rally.plan.issue.many':
        'Mehr als {n} Stationen gehen nicht. Nimm ein paar heraus.',
    'rally.plan.issue.gone':
        'Die Geschichte an Station {n} gibt es nicht mehr.',
    'rally.plan.issue.puzzle': 'Die Frage an Station {n} gibt es nicht mehr.',
    'rally.plan.issue.repeated':
        'Station {n} stellt dieselbe Frage wie Station {other}.',
    'rally.plan.issue.close':
        'Station {n} liegt fast an derselben Stelle wie Station {other}.',
    'rally.plan.issue.entry':
        'An Station {n} musst du vielleicht hinein. Schau vorher, wann dort offen ist.',
    'rally.plan.issue.open': 'An Station {n} fehlt noch etwas.',
    'rally.plan.issue.crowded':
        'Ihr seid mehr Teams als Stationen. Manche laufen dann hintereinander her.',
    'rally.plan.issue.unfair':
        'Bei {teams} Teams laufen manche deutlich weiter als andere. Eine andere Zahl von Teams hilft.',
    'rally.plan.issue.limit':
        'Das langsamste Team braucht etwa {minutes} Minuten, länger als euer Zeitlimit.',
    'rally.plan.issue.long':
        'Das langsamste Team ist etwa {minutes} Minuten unterwegs. Plant eine Pause ein.',
    'rally.plan.list.title': 'Deine Rallyes',
    'rally.plan.list.new': 'Neue Rallye planen',
    'rally.plan.list.newBody': 'Fünf kurze Fragen, dann steht ein Vorschlag.',
    'rally.plan.list.drafts': 'Noch nicht gespeichert',
    'rally.plan.list.saved': 'Gespeichert',
    'rally.plan.list.offline':
        'Du bist offline. Hier steht, was auf diesem Handy liegt.',
    'rally.plan.list.full':
        'Du hast {n} Rallyes gespeichert, mehr passen nicht. Lösch eine, dann kannst du eine neue planen.',
    'rally.plan.list.changed': 'Änderungen noch nicht gespeichert',
    'rally.plan.list.unfinished': 'Da fehlen noch Antworten',
    'rally.plan.goneTitle': 'Diese Rallye gibt es nicht mehr',
    'rally.plan.gone':
        'Vielleicht hast du sie auf einem anderen Gerät gelöscht.',
    'rally.plan.mapPlace': 'Karte rund um euren Treffpunkt',
    'rally.plan.mapSpot': 'Karte rund um die Station',
    'rally.plan.mapRoute': 'Karte mit euren Stationen',
    // Ende Planer.
    'rally.meet.card.title': 'Rallye verabreden',
    'rally.meet.card.body':
        'Mit Termin, Gästeliste und Teams. Zum Beispiel für einen Geburtstag.',
    'rally.meet.next': 'Weiter',
    'rally.meet.done': 'Fertig',
    'rally.meet.failed': 'Das hat nicht geklappt.',
    'rally.meet.plan.title': 'Welche Rallye soll es sein?',
    'rally.meet.plan.place': '{stations}, Treffpunkt {place}',
    'rally.meet.plan.none': 'Dafür brauchst du zuerst eine fertige Rallye.',
    'rally.meet.phones.title': 'Wer braucht ein Handy?',
    'rally.meet.phones.team': 'Ein Handy je Team',
    'rally.meet.phones.teamBody':
        'Nur ein Handy je Team braucht FACT. Alle anderen spielen einfach mit, auch Kinder.',
    'rally.meet.phones.own': 'Alle mit eigenem Handy',
    'rally.meet.phones.ownBody': 'Jede Person lädt FACT und gibt den Code ein.',
    'rally.meet.phones.coins':
        'Coins bekommt, wer mit seinem Konto spielt. Bei einem Handy je Team ist das nur das Konto auf diesem Handy.',
    'rally.meet.phones.fixed':
        'Umstellen geht nicht mehr, es ist schon jemand beigetreten.',
    'rally.meet.when.title': 'Wann trefft ihr euch?',
    'rally.meet.when.today': 'Heute',
    'rally.meet.when.tomorrow': 'Morgen',
    'rally.meet.when.otherDay': 'Anderer Tag',
    'rally.meet.when.open': 'Steht noch nicht fest',
    'rally.meet.when.clock': 'Um wie viel Uhr?',
    'rally.meet.when.otherTime': 'Andere Uhrzeit',
    'rally.meet.when.noTime': 'Uhrzeit ist noch offen',
    'rally.meet.when.late':
        'Unsere Vorschläge sind für heute schon vorbei. Nimm eine andere Uhrzeit oder einen anderen Tag.',
    'rally.meet.guests.title': 'Wer kommt?',
    'rally.meet.guests.bodyTeams':
        'Vornamen reichen. Damit lost FACT die Teams aus. Jedes Teamhandy sieht nur die Namen seines Teams, und nach der Rallye ist die Liste weg.',
    'rally.meet.guests.bodyLead':
        'Vornamen reichen. Damit lost FACT die Teams aus. Die Liste siehst nur du, und nach der Rallye ist sie weg.',
    'rally.meet.guests.bodyOwn':
        'Vornamen reichen. So siehst du, wer schon beigetreten ist. Die Liste siehst nur du, und nach der Rallye ist sie weg.',
    'rally.meet.guests.placeholder': 'Mia',
    'rally.meet.guests.field': 'Namen, mit Komma getrennt',
    'rally.meet.guests.add': 'Hinzufügen',
    'rally.meet.guests.count.one': 'Ein Name auf der Liste',
    'rally.meet.guests.count.other': '{n} Namen auf der Liste',
    'rally.meet.guests.skip': 'Weiter ohne Liste',
    'rally.meet.guests.twice':
        '{name} steht schon da. Bei zwei gleichen Namen hilft der Anfang vom Nachnamen.',
    'rally.meet.guests.full': 'Mehr als {n} Namen passen nicht auf die Liste.',
    'rally.meet.guests.remove': '{name} von der Liste nehmen',
    'rally.meet.guests.none': 'Noch keine Namen',
    'rally.meet.teams.title': 'Wie viele Teams?',
    'rally.meet.teams.body':
        'Etwa vier Leute je Team passen gut. Ändern geht bis zum Start.',
    'rally.meet.teams.count.one': 'Ein Team',
    'rally.meet.teams.count.other': '{n} Teams',
    'rally.meet.name.title': 'Wie heißt eure Rallye?',
    'rally.meet.name.field': 'Name der Rallye',
    'rally.meet.name.mine': 'Dein Vorname',
    'rally.meet.name.mineHint': 'Den sehen alle, die mitspielen.',
    'rally.meet.name.bad': 'So kann die Rallye nicht heißen.',
    'rally.meet.create': 'Rallye anlegen',
    'rally.meet.fail.plan':
        'Diese Rallye wurde gerade geändert. Wähl sie noch einmal aus.',
    'rally.meet.fail.errors':
        'An dieser Rallye fehlt noch etwas, so lässt sie sich nicht spielen.',
    'rally.meet.fail.limit':
        'Du hast schon {n} offene Verabredungen. Sag erst eine davon ab.',
    'rally.meet.fail.past':
        'Dieser Termin ist am Treffpunkt schon vorbei. Wähl einen späteren.',
    'rally.meet.fail.notListed':
        'Dieser Name steht nicht auf der Liste oder ist schon vergeben. Frag die Spielleitung.',
    'rally.meet.fail.taken': 'Dieses Team hat schon ein Handy.',
    'rally.meet.fail.elsewhere':
        'Du spielst gerade in einer anderen Runde. Geh dort zuerst raus.',
    'rally.meet.home.title': 'Deine Rallye',
    'rally.meet.home.guestTitle': 'Eure Rallye',
    'rally.meet.home.inDays.one': 'In einem Tag',
    'rally.meet.home.inDays.other': 'In {n} Tagen',
    'rally.meet.home.past': 'Der Termin ist vorbei',
    'rally.meet.home.pastBody':
        'Wähl einen neuen Tag, oder startet einfach jetzt.',
    'rally.meet.home.noDate': 'Termin steht noch nicht fest',
    'rally.meet.home.at': '{day}, {time} Uhr',
    'rally.meet.home.localTime': 'Uhrzeit am Treffpunkt',
    'rally.meet.home.place': 'Treffpunkt: {place}',
    'rally.meet.home.open': 'Ansehen',
    'rally.meet.home.running': 'Läuft gerade',
    'rally.meet.home.leading': 'Du leitest',
    'rally.meet.invite.title': 'Lad die anderen ein',
    'rally.meet.invite.teams':
        'Den Code braucht nur, wer das Handy für ein Team mitbringt.',
    'rally.meet.invite.own': 'Alle, die mitspielen, brauchen diesen Code.',
    'rally.meet.invite.send': 'Einladung verschicken',
    'rally.meet.invite.again':
        'FACT erinnert niemanden von selbst. Änderst du den Termin, schick die Einladung noch einmal.',
    'rally.meet.share.intro': 'Du bist eingeladen: {title}',
    'rally.meet.share.when': 'Wann: {when}',
    'rally.meet.share.where': 'Treffpunkt: {place}',
    'rally.meet.share.teams':
        'Ein Handy je Team reicht. Bringst du es mit? Dann hol dir FACT, tippe auf „Spielen“ und dann auf „Mit Code beitreten“. Der Code ist {code}.',
    'rally.meet.share.own':
        'Hol dir FACT, tippe auf „Spielen“ und dann auf „Mit Code beitreten“. Der Code ist {code}.',
    'rally.meet.row.when': 'Termin',
    'rally.meet.row.guests': 'Gästeliste',
    'rally.meet.row.phones': 'Handys',
    'rally.meet.row.teams': 'Eure Teams',
    'rally.meet.row.split': 'Einteilung',
    'rally.meet.row.change': '{label}: {value}. Ändern',
    'rally.meet.split.title': 'Wer kommt in welches Team?',
    'rally.meet.split.draw': 'Das Los entscheidet',
    'rally.meet.split.drawBody': 'FACT mischt alle, die am Treffpunkt sind.',
    'rally.meet.split.choose': 'Alle suchen es sich aus',
    'rally.meet.split.chooseBody': 'Wer keins wählt, kommt ins kleinste Team.',
    'rally.meet.split.fixed': 'Du teilst ein',
    'rally.meet.split.fixedBody':
        'Verteil die Leute vorher oder am Treffpunkt.',
    'rally.meet.split.leadPlays': 'Ich spiele selbst mit',
    'rally.meet.split.leadPlaysBody':
        'Dann bekommst du beim Start auch ein Team.',
    'rally.meet.joined.none': 'Noch niemand beigetreten',
    'rally.meet.joined.one': 'Ein Handy beigetreten',
    'rally.meet.joined.other': '{n} Handys beigetreten',
    'rally.meet.go': 'Wir sind am Treffpunkt',
    'rally.meet.cancel': 'Rallye absagen',
    'rally.meet.cancelTitle': 'Rallye absagen?',
    'rally.meet.cancelBody':
        'Wer beigetreten ist, sieht die Absage beim nächsten Öffnen. Die Gästeliste ist dann gelöscht.',
    'rally.meet.missing.title': 'Wer fehlt?',
    'rally.meet.missing.body':
        'Tipp an, wer nicht da ist. Alle anderen bekommen ein Team.',
    'rally.meet.missing.bodyOwn':
        'Wer FACT heute geöffnet hat, gilt als da. Tipp an, wenn das nicht stimmt.',
    'rally.meet.missing.all': 'Alle {n} sind da',
    'rally.meet.missing.one': 'Eine Person ist da',
    'rally.meet.missing.some': '{n} von {total} sind da',
    'rally.meet.missing.notJoined': 'Noch nicht beigetreten: {names}',
    'rally.meet.missing.few':
        'Für zwei Teams braucht ihr mindestens zwei Leute.',
    'rally.meet.missing.fewTeams':
        'Für {n} Teams sind zu wenige da. Nimm weniger Teams.',
    'rally.meet.missing.here': '{name}, ist da',
    'rally.meet.missing.away': '{name}, fehlt',
    'rally.meet.missing.draw': 'Teams auslosen',
    'rally.meet.split.show': 'Zu den Teams',
    'rally.meet.split.fit':
        'Passt etwas nicht? Tipp eine Person an und setz sie in ein anderes Team.',
    'rally.meet.split.without': 'Noch ohne Team',
    'rally.meet.split.nobody': 'Noch niemand',
    'rally.meet.split.again': 'Neu auslosen',
    'rally.meet.split.againBody':
        'Alle Teams werden neu gemischt, auch was du selbst verschoben hast.',
    'rally.meet.split.move': 'Wohin mit {name}?',
    'rally.meet.split.toPhones': 'Weiter zu den Handys',
    'rally.meet.connect.title': 'Ein Handy für jedes Team',
    'rally.meet.connect.body':
        'In FACT auf „Spielen“ tippen, dann auf „Mit Code beitreten“. Danach wählt jedes Handy sein Team.',
    'rally.meet.connect.waiting': 'Wartet auf ein Handy',
    'rally.meet.connect.ready': 'Handy ist dabei',
    'rally.meet.connect.all': 'Alle Teams sind bereit',
    'rally.meet.connect.some.one': '{n} von {total} Teams hat ein Handy',
    'rally.meet.connect.some.other': '{n} von {total} Teams haben ein Handy',
    'rally.meet.connect.mine': 'Mein Handy spielt für ein Team',
    'rally.meet.connect.mineNone': 'Doch keins, ich leite nur',
    'rally.meet.connect.free': 'Handy von Team {team} trennen?',
    'rally.meet.connect.freeBody':
        'Danach kann ein anderes Handy für dieses Team weiterspielen. Stationen und Punkte bleiben.',
    'rally.meet.connect.freeYes': 'Trennen',
    'rally.meet.start': 'Rallye starten',
    'rally.meet.start.needNet': 'Zum Starten brauchst du Netz.',
    'rally.meet.start.withoutTitle': 'Ohne {teams} starten?',
    'rally.meet.start.withoutPhones':
        'Dort fehlt noch ein Handy. Wer in diesen Teams ist, kommt in die anderen.',
    'rally.meet.start.withoutPeople': 'Dort ist noch niemand.',
    'rally.meet.start.withoutYes': 'Ohne sie starten',
    'rally.meet.start.wait': 'Noch warten',
    'rally.meet.start.twoPhones':
        'Zum Start brauchen mindestens zwei Teams ein Handy.',
    'rally.meet.start.twoPeople':
        'Zum Start müssen in mindestens zwei Teams Leute sein.',
    'rally.meet.and': '{a} und {b}',
    'rally.meet.run.title': 'Die Rallye läuft',
    'rally.meet.run.progress': '{done} von {total} Stationen',
    'rally.meet.run.finished': 'Im Ziel',
    'rally.meet.run.noPhone': 'Kein Handy verbunden',
    'rally.meet.run.spare':
        'Handy leer? Ein anderes tritt mit diesem Code bei und wählt das Team.',
    'rally.meet.guest.hello': 'Du bist dabei, {name}',
    'rally.meet.guest.helloPhone': 'Dieses Handy ist dabei',
    'rally.meet.guest.bring':
        'Öffne FACT am Treffpunkt noch einmal. Dann wählst du hier euer Team. Ein voller Akku hilft.',
    'rally.meet.guest.bringOwn':
        'Öffne FACT am Treffpunkt noch einmal. Dann weiß {lead}, dass du da bist.',
    'rally.meet.guest.meanwhile':
        'Bis dahin kannst du FACT ganz normal benutzen.',
    'rally.meet.guest.draw': 'Gleich wird gelost',
    'rally.meet.guest.drawBody':
        'Sobald {lead} die Teams verteilt hat, wählst du hier eures.',
    'rally.meet.guest.choose': 'Für welches Team spielt dieses Handy?',
    'rally.meet.guest.chooseOwn': 'In welches Team willst du?',
    'rally.meet.guest.takenRow': 'Hat schon ein Handy',
    'rally.meet.guest.playsFor': 'Dieses Handy spielt für',
    'rally.meet.guest.youPlayFor': 'Du spielst bei',
    'rally.meet.guest.soon': 'Es geht los, sobald {lead} startet.',
    'rally.meet.guest.share': 'Gebt das Handy unterwegs ruhig herum.',
    'rally.meet.guest.other': 'Anderes Team wählen',
    'rally.meet.guest.coins':
        'Fakten und Coins landen auf dem Konto, das auf diesem Handy angemeldet ist.',
    'rally.meet.guest.noCoins':
        'Auf diesem Handy ist kein Konto angemeldet. Mitspielen geht trotzdem, nur Coins gibt es keine.',
    'rally.meet.guest.leave': 'Doch nicht dabei',
    'rally.meet.guest.leaveTitle': 'Doch nicht mitspielen?',
    'rally.meet.guest.leaveBody':
        'Dein Platz wird frei. Mit dem Code kannst du wieder beitreten.',
    'rally.meet.guest.leaveYes': 'Ja, absagen',
    'rally.meet.guest.host': 'die Spielleitung',
    'rally.meet.late.title': 'Die Rallye läuft schon',
    'rally.meet.late.body':
        'Springt dieses Handy für ein anderes ein? Dann wähl das Team.',
    'rally.meet.late.take': '{team} übernehmen?',
    'rally.meet.late.takeBody':
        'Das andere Handy meldet sich nicht mehr. Dieses hier spielt dann mit allen Punkten weiter.',
    'rally.meet.late.takeYes': 'Übernehmen',
    'rally.meet.late.active':
        'Für dieses Team spielt gerade noch ein anderes Handy. Ist es ausgefallen, versuch es in drei Minuten wieder oder frag {lead}.',
    'rally.meet.late.elsewhere': 'Zur anderen Runde',
    'rally.meet.late.replaced': 'Ein anderes Handy spielt jetzt für euer Team',
    'rally.meet.late.replacedBody':
        'Soll dieses wieder übernehmen? Dann wähl euer Team noch einmal.',
    'rally.meet.late.pick': 'Team wählen',
    'rally.meet.over.gone': 'Diese Rallye gibt es nicht mehr.',
    'rally.meet.trial.plan': 'Lauras Geburtstag',
    'rally.meet.trial.invite': 'Zu einer Verabredung einladen lassen',
    'rally.meet.join.phone':
        'Dieses Handy spielt für ein ganzes Team. Einen Namen brauchst du nicht, das Team wählst du gleich.',
    'rally.meet.join.people':
        'Du kannst schon jetzt beitreten und bis dahin alles andere spielen.',
    // Unterwegs leiten (R17).
    'rally.lead.minutes': '{n} Min.',
    'rally.lead.minutesLeft.one': 'Noch eine Minute',
    'rally.lead.minutesLeft.other': 'Noch {n} Minuten',
    'rally.lead.endsAt': 'Schluss um {time}',
    'rally.lead.timeUp': 'Die Zeit ist um',
    'rally.lead.noLimit': 'Ohne Zeitlimit',
    'rally.lead.noLimitBody':
        'Schluss ist, wenn alle fertig sind oder du die Rallye beendest.',
    'rally.lead.message': 'Nachricht',
    'rally.lead.close': 'Station schließen',
    'rally.lead.time': 'Zeit',
    'rally.lead.more': 'Mehr',
    'rally.lead.short': 'Das wird knapp',
    'rally.lead.shortBody': 'Nach Plan reicht die Zeit nicht für {teams}.',
    'rally.lead.shortHelp': 'Was kann ich tun?',
    'rally.lead.read.none':
        'Noch hat es kein Team gelesen. Es erscheint, sobald sie FACT öffnen.',
    'rally.lead.read.some':
        'Gelesen: {n} von {total} Teams. Bei den anderen erscheint es, sobald sie FACT öffnen.',
    'rally.lead.read.all': 'Alle Teams haben es gelesen.',
    'rally.lead.teams': 'Wo die Teams sind',
    'rally.lead.next': '{progress}, als Nächstes {place}',
    'rally.lead.sign.now': 'Letztes Zeichen gerade eben',
    'rally.lead.sign.one': 'Letztes Zeichen vor einer Minute',
    'rally.lead.sign.other': 'Letztes Zeichen vor {n} Minuten',
    'rally.lead.silent': 'Seit {n} Minuten nichts gehört',
    'rally.lead.silentBody':
        'Das Team kann ohne Netz weiterspielen, seine Antworten kommen später an. Bist du unsicher, ruf kurz an.',
    'rally.lead.excluded': 'Außer Wertung',
    'rally.lead.noMap':
        'FACT zeigt dir nie, wo jemand gerade ist. Die Punkte seht ihr alle zusammen im Finale.',
    'rally.lead.message.title': 'Nachricht an alle Teams',
    'rally.lead.message.body':
        'Sie erscheint, sobald ein Team FACT offen hat. Antworten kann man nicht.',
    'rally.lead.message.own': 'Oder in deinen Worten',
    'rally.lead.message.send': 'Abschicken',
    'rally.lead.message.quote': '„{text}“',
    'rally.lead.message.sent': 'Deine Nachricht ist abgeschickt',
    'rally.lead.phrase.toFinish': 'Kommt jetzt bitte zum Ziel',
    'rally.lead.phrase.meetingPointMoved':
        'Der Treffpunkt hat sich geändert, ruft mich an',
    'rally.lead.phrase.takeBreak': 'Macht ruhig Pause, die Zeit reicht',
    'rally.lead.phrase.hurryUp': 'Bitte beeilt euch ein bisschen',
    'rally.lead.phrase.unknown':
        'Diese Nachricht kann deine App noch nicht zeigen. Aktualisiere FACT, dann geht es.',
    'rally.lead.close.title': 'Welche Station?',
    'rally.lead.close.body':
        'Sie zählt dann für kein Team mehr, auch nicht für die, die schon dort waren. Alle erfahren es.',
    'rally.lead.close.none': 'Noch niemand war da',
    'rally.lead.close.one': 'Ein Team war schon da',
    'rally.lead.close.other': '{n} Teams waren schon da',
    'rally.lead.close.all': 'Alle waren schon da',
    'rally.lead.close.closed': 'Schon geschlossen',
    'rally.lead.close.ask': '{place} schließen?',
    'rally.lead.close.askPoints':
        'Punkte von dort fallen weg, auch für {teams}.',
    'rally.lead.close.askEnd':
        'Danach hat kein Team mehr etwas vor sich, und das Finale beginnt.',
    'rally.lead.close.askFinal': 'Zurück geht es nicht.',
    'rally.lead.close.yes': 'Schließen',
    'rally.lead.close.done': '{place} ist geschlossen',
    'rally.lead.time.fine': 'Nach Plan reicht die Zeit für alle.',
    'rally.lead.time.auto': 'Ist sie um, beginnt das Finale von selbst.',
    'rally.lead.time.add': '{n} Minuten dazu',
    'rally.lead.time.addBody':
        'Schluss ist dann um {time}. Alle Teams erfahren es.',
    'rally.lead.time.max': 'Zweimal verlängert, mehr geht nicht.',
    'rally.lead.time.added': 'Schluss ist jetzt um {time}',
    'rally.lead.time.closeBody': 'Spart allen, die noch hinmüssen, einen Weg',
    'rally.lead.time.call': 'Alle zum Ziel rufen',
    'rally.lead.time.callBody': 'Schickt allen „Kommt jetzt bitte zum Ziel“',
    'rally.lead.end': 'Zum Finale',
    'rally.lead.endTitle': 'Jetzt ins Finale?',
    'rally.lead.endBody': 'Dann ist für alle Schluss, und du löst auf',
    'rally.lead.points': 'Punkte ändern',
    'rally.lead.pointsBody':
        'Das Team erfährt es gleich, die anderen im Finale.',
    'rally.lead.exclude': 'Aus der Wertung nehmen',
    'rally.lead.excludeBody':
        'Es spielt weiter, bekommt aber keinen Platz. Das erfährt es gleich.',
    'rally.lead.readmit': 'Wieder in die Wertung nehmen',
    'rally.lead.readmitBody': 'Alles zählt dann wie vorher.',
    'rally.lead.freeBody': 'Wenn ein anderes für dieses Team einspringen soll',
    'rally.lead.free': 'Handy trennen',
    'rally.lead.entries': 'Das hast du geändert',
    'rally.lead.undo': 'Zurücknehmen',
    'rally.lead.undoOf': '{entry} zurücknehmen',
    'rally.lead.points.title': 'Punkte für {team}',
    'rally.lead.points.less': '{n} weniger',
    'rally.lead.points.more': '{n} mehr',
    'rally.lead.points.plus.one': '{n} Punkt dazu',
    'rally.lead.points.plus.other': '{n} Punkte dazu',
    'rally.lead.points.minus.one': '{n} Punkt weg',
    'rally.lead.points.minus.other': '{n} Punkte weg',
    'rally.lead.points.why': 'Warum? Das lesen alle im Finale.',
    'rally.lead.points.own': 'Oder ein anderer Grund',
    'rally.lead.points.save': 'Eintragen',
    'rally.lead.points.saved': 'Eingetragen',
    'rally.lead.reason.closed': 'Station war gesperrt',
    'rally.lead.reason.taxi': 'Mit dem Taxi gefahren',
    'rally.lead.reason.costume': 'Beste Verkleidung',
    'rally.lead.reason.question': 'Frage war falsch',
    'rally.lead.reason.undo': 'Zurückgenommen',
    'rally.lead.spare': 'Ersatzhandy verbinden',
    'rally.lead.spareBody': 'Wenn bei einem Team der Akku leer ist',
    'rally.lead.join': 'Noch jemanden dazuholen',
    'rally.lead.joinBody': 'Mit dem Code kann man noch einsteigen',
    'rally.lead.leads': 'Wer leitet mit?',
    'rally.lead.leads.row': 'Spielleitung',
    'rally.lead.leads.onlyMe': 'Nur du',
    'rally.lead.leads.body':
        'Zu dritt geht. Wer mitleitet, darf alles, was du darfst, und sieht auch die Gästeliste.',
    'rally.lead.leads.host': 'Hat die Rallye angelegt',
    'rally.lead.leads.leads': 'Leitet mit',
    'rally.lead.leads.nobody':
        'Noch ist niemand anderes da. Wer mitleiten soll, tritt zuerst mit dem Code bei.',
    'rally.lead.leads.phone': 'Handy von Team {team}',
    'rally.lead.leads.loose': 'Handy ohne Team',
    'rally.lead.leads.ask': 'Soll {name} mitleiten?',
    'rally.lead.leads.askPhone': 'Mit diesem Handy mitleiten?',
    'rally.lead.leads.askBody':
        'Auch Punkte ändern und die Rallye beenden geht dann von dort. Auf dem Handy muss ein FACT-Konto angemeldet sein.',
    'rally.lead.leads.yes': 'Ja, mitleiten',
    'rally.lead.leads.stop': 'Nicht mehr mitleiten?',
    'rally.lead.leads.stopBody': 'Mitspielen geht weiter wie bisher.',
    'rally.lead.leads.stopYes': 'Nicht mehr leiten',
    'rally.lead.open': 'Rallye leiten',
    'rally.lead.back': 'Zum Spiel',
    'rally.lead.fail.account':
        'Auf diesem Handy ist kein Konto angemeldet. Zum Leiten braucht es eins.',
    'rally.lead.fail.leads': 'Mehr als drei können nicht leiten.',
    'rally.lead.fail.entries': 'Mehr davon geht in dieser Rallye nicht.',
    'rally.lead.fail.text':
        'Dieser Text geht so nicht. Vielleicht steht ein Wort darin, das FACT nicht erlaubt.',
    'rally.lead.fail.final': 'Die Rallye ist zu Ende, das Ergebnis steht fest.',
    'rally.lead.fail.notLead': 'Du leitest diese Rallye nicht mehr.',
    'rally.lead.erase': 'Rallye löschen',
    'rally.lead.erase.title': 'Für alle löschen?',
    'rally.lead.erase.body':
        'Das Ergebnis und die Gästeliste verschwinden auf allen Handys. Die Coins bleiben. Tust du nichts, löscht FACT alles nach 30 Tagen.',
    'rally.lead.erase.yes': 'Für alle löschen',
    'rally.news.message': 'Nachricht von {name}',
    'rally.news.messageLead': 'Nachricht von der Spielleitung',
    'rally.news.time': 'Ihr habt mehr Zeit',
    'rally.news.closed': 'Station geschlossen',
    'rally.news.closedBody': '{place} ist geschlossen und zählt für niemanden.',
    'rally.news.excluded': 'Ihr spielt außer Wertung',
    'rally.news.excludedBody':
        'Spielt ruhig weiter. Einen Platz gibt es für euch nicht, an euren Coins ändert sich nichts.',
    'rally.news.readmitted': 'Ihr seid wieder in der Wertung',
    'rally.news.readmittedBody': 'Alles zählt wie vorher.',
    'rally.news.back': 'Wieder in der Wertung',
    'rally.news.read': 'Gelesen',
    'rally.news.arrived': 'Neues von der Spielleitung',
    'rally.notice.closed':
        '{place} ist geschlossen. Eure Antwort zählt dort nicht mehr.',
    'rally.score.closed': 'Geschlossen',
    'rally.score.others': 'Die Punkte der anderen seht ihr im Finale.',
    'rally.lead.trial.later': '20 Minuten vorspulen',
    'rally.lead.trial.quiet': 'Ein Team hat kein Netz mehr',
    'rally.lead.trial.loud': 'Das Team hat wieder Netz',
    // Das Finale (R18).
    'rally.reveal.title': 'Finale',
    'rally.reveal.estimate': 'Schätzfrage',
    'rally.reveal.places': 'Siegerehrung',
    'rally.reveal.here': 'Alle da?',
    'rally.reveal.soon': 'Gleich wird aufgelöst',
    'rally.reveal.open.one': 'Eine Schätzfrage ist noch offen',
    'rally.reveal.open.other': '{n} Schätzfragen sind noch offen',
    'rally.reveal.open.none': 'Als Nächstes kommt die Siegerehrung',
    'rally.reveal.follows': 'Euer Handy zieht mit, sobald {lead} blättert',
    'rally.reveal.leadBody':
        'Du blätterst, alle Handys ziehen mit. Punkte kannst du noch ändern, bis die Siegerehrung beginnt.',
    'rally.reveal.points': '{points} bis jetzt.',
    'rally.reveal.pointsAnd.one':
        '{points} bis jetzt. Die Schätzfrage fehlt noch.',
    'rally.reveal.pointsAnd.other':
        '{points} bis jetzt. Die Schätzfragen fehlen noch.',
    'rally.reveal.byLead': 'Die Spielleitung hat das Spiel beendet.',
    'rally.reveal.go.estimate': 'Schätzfrage aufdecken',
    'rally.reveal.go.next': 'Nächste Schätzfrage',
    'rally.reveal.go.value': 'Und richtig ist …',
    'rally.reveal.go.places': 'Zur Siegerehrung',
    'rally.reveal.go.place': 'Nächster Platz',
    'rally.reveal.go.winner': 'Siegerteam zeigen',
    'rally.reveal.go.end': 'Rallye beenden',
    'rally.reveal.skip': 'Direkt zum Ergebnis',
    'rally.reveal.skip.title': 'Finale überspringen?',
    'rally.reveal.skip.body':
        'Alle sehen dann sofort das Ergebnis. Zurück geht es nicht.',
    'rally.reveal.skip.yes': 'Überspringen',
    'rally.reveal.at': 'Schätzfrage bei {place}',
    'rally.reveal.atOf': 'Schätzfrage {n} von {total}, {place}',
    'rally.reveal.guesses': 'Das haben die Teams getippt.',
    'rally.reveal.noGuess': 'Hier hat kein Team getippt.',
    'rally.reveal.noGuessOf': 'Ohne Tipp: {teams}',
    'rally.reveal.off': '{n} daneben',
    'rally.reveal.exact': 'Genau getroffen',
    'rally.reveal.you': '{team} (ihr)',
    'rally.reveal.backToFront': 'Von hinten nach vorn.',
    'rally.reveal.secret': 'Noch geheim',
    'rally.reveal.secretRange': 'Platz 1 bis {n}',
    'rally.reveal.winner': 'Das Siegerteam',
    'rally.reveal.tie': 'Gemeinsam auf Platz 1',
    'rally.reveal.nobody': 'Diesmal ohne Sieger',
    'rally.reveal.nobodyBody': 'Alle Teams spielen außer Wertung.',
    'rally.reveal.faster': 'Punktgleich, aber schneller',
    'rally.reveal.said': 'Platz {rank}: {team}, {points}',
    'rally.reveal.leaveBody':
        'Das Finale läuft ohne dich weiter. Deine Coins bleiben dir, und das Ergebnis siehst du hier, sobald alles aufgelöst ist.',
    'rally.reveal.offline':
        'Keine Verbindung. Sobald du wieder Netz hast, geht es hier weiter.',
    'rally.reveal.silent':
        'Von {lead} kommt gerade nichts. Du kannst weiterblättern, alle Handys ziehen mit.',
    'rally.reveal.changePoints': 'Bei welchem Team?',
    'rally.reveal.own.title': 'Eure Rallye wird aufgelöst',
    'rally.reveal.own.body': 'Gleich steht fest, wer gewonnen hat.',
    'rally.reveal.own.action': 'Zum Finale',
    'rally.guess.label': 'Eure Zahl',
    'rally.guess.rule':
        'Ihr habt einen Tipp. Wie nah ihr dran seid, zeigt das Finale.',
    'rally.guess.unreadable':
        'Bitte nur eine Zahl, höchstens drei Stellen nach dem Komma.',
    'rally.guess.done': 'Euer Tipp steht',
    'rally.guess.later': 'Wie nah ihr dran seid, zeigt das Finale.',
    'rally.guess.yours': 'Euer Tipp',
    'rally.score.guessed': 'Tipp abgegeben',
    'rally.score.visited': 'dort gewesen',
    'rally.own.note': 'Eine Nachricht für euch',
    'rally.own.writtenInGerman': 'Auf Deutsch geschrieben',
    'rally.own.writtenInEnglish': 'Auf Englisch geschrieben',
    'rally.own.report': 'Text melden',
    'rally.own.reportName': 'Text zu „{place}“',
    'rally.own.later': 'Was richtig ist, seht ihr nach der Rallye.',
    'rally.own.solution': 'Richtig ist: {answer}',
    'rally.own.solution.range': '{n}, {range} mehr oder weniger zählt auch',
    'rally.visit.body': 'Hier gibt es nichts zu lösen.',
    'rally.visit.empty':
        'Hier gibt es nichts zu lösen. Schaut euch um, dann geht es weiter.',
    'rally.late.note': 'Station {n}: Da ist noch eine Nachricht für euch',
    'rally.late.read': 'Lesen',
    'rally.result.noQuestion': 'Station ohne Frage',
    'rally.late.guessed': 'Station {n}: Euer Tipp ist angekommen',
    'rally.done.planned':
        'Sobald alle Teams fertig sind, beginnt das Finale. Bleibt in der Nähe.',
    'rally.done.plannedWaiting':
        'Eure letzten Antworten warten noch auf Netz. Sie zählen, wenn sie vor dem Finale ankommen.',
    'rally.reward.notPlaying':
        'Du hast geleitet und nicht selbst gespielt. Coins gibt es fürs Mitspielen.',
    'rally.reward.placesOpen':
        'Hier ließen sich die Fragen überall öffnen. Coins gibt es nur, wenn man zu den Orten gehen muss.',
    'rally.reward.tooFewFact':
        'Coins gibt es ab {n} beantworteten FACT-Rätseln im Team. Eigene Fragen der Spielleitung zählen nicht mit.',
    'rally.reward.phoneOnly':
        'Du bekommst sie, weil du mit deinem Konto gespielt hast. Wer ohne Handy dabei war, bekommt keine.',
    'rally.result.answers': 'Die Antworten',
    'rally.result.knew.one': '{n} von {total} Teams wusste es',
    'rally.result.knew.other': '{n} von {total} Teams wussten es',
    'rally.result.knewNone': 'Kein Team wusste es',
    'rally.result.closed': 'Geschlossen, zählt für niemanden',
    'rally.result.best': 'Am nächsten dran: {teams}',
    'rally.result.own': 'Ihr: {text}',
    'rally.result.noSolutions':
        'Lösungen, die ein Team nicht gefunden hat, verrät FACT nicht. Vor Ort kann es noch jeder allein versuchen.',
    'rally.lead.endAsk.body':
        'Das Spiel ist dann für alle vorbei. Offene Stationen zählen nicht mehr.',
    'rally.lead.endAsk.onWay': 'Noch unterwegs: {teams}.',
    'rally.lead.endAsk.silent':
        'Länger nicht verbunden: {teams}. Antworten, die dort noch auf Netz warten, kämen zu spät.',
    'rally.trial.estimate': 'Wie viele Schritte ist Mia gestern gegangen?',
    'rally.trial.question': 'Wie heißt die App, mit der ihr gerade spielt?',
    'rally.trial.words':
        'Hier gibt es nichts zu lösen. Macht ein Foto von eurem Team und zieht weiter.',
    'rally.trial.note': 'Läuft bei euch! Als Nächstes wird geschätzt.',
    // Ende geplante Runde.
    'rally.round.loading': 'Deine Runde wird geladen …',
    'rally.round.needsNet': 'Deine Runde erscheint, sobald du Netz hast.',
    'rally.round.retry': 'Noch mal versuchen',
    'rally.round.none': 'Du bist gerade in keiner Runde.',
    'rally.sync.offline':
        'Keine Verbindung. Spielt ruhig weiter, eure Antworten gehen später hinaus.',
    'rally.sync.off':
        'Runden mit Freunden gehen gerade nicht. Schau später noch mal vorbei.',
    'rally.sync.refreshing': 'wird aktualisiert',
    'rally.sync.update':
        'Bitte aktualisiere FACT, damit du weiterspielen kannst.',
    'rally.time.left': 'noch {n} Min.',
    'rally.time.seconds': 'noch {time}',
    'rally.time.five': 'Noch 5 Minuten',
    'rally.way.cannotReach': 'Wir kommen nicht hin',
    'rally.way.cannotBody':
        'Ihr steht davor, und dein Handy merkt es nicht? Dann öffnet die Frage selbst. Ist der Ort zu, lasst ihn aus.',
    'rally.way.cannotBodyNoQuestion':
        'Ihr steht davor, und dein Handy merkt es nicht? Dann öffnet die Station selbst. Ist der Ort zu, lasst ihn aus.',
    'rally.way.hintNoQuestion':
        'Lauft zum Punkt auf der Karte. Sobald ihr weniger als {r} m entfernt seid, öffnet sich die Station.',
    'rally.way.reportedNote':
        'Öffnet ihr mehr als die Hälfte der Stationen so, gibt es keinen Bonus.',
    'rally.way.skip': 'Station auslassen',
    'rally.way.skipBody':
        'Für diese Station gibt es dann keine Punkte. Das gilt für dein ganzes Team.',
    'rally.way.locationOff':
        'Dein Standort ist aus. Ist er an, öffnen sich die Fragen von selbst.',
    'rally.way.locationAsk':
        'Mit deinem Standort öffnen sich die Fragen von selbst. Deine Freunde sehen ihn nicht.',
    'rally.way.mapsFailed': 'Die Karten-App ließ sich nicht öffnen.',
    'rally.way.openSettings': 'Einstellungen öffnen',
    'rally.sent.title': 'Eure Antwort wartet auf Netz',
    'rally.sent.body':
        'Sie geht von selbst hinaus. Geht ruhig weiter, das Ergebnis kommt nach.',
    'rally.sent.secondTry':
        'War sie falsch, verfällt der zweite Versuch, sobald ihr an der nächsten Station seid.',
    'rally.late.right': 'Station {n}: richtig!',
    'rally.late.wrong': 'Station {n}: leider falsch',
    'rally.late.open':
        'Station {n} war noch nicht richtig. Ihr könnt es noch einmal versuchen.',
    'rally.late.show': 'Ansehen',
    'rally.late.back': 'Zur Frage',
    'rally.answer.mateWrong':
        '{name} hat „{answer}“ geantwortet. Das war es nicht.',
    'rally.answer.wrong': '„{answer}“ war es nicht.',
    'rally.answer.giveUp': 'Ohne zweiten Versuch weiter',
    'rally.answer.lapsed': 'Den zweiten Versuch habt ihr nicht genutzt.',
    'rally.answer.inFact': 'Mehr dazu steht im Fakt.',
    'rally.answer.toResult': 'Zum Ergebnis',
    'rally.hint.offline': 'Für den Hinweis braucht ihr Netz.',
    'rally.notice.faster':
        '{name} war schneller. Für euer Team zählt die Antwort von {name}.',
    'rally.notice.ownPhone':
        'Von deinem anderen Handy kam schon eine Antwort. Die zählt.',
    'rally.notice.movedOn':
        'Station {n}: Dein Team war schon weiter. Deine Antwort zählt nicht mehr.',
    'rally.notice.notReadable':
        'Station {n}: Hier war eine Zahl gefragt. Die Antwort zählt nicht, hat aber auch keinen Versuch gekostet.',
    'rally.notice.tooLate':
        'Eine Antwort kam erst nach dem Ende an. Sie zählt nicht mehr.',
    'rally.notice.lost':
        'Eine Antwort konnten wir nicht mehr abgeben. Sie zählt nicht.',
    'rally.notice.ok': 'Verstanden',
    'rally.failure.offline': 'Keine Verbindung. Versuch es gleich noch mal.',
    // P145, E-876.
    'rally.map.offline': 'Ohne Netz bleibt die Karte oft leer.',
    'rally.last.body':
        'Die letzten Antworten kommen noch an. Gleich steht hier das Ergebnis.',
    'rally.last.offline': 'Das Ergebnis kommt, sobald du Netz hast.',
    'rally.done.title': 'Alle Stationen geschafft!',
    'rally.done.body':
        'Das Ergebnis steht fest, sobald das andere Team fertig oder die Zeit um ist.',
    'rally.done.waiting':
        'Eure letzten Antworten warten noch auf Netz. Danach kommt das Ergebnis.',
    'rally.done.finished': 'fertig',
    'rally.leave.body':
        'Dein Team spielt ohne dich weiter. Mit dem Code kommst du bis zum Ende zurück.',
    'rally.leave.lastOfTeam':
        'In deinem Team ist sonst niemand mehr. Wenn du gehst, beantwortet es keine Fragen mehr.',
    'rally.leave.last':
        'Außer dir ist niemand mehr dabei. Wenn du gehst, ist die Runde vorbei.',
    'rally.end.button': 'Runde beenden',
    'rally.end.title': 'Runde für alle beenden?',
    'rally.end.body':
        'Alle sehen dann das Ergebnis. Offene Stationen zählen nicht mehr.',
    'rally.end.confirm': 'Beenden',
    'rally.end.cancel': 'Weiterspielen',
    'rally.score.stations': 'Eure Stationen',
    'rally.score.open': 'offen',
    'rally.score.skipped': 'ausgelassen',
    'rally.score.wrong': 'falsch',
    'rally.score.waiting': 'wartet auf Netz',
    'rally.fact.collected': 'Schon in deinem Reisebuch',
    'rally.fact.archived': 'Diesen Fakt gibt es nicht mehr.',
    'rally.fact.guest': 'Mit Konto sammelst du diesen Fakt.',
    'rally.fact.offline': 'Der Fakt erscheint, sobald du Netz hast.',
    // Das Ergebnis der Runde (P126, R6).
    'rally.end.timeUp': 'Die Zeit war um.',
    'rally.end.byLead': 'Die Runde wurde vorzeitig beendet.',
    'rally.end.stats.answered': 'Beantwortet',
    'rally.speed.notFinished':
        'Den Zielbonus gibt es erst, wenn alle Stationen erledigt sind.',
    'rally.speed.skipped':
        'Für den Zielbonus dürft ihr höchstens eine Station auslassen.',
    'rally.speed.tooManyReported':
        'Kein Zielbonus, weil ihr mehr als die Hälfte der Stationen mit „Wir sind da“ geöffnet habt.',
    'rally.speed.tooFast':
        'So schnell ist zu Fuß niemand, darum gab es keinen Zielbonus.',
    'rally.cancelled.title': 'Diese Runde findet nicht statt',
    'rally.cancelled.byLead': 'Sie wurde abgesagt.',
    'rally.cancelled.expired': 'Sie wurde nicht rechtzeitig gestartet.',
    'rally.reward.coins.one': '+1 Coin',
    'rally.reward.coins.other': '+{n} Coins',
    'rally.reward.paid': 'Der Bonus für eure Runde ist auf deinem Konto.',
    'rally.reward.claiming':
        'Der Bonus für eure Runde wird gerade gutgeschrieben.',
    'rally.reward.waiting':
        'Der Bonus für eure Runde kommt auf dein Konto, sobald du Netz hast.',
    'rally.reward.later':
        'Den Bonus für eure Runde bekommst du, wenn du FACT später wieder öffnest.',
    'rally.reward.none': 'Diesmal keine Coins',
    'rally.reward.left': 'Du bist vor dem Ende gegangen.',
    'rally.reward.alone':
        'Coins gibt es, wenn am Ende mindestens zwei Leute dabei sind.',
    'rally.reward.tooFew':
        'Coins gibt es ab {n} beantworteten Stationen im Team.',
    'rally.reward.tooManyReported':
        'Mehr als die Hälfte der Stationen habt ihr mit „Wir sind da“ geöffnet.',
    'rally.reward.joinedLate':
        'Als du dazukamst, hatte dein Team schon die Hälfte geschafft.',
    'rally.reward.alreadyToday':
        'Den Bonus gibt es einmal am Tag, und du hattest ihn an diesem Tag schon.',
    'rally.reward.guestTitle': 'Coins gibt es mit einem Konto',
    'rally.reward.guestBody':
        'Mit einem Konto sammelst du beim nächsten Mal Fakten und Coins.',
    // Der Rundgang (P125). Eigene Texte, wo die Quelle auf Deutsch „Tour“ sagt
    // (J136) oder den Fall nicht kennt.
    'walk.wish.title': 'Worauf hast du Lust?',
    'walk.wish.highlights': 'Highlights',
    'walk.wish.all': 'Alles',
    'walk.noTours': 'Hier gibt es noch keine Rundgänge.',
    'walk.allKnown': 'Hier kennst du schon alles.',
    'walk.almostAllKnown': 'Hier kennst du schon fast alles.',
    'walk.elsewhere': 'Woanders',
    'walk.retry': 'Nochmal',
    'walk.start.here': 'Hier, wo ich bin',
    'walk.start.highlights': 'Mitten in den Highlights',
    'walk.start.onFoot.one': '{n} Minute zu Fuß',
    'walk.start.onFoot.other': '{n} Minuten zu Fuß',
    'walk.start.away': '{distance} von dir',
    'walk.start.elsewhereSub': 'Suchen oder auf der Karte zeigen',
    'walk.start.onMap': 'Auf der Karte wählen',
    'walk.start.searchTitle': 'Wo willst du starten?',
    'walk.start.pinTitle': 'Zeig auf deinen Start',
    'walk.around.many': 'Viele Geschichten ringsum',
    'walk.around.some': 'Einige Geschichten ringsum',
    'walk.around.few': 'Wenige Geschichten ringsum',
    'walk.around.none': 'Keine Geschichten ringsum',
    'walk.time.title': 'Wie viel Zeit hast du?',
    'walk.time.unit': 'Minuten',
    'walk.time.spoken': '{minutes}, {stops}, {distance}',
    'walk.tooShort.now': 'In {n} Minuten geht hier kein Rundgang.',
    'walk.filled': '{matching} und {others} am Weg.',
    'walk.filled.highlights.one': '{n} Highlight',
    'walk.filled.highlights.other': '{n} Highlights',
    'walk.filled.matching.one': '{n} passende Geschichte',
    'walk.filled.matching.other': '{n} passende Geschichten',
    'walk.filled.others.one': '{n} andere Geschichte',
    'walk.filled.others.other': '{n} andere Geschichten',
    'walk.filled.none':
        'Davon liegt hier nichts am Weg, dafür {n} andere Geschichten.',
    'walk.overview.topics': 'Themen',
    'walk.overview.start': 'Start',
    'walk.overview.time': 'Zeit',
    'walk.overview.stops': 'Stopps',
    'walk.stops.highlight': 'Highlight',
    'walk.stops.least': 'Drei Stopps bleiben mindestens.',
    'walk.map.city': 'Karte mit den Geschichten der Stadt',
    'walk.map.start': 'Karte rund um deinen Start',
    'walk.map.route': 'Karte mit deiner Route',
    'walk.minutes': '{n} Minuten',
    'walk.replan': 'Neu planen',
    'walk.replanAsk':
        'Neu planen? Deine Änderungen an den Stopps gehen dabei verloren.',
    'walk.keepStops': 'Stopps behalten',
    'walk.loading': 'Geschichten werden geladen …',
    'walk.loadFailed': 'Die Geschichten lassen sich gerade nicht laden.',
    'walk.tooFew':
        'Hier gibt es noch zu wenige Geschichten. Wähl einen anderen Start.',
    'walk.tooShort':
        'In {n} Minuten geht hier kein Rundgang. Ab {from} Minuten schon.',
    'walk.short': 'Mehr als {n} Minuten gibt deine Auswahl hier nicht her.',
    'walk.matches': '{n} von {total} Stopps passen zu {topics}.',
    'walk.start.title': 'Wo geht’s los?',
    'walk.start.imprecise': 'Dein Standort ist gerade zu ungenau.',
    'walk.start.share': 'Standort freigeben',
    'walk.start.off': 'Der Standort ist aus.',
    'walk.start.settings': 'Einstellungen öffnen',
    'walk.start.useHere': 'Hier starten',
    'walk.start.moveMap': 'Schieb die Karte, bis die Fahne am Start steht.',
    'walk.note.proposal':
        'Die Route ist ein Vorschlag. Achte unterwegs auf Verkehr und Wege.',
    'walk.note.meters': 'Die Meter sind aus der Luftlinie geschätzt.',
    'walk.note.onFoot': 'Strecke und Zeit gelten für den echten Fußweg.',
    'walk.note.longer':
        'Zu Fuß dauert das etwa {n} Minuten länger, als du wolltest. Nimm '
        'Stopps heraus, wenn es kürzer sein soll.',
    'walk.note.open':
        'Lass die App beim Gehen offen, sonst springen die Geschichten nicht auf.',
    'walk.stopsGone':
        'Nicht mehr alle Geschichten sind da. Route und Zeit sind neu berechnet.',
    'walk.allCollected':
        'Alle Stopps kanntest du schon. Hier ist eine neue Route.',
    'walk.collected.one': '{n} Stopp hast du schon, die Route ist kürzer.',
    'walk.collected.other': '{n} Stopps hast du schon, die Route ist kürzer.',
    'walk.go': 'Losgehen',
    'walk.away':
        'Zum Startpunkt sind es {distance}. Es geht gleich zum ersten Stopp.',
    'walk.tooFar':
        'Der Startpunkt ist {distance} weg. Losgehen kannst du, wenn es höchstens 10 km sind.',
    'walk.replanHere': 'Hier neu planen',
    'walk.needsLocation': 'Zum Losgehen brauchen wir deinen Standort.',
    'walk.searching': 'Standort wird gesucht',
    'walk.startTour': 'Tour starten',
    'walk.endTour': 'Tour beenden',
    'walk.endTourAsk': 'Tour beenden?',
    'walk.toGoal': 'Zum Ziel',
    'walk.doneAtGoal': 'Du bist am Ziel.',
    'walk.goalAnnounce': 'Du bist am Ziel',
    'walk.sealed': 'Öffnet sich, wenn du da bist',
    'walk.sealedSpoken': 'Stopp {n}. Öffnet sich, wenn du da bist',
    'walk.readAnyway': 'Trotzdem lesen',
    'walk.oneAtATime': 'Es geht immer nur eine Tour auf einmal.',
    'walk.stop': 'Stopp {n} von {total}',
    'walk.detour': 'Abstecher am Weg',
    'walk.resume': 'Weiter bei Stopp {n} von {total}',
    'walk.row': 'Stopp {n}: {category}, {distance}',
    'walk.direction': '{distance}, Richtung {direction}',
    'walk.collect': 'Einsammeln',
    'walk.skip': 'Auslassen',
    'walk.skipAria': 'Stopp {n} auslassen',
    'walk.unskip': 'Zurückholen',
    'walk.unskipAria': 'Stopp {n} zurückholen',
    'walk.reached': 'geschafft',
    'walk.skipped': 'ausgelassen',
    'walk.gone': 'nicht mehr da',
    'walk.allStops': 'Alle Stopps',
    'walk.fewerStops': 'Stopps einklappen',
    'walk.end': 'Beenden',
    'walk.endAsk': 'Rundgang beenden?',
    'walk.goOn': 'Weitergehen',
    'walk.toStart': 'Zum Startpunkt',
    'walk.toStartSub': 'Alle Stopps sind erledigt.',
    'walk.endHere': 'Hier beenden',
    'walk.done': 'Geschafft!',
    'walk.doneSub': 'Du bist wieder am Start.',
    'walk.showResult': 'Ergebnis ansehen',
    'walk.stillGoing': 'Dein Rundgang ist über einen Tag her. Weitergehen?',
    'walk.storiesGone': 'Diese Geschichten gibt es nicht mehr.',
    'walk.waiting': 'Dein Rundgang wartet auf eine Verbindung.',
    'walk.result.title': 'Dein Rundgang',
    'walk.result.stops': 'Stopps',
    'walk.result.detours.one': 'Abstecher',
    'walk.result.detours.other': 'Abstecher',
    'walk.result.walked': 'gelaufen',
    'walk.result.time': 'geplant {n} Min',
    'walk.result.minutes': '{n} Min',
    'walk.result.about': 'ca. {distance}',
    'walk.result.ofTotal': '{n} von {total}',
    'walk.reachedAnnounce': 'Stopp {n} von {total} geschafft',
    'walk.homeAnnounce': 'Du bist wieder am Start',
    'walk.huntAsk':
        'Eine Schnitzeljagd und ein Rundgang gehen nicht gleichzeitig.',
    // P133: der Kopf von `StepSheet`, für die Vorlesehilfe.
    'steps.progress': 'Frage {n} von {total}',
    // P134: der goldene Kreis auf der Karte.
    'daily.circle.intro':
        'Jeden Morgen steht hier eine neue Geschichte. Tipp drauf!',
    'daily.circle.label': 'Geschichte des Tages, {day}. {month}',
    'daily.circle.months':
        'Januar Februar März April Mai Juni Juli August September Oktober November Dezember',
    // P141: die Seite der Redaktion.
    'editorial.title': 'Redaktion',
    'editorial.loading': 'Geschichten werden geladen',
    'editorial.loadFailed': 'Die Geschichten konnten nicht geladen werden.',
    'editorial.failed.title': 'Gerade geht es nicht',
    'editorial.retry': 'Nochmal versuchen',
    'editorial.leave': 'Zurück zum Profil',
    'editorial.noAccount.title': 'Melde dich an',
    'editorial.noAccount.body':
        'Diese Seite ist für die Redaktion. Dafür brauchst du dein Konto.',
    'editorial.refusal.notAllowed.title': 'Hier liest die Redaktion',
    'editorial.refusal.notAllowed':
        'Dein Konto gehört nicht oder nicht mehr dazu.',
    'editorial.refusal.notAvailableYet.title': 'Noch nicht freigeschaltet',
    'editorial.refusal.notAvailableYet':
        'Der Server kann die Geschichten noch nicht ausgeben. Sobald er es kann, stehen sie hier.',
    'editorial.card.waiting.one': '{n} Geschichte wartet',
    'editorial.card.waiting.other': '{n} Geschichten warten',
    'editorial.card.oldest': 'Die älteste {since}',
    'editorial.card.none': 'Gerade wartet nichts auf dich.',
    'editorial.sinceToday': 'seit heute',
    'editorial.since.one': 'seit gestern',
    'editorial.since.other': 'seit {n} Tagen',
    'editorial.waiting.one': '{n} Geschichte wartet',
    'editorial.waiting.other': '{n} Geschichten warten',
    'editorial.intro':
        'Eine nach der anderen, die älteste zuerst. Du kannst jederzeit aufhören.',
    'editorial.begin': 'Anfangen',
    'editorial.continue': 'Weitermachen',
    'editorial.checkAgain': 'Noch einmal nachsehen',
    'editorial.empty.title': 'Alles gelesen',
    'editorial.empty.body': 'Gerade wartet keine Geschichte.',
    'editorial.empty.taken.one':
        'Eine hast du schon genommen, da fehlt noch etwas.',
    'editorial.empty.taken.other':
        '{n} hast du schon genommen, da fehlt noch etwas.',
    'editorial.all': 'Alle ansehen',
    'editorial.all.taken.one': 'Eine davon hast du schon genommen',
    'editorial.all.taken.other': '{n} davon hast du schon genommen',
    'editorial.all.fresh': 'Noch zu lesen',
    'editorial.all.takenTitle': 'Schon genommen, da fehlt noch etwas',
    'editorial.decided': 'Zuletzt entschieden',
    'editorial.decided.sub': 'Seit du die App geöffnet hast',
    'editorial.untitled': 'Ohne Titel',
    'editorial.gone.title': 'Diese Geschichte ist nicht mehr offen',
    'editorial.gone.body':
        'Jemand anderes hat schon entschieden, oder sie wurde zurückgezogen.',
    'editorial.gone.next': 'Weiter',
    'editorial.left': 'Noch {n} zu lesen',
    'editorial.later': 'Später',
    'editorial.laterBatch': 'Später, am Stück',
    'editorial.giveBack': 'Zurückgeben',
    'editorial.take': 'Nehmen',
    'editorial.source': 'Woher',
    'editorial.source.none': 'Keine Angabe',
    'editorial.author': 'Erzählt von {name}',
    'editorial.author.none': 'Möchte ohne Namen bleiben',
    'editorial.place': 'Name der Stelle',
    'editorial.place.show': 'So an der Geschichte zeigen',
    'editorial.nearby': 'Steht schon in der Nähe',
    'editorial.nearby.failed': 'Der Text lässt sich gerade nicht laden.',
    'editorial.second':
        'Das ist eine neue Fassung einer Geschichte, die schon einmal zurückging.',
    'editorial.secondWith':
        'Eine neue Fassung. Zurück ging sie mit: „{reason}“',
    'editorial.remark.unreadable':
        'Ein Teil dieser Geschichte lässt sich nicht lesen. Du kannst sie nur zurückgeben.',
    'editorial.remark.published':
        'Sie will eine Geschichte ändern, die schon auf der Karte steht. Übernehmen geht noch nicht, nur zurückgeben.',
    'editorial.remark.noCity':
        'Hier ist keine unserer Städte in der Nähe. Auf die Karte kann sie deshalb noch nicht.',
    'editorial.remark.mine':
        'Die hast du selbst geschrieben. Lass am besten jemand anderen entscheiden.',
    'editorial.remark.nearby':
        'Gleich daneben steht schon eine Geschichte. Ist es dieselbe?',
    'editorial.remark.phone': 'Da steht eine Telefonnummer.',
    'editorial.remark.mail': 'Da steht eine E-Mail-Adresse.',
    'editorial.remark.link': 'Im Text steht ein Link.',
    'editorial.remark.otherCity':
        'Die Stelle gehört zu {city}. Dort kommt sie auf die Karte.',
    'editorial.remark.noSource':
        'Es steht nicht dabei, woher die Geschichte ist. Nimmst du sie, trägst du das nach.',
    'editorial.back.title': 'Was soll die Person wissen?',
    'editorial.back.intro': 'Sie liest genau das, was hier steht.',
    'editorial.back.field': 'Dein Satz an die Person',
    'editorial.back.again':
        'Sie kann die Geschichte ändern und noch einmal schicken. Ein endgültiges Nein gibt es noch nicht.',
    'editorial.back.send': 'Zurückschicken',
    'editorial.back.more': 'Bitte mehr erzählen',
    'editorial.back.more.text':
        'Schöner Anfang! Erzähl uns noch, wann das war und wer dabei war.',
    'editorial.back.source': 'Woher weißt du das?',
    'editorial.back.source.text':
        'Woher weißt du das? Schreib es kurz dazu, auch „von meiner Oma“ reicht.',
    'editorial.back.privacy': 'Fremde Daten',
    'editorial.back.privacy.text':
        'Bitte nimm den vollen Namen und die Kontaktdaten heraus. Dann nehmen wir sie gern.',
    'editorial.back.known': 'Steht schon da',
    'editorial.back.known.text':
        'Diese Geschichte steht hier schon auf der Karte. Weißt du noch etwas, das dort fehlt?',
    'editorial.back.place': 'Ort stimmt nicht',
    'editorial.back.place.text':
        'Der Ballon sitzt an der falschen Stelle. Schieb ihn bitte dorthin, wo es passiert ist.',
    'editorial.back.ad': 'Werbung',
    'editorial.back.ad.text':
        'Das ist Werbung. Auf die Karte kommen nur Geschichten über den Ort.',
    'editorial.category.title': 'Welcher Ballon passt?',
    'editorial.category.change': 'Anderen Ballon wählen',
    'editorial.language.de': 'Deutsch',
    'editorial.language.en': 'Englisch',
    'editorial.translate.title': 'Jetzt noch auf {language}',
    'editorial.translate.intro':
        'Ohne beide Sprachen kommt keine Geschichte auf die Karte.',
    'editorial.translate.step1':
        'Kopier das Original. Titel, Text und Quelle gehen in einem Stück mit.',
    'editorial.translate.step2':
        'Übersetz es in deiner Übersetzer-App auf {language}. Die Zahlen in den Klammern bleiben stehen.',
    'editorial.translate.step3': 'Kopier die Übersetzung und füg sie hier ein.',
    'editorial.translate.copy': 'Original kopieren',
    'editorial.translate.copied': 'Kopiert',
    'editorial.translate.paste': 'Übersetzung einfügen',
    'editorial.translate.write': 'Lieber selbst schreiben',
    'editorial.paste.empty': 'Es ist noch nichts kopiert.',
    'editorial.paste.same':
        'Das ist noch das Original. Übersetz es erst und kopier dann die Übersetzung.',
    'editorial.paste.unsplit':
        'Die Zahlen in den Klammern fehlen, deshalb steht alles im Text. Hol den Titel bitte nach oben.',
    'editorial.compare.title': 'Klingt das richtig?',
    'editorial.compare.intro':
        'Oben das Original, darunter {language}. Tipp hinein, um etwas zu ändern.',
    'editorial.wording.title': 'Text ausbessern',
    'editorial.wording.intro':
        'Nur Kleinigkeiten wie Tippfehler. Fehlt etwas, gib sie lieber zurück.',
    'editorial.wording.source':
        'Woher ist die Geschichte? Ohne Quelle kommt sie nicht auf die Karte.',
    'editorial.field.title': 'Titel',
    'editorial.field.body': 'Geschichte',
    'editorial.field.source': 'Woher',
    'editorial.field.sourceEmpty': 'Leer gelassen, steht dort das Original.',
    'editorial.fits': 'Passt so',
    'editorial.lastLook.title': 'So steht sie auf der Karte',
    'editorial.fix': 'Ausbessern',
    'editorial.unfinished': 'Da fehlt noch etwas im Text.',
    'editorial.tooLong': 'Ein Text ist zu lang für die Karte. Kürz ihn bitte.',
    'editorial.quality.title':
        'Wie gern sollen Rundgang und Jagd hier vorbeikommen?',
    'editorial.quality.1': 'Eher selten',
    'editorial.quality.2': 'Normal',
    'editorial.quality.3': 'Gern',
    'editorial.publish': 'Auf die Karte',
    'editorial.undo': 'Rückgängig',
    'editorial.look': 'Ansehen',
    'editorial.held.approve': '„{title}“ kommt gleich auf die Karte.',
    'editorial.held.back': '„{title}“ geht gleich zurück.',
    'editorial.held.failed':
        '„{title}“ ist nicht angekommen. Alles liegt noch hier.',
    'editorial.held.gone':
        'Bei „{title}“ war jemand schneller, oder sie wurde zurückgezogen.',
    'editorial.state.approve.held': 'Kommt gleich auf die Karte',
    'editorial.state.approve.sending': 'Wird geschickt',
    'editorial.state.approve.done': 'Steht auf der Karte',
    'editorial.state.back.held': 'Geht gleich zurück',
    'editorial.state.back.sending': 'Wird geschickt',
    'editorial.state.back.done': 'Zurückgegeben',
    'editorial.failure.offline':
        'Nicht angekommen. Versuch es mit Netz noch einmal.',
    'editorial.failure.unexpected':
        'Beim Server ging etwas schief. Versuch es noch einmal.',
    'editorial.failure.notAllowed':
        'Der Server hat abgelehnt. Dein Konto gehört gerade nicht zur Redaktion.',
    'editorial.failure.notAvailableYet': 'Der Server kann das noch nicht.',
    'editorial.failure.gone':
        'War schon entschieden oder zurückgezogen. Von dir ist nichts angekommen.',
    'editorial.failure.tooFar': 'Die Stelle ist zu weit weg von der Stadt.',
    'editorial.failure.incomplete':
        'Dem Server fehlt etwas. Sieh nach, ob beide Sprachen und die Quelle da sind.',
    'editorial.failure.refused':
        'Der Server nimmt sie so nicht an. Öffne sie und sieh noch einmal darüber.',
    'editorial.sendAgain': 'Noch einmal schicken',
    'editorial.reopen': 'Wieder öffnen',
    'editorial.photo.row': 'Foto dazu',
    'editorial.photo.row.open': 'Noch nicht entschieden',
    'editorial.photo.row.texts': 'Die Beschreibung fehlt noch',
    'editorial.photo.row.take': 'Kommt mit auf die Karte',
    'editorial.photo.row.refuse': 'Kommt nicht dazu: {reason}',
    'editorial.photo.row.later': 'Wird später geprüft',
    'editorial.photo.unknown':
        'Ob ein Foto dabei ist, lässt sich gerade nicht laden. Gibt es eins, wartet es später auf der Übersicht.',
    'editorial.photo.title': 'Passt das Foto?',
    'editorial.photo.intro':
        'Zoom hinein: Ist jemand zu erkennen oder ein Kennzeichen zu lesen?',
    'editorial.photo.refuse': 'Nicht nehmen',
    'editorial.photo.later': 'Foto später',
    'editorial.photo.label': 'Foto zur Geschichte',
    'editorial.photo.loading': 'Das Foto lädt',
    'editorial.photo.failed':
        'Das Foto lädt gerade nicht. Ungesehen lässt es sich nicht nehmen.',
    'editorial.photo.missing':
        'Das Foto lässt sich nicht öffnen. Vielleicht wurde es gerade entfernt.',
    'editorial.photo.gone.title': 'Das Foto ist nicht mehr da',
    'editorial.photo.gone.body':
        'Es wurde entfernt, oder jemand anderes war schneller.',
    'editorial.photo.unknownStory':
        'Zu welcher Geschichte es gehört, sagt der Server noch nicht. Bist du beim Ort unsicher, lass es liegen.',
    'editorial.photo.texts.title': 'Was ist darauf zu sehen?',
    'editorial.photo.texts.intro':
        'Für alle, die das Foto nicht sehen können. Ein Satz reicht.',
    'editorial.photo.texts.same': 'Das ist derselbe Satz wie auf Deutsch.',
    'editorial.photo.text.de': 'Auf Deutsch',
    'editorial.photo.text.en': 'Auf Englisch',
    'editorial.photo.show': 'Foto zeigen',
    'editorial.photo.why': 'Warum nicht?',
    'editorial.photo.why.intro':
        'Die Person liest den Grund bei ihrer Geschichte.',
    'editorial.photo.whyRemove': 'Warum muss es weg?',
    'editorial.photo.whyRemove.intro':
        'Ein entferntes Foto kommt nicht zurück. Die Person liest den Grund.',
    'editorial.photo.reason.person': 'Jemand ist zu erkennen',
    'editorial.photo.reason.plate': 'Kennzeichen lesbar',
    'editorial.photo.reason.wrongPlace': 'Nicht dieser Ort',
    'editorial.photo.reason.notOwn': 'Nicht selbst gemacht',
    'editorial.photo.reason.blurry': 'Unscharf',
    'editorial.photo.reason.unsuitable': 'Passt nicht zur Geschichte',
    'editorial.photo.back.waits':
        'Das Foto bleibt dabei. Du prüfst es mit der neuen Fassung.',
    'editorial.photo.back.refused': 'Das Foto lehnst du mit ab: {reason}.',
    'editorial.photos.waiting.one': '{n} Foto wartet',
    'editorial.photos.waiting.other': '{n} Fotos warten',
    'editorial.photos.reported': 'Gemeldet: {n}',
    'editorial.photos.off':
        'Fotos prüfen geht noch nicht, dem Server fehlt es noch.',
    'editorial.photos.title': 'Fotos',
    'editorial.photos.intro':
        'Die Geschichte dazu ist schon entschieden, oder jemand hat das Foto gemeldet.',
    'editorial.photos.empty': 'Gerade wartet kein Foto.',
    'editorial.photos.hidden': 'Gemeldet und ausgeblendet',
    'editorial.photos.stillShown': 'Gemeldet, noch zu sehen',
    'editorial.photo.of': 'Foto zu „{title}“',
    'editorial.photo.ofUnknown': 'Foto zu einer Geschichte',
    'editorial.photo.report.hidden': 'Dieses Foto ist gerade ausgeblendet',
    'editorial.photo.report.published': 'Dieses Foto wurde gemeldet',
    'editorial.photo.report.label': 'Was gemeldet wurde',
    'editorial.photo.report.before':
        'Nach einer Meldung durfte es schon einmal bleiben.',
    'editorial.photo.report.depictsMe': 'Ich bin auf dem Bild',
    'editorial.photo.report.myPhoto': 'Das ist mein Foto',
    'editorial.photo.restore': 'Wieder zeigen',
    'editorial.photo.keep': 'Stehen lassen',
    'editorial.photo.remove': 'Entfernen',
    'editorial.photo.held.with':
        '„{title}“ kommt gleich mit Foto auf die Karte.',
    'editorial.photo.held.without':
        '„{title}“ kommt gleich ohne das Foto auf die Karte.',
    'editorial.photo.held.approve': 'Das Foto ist gleich zu sehen.',
    'editorial.photo.held.reject': 'Das Foto wird gleich abgelehnt.',
    'editorial.photo.held.restore': 'Die Meldung zum Foto ist gleich erledigt.',
    'editorial.photo.held.remove': 'Das Foto wird gleich entfernt.',
    'editorial.photo.held.failed':
        'Deine Entscheidung zum Foto ist nicht angekommen. Sie liegt noch hier.',
    'editorial.photo.held.gone':
        'Beim Foto war jemand schneller, oder es wurde entfernt.',
    'editorial.photo.state.approve.held': 'Ist gleich zu sehen',
    'editorial.photo.state.approve.done': 'Freigegeben',
    'editorial.photo.state.reject.held': 'Wird gleich abgelehnt',
    'editorial.photo.state.reject.done': 'Abgelehnt',
    'editorial.photo.state.restore.held': 'Meldung ist gleich erledigt',
    'editorial.photo.state.restore.done': 'Meldung erledigt, das Foto bleibt',
    'editorial.photo.state.remove.held': 'Wird gleich entfernt',
    'editorial.photo.state.remove.done': 'Entfernt',
    'editorial.photo.failure.gone':
        'Darüber war schon entschieden. Von dir ist nichts angekommen.',
    'editorial.photo.failure.refused':
        'Der Server nimmt es so nicht an. Öffne das Foto und sieh noch einmal darüber.',
    'editorial.photo.now.published': 'Das Foto ist freigegeben.',
    'editorial.photo.now.hidden': 'Das Foto ist ausgeblendet.',
    'editorial.photo.now.rejected': 'Das Foto ist abgelehnt.',
    'editorial.photo.now.removed': 'Das Foto wurde entfernt.',
    // „Entdecken“ auf der Karte (E20, E22), hinter dem Schalter `discover`.
    // Wortlaut vorläufig.
    'tab.discover': 'Entdecken',
    'discover.city.choose': 'Stadt wählen',
    'discover.city.aria': '{city}. Andere Stadt wählen',
    'discover.shuffle': 'Neu mischen',
    // P173: Vorlesetexte am Blatt über der Karte.
    'discover.sheet.larger': 'Entdecken größer machen',
    'discover.sheet.smaller': 'Entdecken kleiner machen',
    'tab.map.sheetHint': 'Zeigt Entdecken halb geöffnet',
    'discover.kind.guessQuestion': 'Rate mal',
    'discover.kind.tour': 'Stadttour',
    'discover.kind.theme': 'Thema',
    'discover.kind.otherCity': 'Andere Stadt',
    'discover.stage.position': 'Karte {n} von {total}',
    'discover.news.rallyInvite': 'Einladung zur Rallye',
    'discover.news.yesterday': 'Dein Tag gestern',
    'discover.news.newContent': 'Neu für dich',
    'discover.news.thenAndNow': 'Damals und heute in der Nähe',
    'discover.news.medal': 'Medaille fast geschafft',
    'discover.row.resume': 'Weiter',
    'discover.row.themes': 'Themen',
    'discover.row.districts': 'Viertel',
    'discover.row.tours': 'Touren',
    'discover.row.reading': 'Zum Reinlesen',
    'discover.row.games': 'Rätsel und Spiele',
    'discover.row.cities': 'Städte',
    'discover.length.all': 'Alle',
    'discover.length.short': 'Bis 1 Std.',
    'discover.length.medium': '1 bis 2 Std.',
    'discover.length.long': 'Über 2 Std.',
    'discover.minutes': '{n} Min.',
    'discover.stories.one': '{n} Geschichte',
    'discover.stories.other': '{n} Geschichten',
    'discover.empty': 'Hier gibt es noch nichts zu entdecken.',
    'discover.failed': 'Die Seite ließ sich nicht laden.',
    'discover.retry': 'Noch einmal versuchen',
    'discover.kind.district': 'Viertel',
    'discover.kind.story': 'Geschichte',
    'discover.kind.city': 'Stadt',
    'discover.door.title': 'Weiterstöbern',
    'discover.door.body': 'Geschichten und Rätsel aus allen Städten',
    'discover.next': 'Weiter',
    'discover.detail.gone': 'Diese Seite gibt es nicht mehr.',
    'discover.tour.duration': 'Dauer',
    'discover.tour.length': 'Länge',
    'discover.tour.stops': 'Halte',
    'discover.tour.from': 'Start: {place}',
    'discover.tour.to': 'Ende: {place}',
    'discover.tour.onSpot': 'Jede Geschichte geht am Ort auf.',
    'discover.topic.tours': 'Touren zum Thema',
    'discover.district.tours': 'Touren im Viertel',
    'discover.topic.stories': 'Geschichten',
    'discover.sample.question.oldTown': 'Was liegt rund um den Marienplatz?',
    'discover.sample.question.river': 'Wohin führt dich die Isar?',
    'discover.sample.question.evening': 'Wie sieht die Stadt am Abend aus?',
    'discover.sample.question.gates': 'Was verbindet die drei Tore?',
    'discover.sample.question.gardens': 'Wie weit kommst du im Grünen?',
    'discover.sample.question.long': 'Was passt in einen Nachmittag?',
    'discover.sample.question.beer': 'Wo begegnet dir das Bier?',
    'discover.sample.question.history': 'Wo fing alles an?',
    'discover.sample.question.water': 'Wo fließt Wasser durch die Stadt?',
    'discover.sample.question.haidhausen': 'Was steckt in Haidhausen?',
    'discover.sample.question.schwabing': 'Was steckt in Schwabing?',
    'discover.sample.question.giesing': 'Was steckt in Giesing?',
    // Beispielinhalt, bis es die Tabellen gibt. Nur Titel.
    'discover.sample.history': 'Wie München entstand',
    'discover.sample.beer': 'Bier in München',
    'discover.sample.water': 'Wasser in der Stadt',
    'discover.sample.quiz': 'Ein Blick auf den Odeonsplatz',
    'discover.sample.rally': 'Samstagsrunde',
    'discover.sample.tour.oldTown': 'Rund um die Altstadt',
    'discover.sample.tour.river': 'Entlang der Isar',
    'discover.sample.tour.evening': 'Abends durch die Stadt',
    'discover.sample.tour.gates': 'Von Tor zu Tor',
    'discover.sample.tour.gardens': 'Durch die Gärten',
    'discover.sample.tour.long': 'Ein langer Nachmittag',
    'discover.sample.read.gates': 'Die alten Stadttore',
    'discover.sample.read.bridges': 'Brücken über die Isar',
    'discover.sample.read.markets': 'Märkte in der Stadt',
    'discover.sample.game.hunt': 'Schnitzeljagd',
    'discover.sample.game.pictures': 'Bilderrätsel',
  },
  AppLanguage.en: <String, String>{
    'auth.divider.or': 'or',
    'auth.resetLink.invalid':
        'This link has expired or was already used. Enter your email and tap “Forgot?” to get a new one.',
    'auth.resetLink.otherDevice':
        'Open the link on the phone where you requested it, or enter your email here and tap “Forgot?”.',
    'auth.resetLink.invalidSignedIn':
        'That password link no longer works. You’re still signed in. To get a '
        'new one, tap “Forgot?” when you sign in.',
    'auth.resetLink.otherDeviceSignedIn':
        'Open the password link on the phone where you requested it. You’re '
        'still signed in here.',
    'auth.pw.tooLong':
        'That password is too long. The limit is 72 characters, and accented '
        'letters and emoji count as more than one.',
    'auth.newPw.doneTitle': 'Your new password is set',
    'auth.newPw.doneBody':
        'Use it to sign in from now on. You’re already signed in on this phone.',
    'login.sessionEnded':
        'Please sign in again. Anything you’ve started on this phone will be there once you do.',
    'login.confirmResend': 'Send the email again',
    'login.confirmResendWait': 'Send again in {n} s',
    'login.confirmResent':
        'If your account isn’t confirmed yet, a new email is on its way to {email}. Check your spam folder too.',
    'login.confirmResendRateLimit':
        'We can’t send another email right now. Wait a few minutes, then try again.',
    'login.confirmResendNetwork':
        'The server didn’t answer. Are you online? If so, try again.',
    'collect.offlineHint':
        'Without a connection, this goes into your travel book but doesn’t earn any coins.',
    'fact.collectPlain': 'Collect story',
    'standing.unknownAria': '{what}: not known yet',
    'standing.stale':
        'Couldn’t refresh just now. These are your numbers from last time.',
    'failed.offline': 'Are you online?',
    'failed.ourSide': 'That’s on our side, not your connection.',
    'standing.unknown': 'We couldn’t load your numbers.',
    'map.coinsUnknownAria': 'Coins: not known yet. Tap for an explanation',
    'map.levelUnknownAria': 'Level not known yet',
    'map.coinsWithAccount':
        'You earn coins for every story you collect on the spot with your account, and for solving puzzles. Spend them in the shop in your profile. Coins are play money, not real money.',
    'map.coinsGuest':
        'You only earn coins with an account. Anything you collect before that moves over with you, but it won’t earn any coins. Coins are play money, not real money.',
    'level.guestNote':
        'Your level only goes up when you collect with an account.',
    'map.levelPop.unknown':
        'Your level hasn’t loaded yet. The app needs to be online for a moment.',
    'kiosk.balanceUnknown': 'We can’t tell how many coins you have right now.',
    'kiosk.coinLine.one': 'You have {n} coin.',
    'kiosk.coinLine.other': 'You have {n} coins.',
    'kiosk.coinAria.one': 'Balance: {n} coin',
    'kiosk.coinAria.other': 'Balance: {n} coins',
    'kiosk.missingOne': 'You need 1 more coin. Collect one more story.',
    'profil.guestBenefits':
        'You need a free account for the leaderboard, medals, coins and writing your own stories. Everything you’ve collected moves over with you.',
    'profil.nextLevel': 'Next level: {name}',
    'cat.unknown': 'Other',
    'app.broken.title': 'Something went wrong here',
    'app.broken.body':
        "This is the app's fault, not yours. Everything you collected is still saved. If this page keeps coming back, close the app and open it again.",
    'app.broken.restart':
        "This is the app's fault, not yours. Close it and open it again.",
    'app.broken.toMap': 'To the map',
    'app.broken.part': "This part can't be shown right now.",
    'audio.help.on': 'Audio guide on.',
    'audio.help.off':
        'The audio guide is off right now. This is how it works once you turn it on.',
    'audio.help.how':
        'When you get close to a landmark, you will hear a tone and its name. Open the story and I will read it to you. You can pause or stop me at the bottom of the screen. Enjoy exploring.',
    'audio.player.again': 'Start again',
    'daily.intro.countOne': 'One story waiting in {city}',
    'audio.player.next': 'Next story',
    'audio.player.noVoice':
        "Reading aloud isn't working right now. Your phone may not have a voice for this language.",
    'audio.voice.numbered': 'Voice {n}',
    'audio.voice.online': 'online only',
    'audio.voice.accent.AT': 'Austrian',
    'audio.voice.accent.CH': 'Swiss',
    'audio.voice.accent.GB': 'British',
    'audio.voice.accent.US': 'American',
    'audio.voice.accent.AU': 'Australian',
    'audio.voice.accent.IN': 'Indian',
    'audio.beacon.near': "{titel}, {distance} metres, at {clock} o'clock.",
    'audio.dialog.bodyTrue':
        'Have the stories read to you instead of looking at the screen. It’s also designed for blind and partially sighted people. When you get close to a landmark, you’ll hear a tone and its name. Open the story and the app reads it to you.\n\nTip for blind users: turn on your phone’s screen reader too (VoiceOver on iPhone, TalkBack on Android).\n\nYou can turn this mode off in your profile at any time.',
    'challenge.hero.descSolo':
        'Crack the clues, solve puzzles on the spot and collect stories as you go.',
    'tour.hunt.title': 'Scavenger hunt',
    'tour.hunt.body':
        'Tap “{tabHunt}” at the bottom to start a scavenger hunt through the city.',
    'map.gps.approximate':
        'To collect stories, FACT needs your precise location. Tap here to allow it.',
    'map.gps.serviceOff':
        'Location is switched off on your phone. Tap here to turn it on.',
    'map.locPrime.short':
        'FACT shows you stories nearby and checks that you’re there when you collect one. For that, the app needs your location.',
    'map.locPrime.detailsLink': 'What happens with your location',
    'map.locPrime.details':
        'To show you what happened right where you are standing, FACT needs your location. FACT only receives it when you do something that needs it.\n\nWhen you collect a story, we use it to check that you are really there.\n\nWhile you have FACT show you the way to a story, it goes through our server to openrouteservice, a service that works out the walking route. When you plan a tour, its starting point goes there too.\n\nA story you submit yourself is saved with its place. That is your location unless you pick a different spot on the map.',
    'tour.journal.body':
        'Your travel book keeps every story you\'ve collected.',
    'challenge.hotspot.noCityHere':
        'FACT isn\'t here yet. Move the map to one of our cities and start there.',
    'ranking.points.one': '{n} point',
    'ranking.points.other': '{n} points',
    'ranking.pointsNote':
        'Every story you collect earns {n} points. Puzzles don’t earn any.',
    'ranking.weekNote': 'Every Monday the weekly list starts again from zero.',
    'ranking.failed': "We can't load the leaderboard right now.",
    'ranking.cardGone': 'This person is no longer on the leaderboard.',
    'ranking.showMe': 'Show me on the leaderboard',
    'profil.deleteLosses':
        "You'll also lose your collection, saved stories, coins, level, medals and puzzle answers, along with any stories that aren't published yet.",
    'profil.deleteKept':
        'Stories of yours that are already published stay in the app, with nothing pointing to you. If you want them gone too, say so in your email.',
    'profil.deleteStories': 'Remove my published stories too',
    'profil.deleteStoriesKept':
        'Otherwise they stay in the app, with nothing pointing to you.',
    'profil.deleteStoriesGone':
        'Nobody will be able to read them any more, not even people who collected them. They keep the coins they earned.',
    'profil.deletePassword':
        'Last step: enter your password, so nobody else can delete your account.',
    'profil.deletePasswordLabel': 'Password',
    'profil.deleteWrongPassword': "That password isn't right.",
    'profil.deleteForgot': 'Forgot your password?',
    'profil.deleteForgotSent':
        "We've sent you an email. Open the link in it on this device and choose a new password. Then you can delete your account here.",
    'profil.deleteLeftoversBody':
        "We couldn't remove everything from this device. We'll finish that the next time you open the app.",
    'login.errAccountClosed':
        "This account is being deleted. Once that's done, usually within an hour, you can sign up again with the same address.",
    'profil.deleteUnderstood': 'I know that nobody can bring my account back.',
    'profil.deleteRunning': 'Deleting your account…',
    'profil.deleteDoneTitle': 'Your account is deleted',
    'profil.deleteDoneBody':
        'Nothing from it is left on this device either. You can keep using FACT as a guest.',
    'profil.deleteClosedTitle': 'Your account is closed',
    'profil.deleteClosedBody':
        "Nobody can use it any more, and nothing from it is left on this device. We're deleting the rest on our server, usually within an hour and within one month at the latest. There's nothing left for you to do. You can keep using FACT as a guest.",
    'profil.deleteStillThereTitle': 'Your account is still there',
    'profil.deleteOffline':
        'No connection, so nothing was deleted. Try again once you are online.',
    'profil.deleteHasRole':
        'You still have editor rights. Ask the team to remove them first, then you can delete your account here.',
    'profil.deleteUnknownTitle': 'Not sure yet',
    'profil.deleteUnknownBody':
        'We got no answer from the server. Your account may already be deleted, or it may not. We ask again in a minute, and after that whenever you open the app while online. You can also try again right away.',
    'map.cities.titleUnknown': 'Our cities',
    'map.cityOrb.aria': '{city}, {stories}. Tap to go there',
    'map.cities.empty': 'No city is live yet. Check back soon.',
    'map.cities.failed': "We can't load the cities right now.",
    'map.balloon.label': 'Story: {category}, {distance}, {state}',
    'map.balloon.collected': 'already collected',
    'map.balloon.open': 'not collected yet',
    'map.stories.failed':
        "We can't load the stories right now. They'll appear on their own once it works again.",
    // Siehe den deutschen Eintrag `map.teaser.gpsTooInaccurate`.
    'map.teaser.gpsTooInaccurate':
        'GPS isn’t precise enough yet. Wait a moment or step out into the open.',
    'map.teaser.collected':
        'Already collected. Once you’re there, you can open the story again.',
    'map.way.onFoot': '{distance} on foot',
    'map.way.beeline': '{distance} as the crow flies',
    // Siehe den deutschen Eintrag `username.hintOnce`.
    'username.hintOnce':
        'Shown on the leaderboard, 3 to 24 characters. It can’t be changed later.',
    'username.problem.space':
        'You can’t use a space here, but an underscore is fine.',
    'username.problem.characters':
        'Only a to z, digits and the underscore are allowed.',
    'username.problem.short': 'At least 3 characters.',
    'signup.errUsernameMissing': 'Please enter a username.',
    'signup.cityMissing':
        'That city isn’t included yet. So far, FACT is in {cities}. You can also leave this empty.',
    'signup.cityMissingMany':
        'That city isn’t included yet. So far, FACT is in {n} cities. You can also leave this empty.',
    'signup.errUsernameChecking':
        'We’re still checking that username. Please try again in a moment.',
    'signup.errUsername':
        'That username doesn’t work yet. You’ll find the reason next to the '
        'field.',
    'fact.head.viewOver': 'View over {city}',
    'fact.head.photoOf': 'Photo of {city}',
    'fact.head.pictureLabel': 'Picture: {what}',
    'fact.head.photoBy': 'Photo by {name}',
    'fact.head.communityPhoto': 'Photo from the community',
    'puzzle.section.title': 'Puzzles for this place',
    'puzzle.signInHint':
        'With an account you can solve puzzles and earn coins.',
    'puzzle.checking': 'Checking…',
    'puzzle.wrongFinal': 'Sorry, that’s not it.',
    'puzzle.lockedToday': 'You can try again from {time} today.',
    'puzzle.lockedTomorrow': 'You can try again from {time} tomorrow.',
    'puzzle.lockedUnknown':
        'You’ve used up your tries. You can guess again tomorrow.',
    'puzzle.alreadySolved':
        'You’ve already solved this one. It only earns coins once.',
    'puzzle.outdated':
        'This puzzle has just been updated. Here’s the new version. Your last try doesn’t count.',
    'puzzle.gone': 'This puzzle isn’t available right now.',
    'puzzle.picture.loading': 'Loading the picture',
    'puzzle.picture.failed':
        'The picture won’t load right now. You can answer once it’s here.',
    'puzzle.picture.needsSight':
        'You need to be able to see the picture to solve this puzzle.',
    'puzzle.type.spot': 'Find the spot',
    'puzzle.spot.howTo': 'Tap the spot. Use two fingers to zoom in.',
    'puzzle.spot.confirm': 'It’s here',
    'puzzle.spot.useList': 'Choose from a list instead',
    'puzzle.spot.usePicture': 'Tap the picture instead',
    'puzzle.spot.listOnce':
        'You get one try with the list and two with the picture.',
    'puzzle.spot.listLater':
        'You’ve already tapped the picture. The list comes back after 24 '
        'hours.',
    'puzzle.spot.usePictureAgain':
        'You’ve already tapped the picture, maybe on another device, so your '
        'choice from the list doesn’t count. Tap the spot.',
    'puzzle.spot.useListAgain':
        'You’ve already chosen from the list, maybe on another device, so your '
        'tap doesn’t count. Choose from the list.',
    'puzzle.spot.found': 'The spot is outlined.',
    'puzzle.unreadable':
        'We can’t make sense of that. If the question asks for a number, '
        'type it in digits. This try doesn’t count.',
    'puzzle.noReply':
        'No reply from the server. We’ve kept what you entered. Tap “{button}” again. Nothing is counted twice.',
    'puzzle.loadFailed': 'The puzzles couldn’t be loaded.',
    'puzzle.notInLanguage': 'This puzzle isn’t available in English yet.',
    'puzzle.hint.ask': 'Show a hint',
    'puzzle.hint.next': 'Show another hint',
    'puzzle.hint.lowersReward': 'Each hint lowers your reward by {n} coins.',
    'puzzle.hint.fullReward': 'Without a hint, the puzzle earns you {n} coins.',
    'puzzle.oneTryLeft': 'You have one more try.',
    'puzzle.hint.buy': 'Show a hint for {price}',
    'puzzle.hint.none': 'There’s no hint for this puzzle.',
    'puzzle.hint.priceChanged':
        'The price has just changed. You haven’t paid anything.',
    'puzzle.hint.tooExpensive': 'You don’t have enough coins for that yet.',
    'hunt.story.read': 'Read the story',
    'hunt.story.afterPuzzle':
        'This place is part of your hunt. You can read its story after the puzzle.',
    'hunt.result.openStory': 'Tap a place to read its story.',
    'hunt.station.total.one': 'At this stop: +1 coin',
    'hunt.station.total.other': 'At this stop: +{n} coins',
    'hunt.station.factHere': 'This stop’s story is still here to collect.',
    'hunt.result.missedOnly.one': '1 missed',
    'hunt.result.missedOnly.other': '{n} missed',

    'fact.saveFailed':
        'Saving didn’t work. Check your connection and try again.',
    'fact.unsaveFailed':
        'This story is still saved. Check your connection and try again.',
    'fact.saveGone': 'This story no longer exists.',
    'fact.shareText': 'FACT · {title}',
    'fact.archivedNote':
        'Archived. This story is no longer on the map, but it stays in your '
        'travel book.',
    'fact.loadFailed': 'This story couldn’t be loaded.',
    'library.loadFailed': 'Your stories couldn’t be loaded.',
    'daily.loadFailed': 'The stories couldn’t be loaded.',
    'daily.stats.cityOne': 'city explored',
    'daily.sendFailed': 'Your answer hasn’t arrived yet.',
    'daily.gone': 'The last story is no longer available. Here’s the next one.',
    'daily.none': 'There’s no story yet. The first one is on its way.',
    'hunt.stopsUpTo.one': 'up to 1 stop',
    'hunt.stopsUpTo.other': 'up to {n} stops',
    'hunt.toStation': 'On to stop {n}',
    'hunt.pill.nearStop': 'Almost there. Walk a little closer.',
    'hunt.spot.nearestStory': 'Nearest story {d} away',
    'hunt.farStart.title': 'The first stop is about {n} minutes away',
    'hunt.farStart.text':
        'That’s the walk from your starting point, on top of your {m} minutes.',
    'hunt.farStart.go': 'Start anyway',
    'hunt.farStart.other': 'Choose another starting point',
    'challenge.step.both': 'Set up your hunt',
    'hunt.gen.noneInLanguage':
        'There are no matching puzzles in English here yet.',
    'hunt.gen.allDone':
        'There are no puzzles left for you here right now. You’ve either solved them or need to wait until tomorrow.',
    'hunt.gen.progressUnknown':
        'We couldn’t check which puzzles you’ve already solved. Some may look familiar.',
    'challenge.genre.noMatch':
        'There are no puzzles for your topics here yet. Pick other topics or none at all.',

    'challenge.hotspot.empty':
        'There are no starting points for this city yet.',
    'challenge.huntPause.difficulty.leicht': 'easy',
    'challenge.huntPause.difficulty.mittel': 'medium',
    'challenge.huntPause.difficulty.schwer': 'hard',
    'wallet.shelfVolumeLabel': 'Open {city}, {collected} of {total}',
    'medal.name.collector': 'Story Collector',
    'medal.name.globetrotter': 'Globetrotter',
    'medal.name.riddler': 'Puzzle Fox',
    'medal.name.walker': 'Walker',
    'medal.name.teamplayer': 'Team Player',
    'medal.name.earlybird': 'Early Bird',
    'medal.name.nightowl': 'Night Owl',
    'medal.unit.collector.one': 'story',
    'medal.unit.collector.other': 'stories',
    'medal.unit.globetrotter.one': 'city with 10+ stories',
    'medal.unit.globetrotter.other': 'cities with 10+ stories',
    'medal.unit.riddler.one': 'puzzle without big hints',
    'medal.unit.riddler.other': 'puzzles without big hints',
    'medal.unit.walker.one': 'km with FACT',
    'medal.unit.walker.other': 'km with FACT',
    'medal.unit.teamplayer.one': 'group round',
    'medal.unit.teamplayer.other': 'group rounds',
    'medal.unit.earlybird.one': 'story before 8 am',
    'medal.unit.earlybird.other': 'stories before 8 am',
    'medal.unit.nightowl.one': 'story after 10 pm',
    'medal.unit.nightowl.other': 'stories after 10 pm',
    'medal.tier.bronze': 'Bronze',
    'medal.tier.silver': 'Silver',
    'medal.tier.gold': 'Gold',
    'medal.tier.platinum': 'Platinum',
    'medal.guest': 'You earn medals with an account.',
    'medal.collectorNote':
        'Only stories you collected with your account and while online count '
        'here. That’s why the number can be lower than in your book.',
    'medal.earlybirdNote':
        'What counts is the local time in the city where you collect: from '
        'midnight to 8 am.',
    'medal.nightowlNote':
        'What counts is the local time in the city where you collect: from '
        '10 pm to midnight.',
    'medal.loadFailed': 'Your medals couldn’t be loaded.',
    'showcase.saveFailed': 'Your showcase couldn’t be saved.',
    'creator.guest.title': 'Do you know a story?',
    'creator.guest.body':
        'Tell us what happened at a place. All you need is a free account.',
    'creator.guest.signIn': 'Sign in or create an account',
    'creator.hint.title': 'I know a story about this place',
    'creator.hint.body': 'Do you know the story behind a place? Write it down.',
    'creator.hint.draftTitle': 'Not sent yet',
    'creator.hint.draft':
        'Your story “{title}” is waiting for you. Finish it whenever you like.',
    'creator.hint.draftUntitled':
        'The story you started is waiting for you. Finish it whenever you like.',
    'creator.tooShort':
        'Your story is still too short to send. Tell us a little more.',
    'creator.limitReached':
        'You’ve already sent a lot of stories today. This one stays saved '
        'here, so send it tomorrow.',
    'creator.submitFailed':
        'Sending didn’t work. Your draft is saved, so just try again in a '
        'moment.',
    'creator.tooLong':
        'Your text is too long to send. Please shorten it a little.',
    'creator.where.question': 'Where did it happen?',
    'creator.where.search': 'Search address or place',
    'creator.where.searchShort': 'Search',
    'creator.where.address': 'Search for an address',
    'creator.where.clear': 'Clear search',
    'creator.where.searching': 'One moment…',
    'creator.where.found.one': '{n} suggestion',
    'creator.where.found.other': '{n} suggestions',
    'creator.where.noNumber':
        'The map doesn’t know number {number}. Move the balloon to the right '
        'house.',
    'creator.where.nothing':
        'We can’t find that. Try it without a house number, or look for the '
        'place on the map.',
    'creator.where.offline':
        'We can’t search without a connection. You can still move the map.',
    'creator.where.unavailable':
        'Search isn’t available right now. Move the map or tap the spot.',
    'creator.where.credit':
        'What you type here goes to the search service Photon by komoot. Map '
        'data: OpenStreetMap.',
    'creator.where.creditOrs':
        'What you type here goes through our server to the search service '
        'openrouteservice. © openrouteservice by HeiGIT, data from '
        'OpenStreetMap.',
    'creator.where.near': 'Near {place}',
    'creator.where.here': 'Right here',
    'creator.where.adjust':
        'Is the balloon a bit off? Move the map or tap the spot.',
    'creator.where.map':
        'Map. The balloon in the middle marks the place. Use the actions to '
        'move the map.',
    'creator.place.change': 'Change place',
    'creator.place.tooFar':
        'Find the area, then zoom in so the place is exact.',
    'creator.place.closer': 'Zoom in closer',
    'creator.place.confirm': 'Use this place',
    'creator.place.ownMissing':
        'We can’t find your location right now. Look for the place on the map.',
    'creator.place.north': '{distance} north',
    'creator.place.east': '{distance} east',
    'creator.place.south': '{distance} south',
    'creator.place.west': '{distance} west',
    'creator.place.zoomIn': 'Zoom in',
    'creator.place.zoomOut': 'Zoom out',
    'creator.place.outside':
        'This place isn’t in a FACT city yet. You can still send us your story and our editors will decide.',
    'creator.place.public':
        'Once it’s approved, everyone can see this place on the map.',
    'creator.write.what': 'What happened here?',
    'creator.write.who': 'Who was there?',
    'creator.write.today': 'What can you still see of it today?',
    'creator.write.placeholder': 'Write it the way you would tell it.',
    'creator.write.start': 'A few honest sentences are enough.',
    'creator.write.missing': 'Another sentence or two and you’re set.',
    'creator.write.care':
        'Please leave out phone numbers and private addresses, and don’t show '
        'anyone up.',
    'creator.write.next': 'Next',
    'creator.name.question': 'What’s your story called?',
    'creator.name.placeholder': 'e.g. The Piano in the Yard',
    'creator.name.source': 'How do you know?',
    'creator.name.optional': 'If you like.',
    'creator.name.sourcePlaceholder':
        'I was there, Grandma told me, I read it in a book',
    'creator.name.sourceShown':
        'Your answer will appear with the story as its source.',
    'creator.name.language': 'What language is it written in?',
    'creator.name.balloon': 'Which balloon fits?',
    'creator.name.balloonOpen': 'Leave it open and our editors will choose.',
    'creator.name.missing': 'It still needs a title.',
    'creator.name.look': 'Take a look',
    'creator.look.openCategory': 'Our editors will choose the category.',
    'creator.look.editors':
        'Our editors read your story before it appears. They polish the wording, but never change what it says.',
    'creator.look.send': 'Send it',
    'creator.sent.tag': 'Under review',
    'creator.sent.title': 'Your story is on its way.',
    'creator.sent.body':
        'Our editors will read it next. Then it goes on the map, or it comes '
        'back to you with a note. You’ll find the outcome in your travel book '
        'under “My stories”. We won’t send you a message.',
    'creator.sent.earlier':
        'Your first attempt did go through, and our editors have approved it '
        'since, in the earlier version. The changes you made after that are not '
        'included.',
    'creator.sent.earlierTitle': 'Your story is already published.',
    'creator.sent.earlierNamed':
        'Your name is on it. You can turn that off under “My stories”.',
    'creator.sent.earlierUnnamed':
        'Your name is not on it. You can turn that on under “My stories”.',
    'creator.sent.earlierText':
        'Your edited text is still here. If you want to keep it, copy it now. '
        'It will be gone after this.',
    'creator.sent.copy': 'Copy my text',
    'creator.sent.copied': 'Text copied',
    'creator.sent.done': 'Done',
    'creator.returned.title': 'Your story came back',
    'creator.returned.body':
        'Your first attempt did go through, and our editors have read that '
        'earlier version. Your text is still here, just as you last wrote it. '
        'Have another look at it, then send it.',
    'creator.write.note': 'Note from our editors',
    'creator.map.center': 'Write a story about the middle of the map',
    'creator.entry.title': 'You’re already writing a story.',
    'creator.entry.body':
        '“{title}” hasn’t been sent yet. If you start a new one, its text is '
        'gone.',
    'creator.entry.untitled':
        'It hasn’t been sent yet. If you start a new one, its text is gone.',
    'creator.entry.keep': 'Keep writing',
    'creator.entry.replace': 'Discard it and start fresh',
    'creator.entry.revise': 'Discard it and revise the other one',
    'creator.story.failedTitle': 'That didn’t work.',
    'creator.story.failed': 'The story couldn’t be loaded. Are you online?',
    'creator.story.note': 'What our editors say',
    'creator.story.revise': 'Revise',
    'creator.entry.continue': 'Discard it and continue the other one',
    'creator.story.newer': 'See the newer version',
    'creator.story.newerTitle': 'You’ve already revised this one.',
    'creator.story.newerBody':
        'You’ll find the newer version under “My stories” in your travel book.',
    'creator.story.remove': 'Delete',
    'creator.story.removeTitle': 'Delete this story?',
    'creator.story.removeBody':
        'You haven’t sent it yet. Once it’s deleted, the text is gone.',
    'creator.state.revised': 'You already have a newer version of this one.',
    'creator.superseded':
        'There’s already a newer version of this story. You’ll find it under '
        '“My stories” in your travel book. What you wrote here stays saved.',
    'creator.state.draft': 'It’s saved, but our editors don’t have it yet.',
    'creator.state.submitted':
        'Our editors are reading it. Until then, only you can see it.',
    'creator.state.approved':
        'It’s on the map. Our editors may have changed a word here or there.',
    'creator.state.rejected':
        'Something isn’t quite right yet. Revise it and send it again.',
    'creator.state.withdrawn': 'It’s no longer being reviewed.',
    'creator.state.live': 'This is how it appears on the map.',
    'creator.state.edited':
        'This is how it appears on the map. Our editors changed the wording a '
        'little.',
    'creator.state.takenDown':
        'Our editors took it down. Anyone who had already collected it can '
        'still read it.',
    'creator.byline.label': 'Show my name',
    'creator.byline.off': 'No name',
    'creator.byline.onUnnamed': 'With your username',
    'creator.byline.before':
        'When this is on, everyone who opens your story sees your username. '
        'Once it’s published, you can change this at any time.',
    'creator.byline.after':
        'When this is on, everyone who opens your story sees your username. '
        'You can change this at any time.',
    'creator.byline.block':
        'If someone blocks you on this story, your stories without a name '
        'disappear for them too. That can tell them who wrote those.',
    'creator.byline.blocked':
        'Your username is no longer allowed, so it isn’t shown here.',
    'creator.byline.unsure': 'This may not have gone through yet.',
    'creator.byline.refused': 'That didn’t work. Nothing has changed.',
    'creator.coins.one':
        '{n} coin when one of our editors approves your story. You don’t get '
        'any for approving your own.',
    'creator.coins.other':
        '{n} coins when one of our editors approves your story. You don’t get '
        'any for approving your own.',
    'creator.photo.title': 'Add a photo?',
    'creator.photo.optional':
        'If you have one of the place. It works just as well without.',
    'creator.photo.yours': 'Your photo',
    'creator.photo.editors':
        'Our editors look at it together with your story. FACT doesn’t send '
        'where you took it along with the photo.',
    'creator.photo.earlier':
        'The photo from your last draft isn’t included here. Pick it again, '
        'or the story goes out without one.',
    'creator.photo.camera': 'Camera',
    'creator.photo.library': 'From your photos',
    'creator.photo.other': 'Different photo',
    'creator.photo.remove': 'Remove photo',
    'creator.photo.settings': 'Settings',
    'creator.photo.cropTitle': 'What should people see?',
    'creator.photo.frame': 'The part of your photo that will show',
    'creator.photo.turn': 'Rotate',
    'creator.photo.left': 'Move frame left',
    'creator.photo.right': 'Move frame right',
    'creator.photo.up': 'Move frame up',
    'creator.photo.down': 'Move frame down',
    'creator.photo.zoomed': 'Zoom {n} percent',
    'creator.photo.turned': 'Photo rotated a quarter turn to the right',
    'creator.photo.moved.left': 'Frame moved left',
    'creator.photo.moved.right': 'Frame moved right',
    'creator.photo.moved.up': 'Frame moved up',
    'creator.photo.moved.down': 'Frame moved down',
    'creator.photo.mine':
        'I took this photo myself, and you can show it in FACT.',
    'creator.photo.mineMissing':
        'We need the tick for that. You can also go on without a photo.',
    'creator.photo.people':
        'Can you recognize people or read a license plate? Better pick '
        'a different one.',
    'creator.photo.keep': 'Use this photo',
    'creator.photo.busy': 'Getting your photo ready…',
    'creator.photo.without': 'Go on without a photo',
    'creator.photo.keepOld': 'Keep the old photo',
    'creator.photo.trouble.title': 'The photo wasn’t added',
    'creator.photo.trouble.camera': 'The camera isn’t available',
    'creator.photo.trouble.denied':
        'FACT isn’t allowed to use the camera on this phone. You can still use '
        'a photo you already have.',
    'creator.photo.trouble.deniedForever':
        'The camera is turned off for FACT. You can turn it on in Settings, or '
        'use a photo you already have.',
    'creator.photo.trouble.noCamera':
        'We can’t find a camera here. Use a photo you already have.',
    'creator.photo.trouble.unreadable':
        'This file won’t open as a picture. Please pick a different photo.',
    'creator.photo.trouble.tooSmall':
        'This picture is too small and would look blurry. The short side needs '
        'at least 600 pixels.',
    'creator.photo.trouble.tooLarge':
        'This picture is too big for the app. Please pick a smaller one.',
    'creator.photo.trouble.notSaved':
        'There was no room on the phone for the photo. Your text is saved. '
        'Free up some space, or go on without a photo.',
    'creator.photo.send.title': 'It’s the photo',
    'creator.photo.send.refused':
        'We couldn’t accept this photo. Your story is still here and hasn’t '
        'been sent.',
    'creator.photo.send.limit':
        'You’ve already sent a lot of photos today. You can send more '
        'tomorrow. Your story is still here and hasn’t been sent.',
    'creator.photo.send.missing':
        'The photo is no longer on this phone. Your story is still here and '
        'hasn’t been sent.',
    'creator.photo.send.off':
        'We’re not taking photos right now. Your story is still here and '
        'hasn’t been sent.',
    'creator.photo.send.offline':
        'Sending didn’t work. Your story and photo stay on this phone until '
        'you send them.',
    'creator.photo.sendWithout': 'Send without photo',
    'creator.photo.sendLater': 'Send later',
    'creator.photo.sendTomorrow': 'Send tomorrow',
    'creator.photo.state.reserved': 'Your photo didn’t arrive.',
    'creator.photo.state.uploaded': 'We’re checking your photo.',
    'creator.photo.state.approved': 'Your photo is approved.',
    'creator.photo.state.published': 'Your photo is live.',
    'creator.photo.state.hidden':
        'Your photo is hidden until our editors have looked at it.',
    'creator.photo.state.rejected': 'We didn’t use your photo.',
    'creator.photo.state.removed': 'Our editors removed your photo.',
    'creator.photo.state.replaced': 'We’re showing a different picture here.',
    'creator.photo.removeTitle': 'Remove this photo?',
    'creator.photo.removeBody':
        'Your story stays, only the photo goes. You can’t get it back.',
    'creator.photo.removeOpen':
        'Anyone who has the story open right now will still see it there until '
        'they close it.',
    'creator.photo.removing': 'Removing photo…',
    'creator.photo.removed': 'Your photo is gone. The story stays.',
    'creator.photo.removeFailed':
        'That didn’t work. Your photo is probably still there, so please try '
        'again.',
    'creator.photo.removeSending':
        'Your photo is being sent right now. Try again in a moment.',
    'creator.photo.removeAccount':
        'You’re no longer signed in to this account. Sign in and try again.',
    'creator.photo.reason.person': 'Someone can be recognized in it.',
    'creator.photo.reason.plate': 'A license plate can be read in it.',
    'creator.photo.reason.wrongPlace': 'It shows a different place.',
    'creator.photo.reason.notOwn': 'It doesn’t seem to be yours.',
    'creator.photo.reason.blurry': 'It’s blurry.',
    'creator.photo.reason.unsuitable': 'It doesn’t fit the story.',
    'fact.toldBy': 'Told by {name}',
    'wallet.myStoryDraft': 'Not sent',
    'wallet.myStoryRejected': 'Back to you',
    'wallet.myStoryWithdrawn': 'Withdrawn',
    'wallet.myStoryTakenDown': 'No longer on the map',
    'wallet.myStoriesFailed': 'Your stories couldn’t be loaded.',
    'kiosk.guestHint':
        'Buying needs an account. You can look at everything without one.',
    'kiosk.priceChanged':
        'The price has just changed and is now {n} coins. Nothing was '
        'charged.',
    'kiosk.buyUnreachable':
        'The purchase didn’t go through. Try again, you won’t pay twice.',
    'kiosk.buyRejected': 'That didn’t work. Nothing was charged.',
    'kiosk.retry': 'Try again',
    'kiosk.loadFailed': 'The shop couldn’t be loaded.',
    'kiosk.equipFailed': 'Your choice couldn’t be saved.',
    'kiosk.cityFrom': 'From {n} stories in {city}',
    'kiosk.item.shirt_navy': 'Navy T-shirt',
    'kiosk.item.shirt_forest': 'Forest T-shirt',
    'kiosk.item.shirt_sun': 'Sunshine T-shirt',
    'kiosk.item.shirt_berry': 'Berry T-shirt',
    'kiosk.item.shirt_night': 'Midnight T-shirt',
    'kiosk.item.shirt_gold': 'Gold T-shirt',
    'kiosk.item.head_cap_blue': 'Blue cap',
    'kiosk.item.head_cap_green': 'Green cap',
    'kiosk.item.head_beanie': 'Beanie',
    'kiosk.item.head_sunhat': 'Sun hat',
    'kiosk.item.head_tracht': 'Bavarian hat',
    'kiosk.item.head_laurel': 'Laurel wreath',
    'kiosk.item.head_skipper': 'Skipper’s cap',
    'kiosk.item.head_tricorn': 'Tricorne',
    'kiosk.item.head_straw': 'Straw hat',
    'kiosk.item.eyes_sun': 'Sunglasses',
    'kiosk.item.back_pack': 'Backpack',
    'kiosk.item.neck_scarf_muc': 'Blue and white scarf',
    'kiosk.item.neck_scarf_rom': 'Red and gold scarf',
    'kiosk.item.sparkle_collect': 'Sparkle on collect',
    'kiosk.item.trail_dots': 'Footprint trail',
    'kiosk.item.trail_gold': 'Golden trail',
    'kiosk.item.cover_linen': 'Linen cover',
    'kiosk.item.cover_ink': 'Ink cover',
    'kiosk.item.cover_leather': 'Embossed leather cover',
    'kiosk.item.cover_gilded': 'Gilded edges',
    'kiosk.item.sticker_muc': 'Frauenkirche sticker',
    'kiosk.item.sticker_rom': 'Colosseum sticker',
    'kiosk.item.sticker_reg': 'Stone Bridge sticker',
    'kiosk.item.sticker_pas': 'Three Rivers sticker',
    'kiosk.item.sticker_pir': 'Salt pan sticker',
    'kiosk.item.sticker_goe': 'Goose Girl sticker',
    'kiosk.item.sticker_bol': 'Two Towers sticker',
    'kiosk.item.frame_simple': 'Sunset profile frame',
    'kiosk.item.frame_ocean': 'Ocean profile frame',
    'kiosk.item.title_flaneur': 'Flâneur',
    'kiosk.item.title_spurnase': 'Sleuth',
    'kiosk.item.title_chronist': 'City Chronicler',
    'kiosk.item.title_legende': 'Living Legend',
    'kiosk.item.sticker_wei': "Goethe's quill sticker",
    'kiosk.item.coat_explorer': "Explorer's coat",
    'collect.notice.clock':
        "No coins for this find, as your phone's clock seems to be off. Check date and time in Settings, ideally set to automatic.",
    'collect.notice.distance':
        'No coins for this find, as your location put you more than 50 metres away.',
    'collect.notice.location':
        "No coins for this find, as your location wasn't precise enough.",
    'collect.notice.fact':
        "No coins for this find, as this story isn't available right now.",
    'collect.notice.account':
        "No coins for this find, as you're no longer signed in. Sign in again so your finds count.",
    'collect.notice.network':
        "No coins for this find, as the app couldn't reach the server.",
    'collect.notice.unconfirmed':
        "Your find is saved, but the server didn't confirm it. You may not get coins for it.",
    'collect.notice.alreadyCollected':
        "You've collected this story before. You only get coins the first time.",
    'legal.privacyOpenFailed':
        "Couldn't open the privacy policy. You can find it at {address}.",
    'profil.deleteByMailTitle': 'Delete your account',
    'profil.deleteByMailBody':
        "You can't do this in the app right now. Try again later, or email us at {address}. We'll then check with you at the address you use to sign in to FACT. Once you confirm there, we'll delete your account within one month and let you know.",
    'profil.deleteByMailBtn': 'Write an email',
    'profil.deleteByMailOpenFailed':
        "Couldn't open your email app. Please write to us at {address}.",
    'profil.deleteMailSubject': 'Delete account',
    'profil.deleteMailBody': 'Please delete my FACT account.\n\nMy username: ',
    'profil.signOutLoses':
        'This is stored only on this device and will be deleted when you sign out:',
    'profil.signOutLoses.streak.one': 'your reading streak ({n} day)',
    'profil.signOutLoses.streak.other': 'your reading streak ({n} days)',
    'profil.signOutLoses.hunt': 'your unfinished scavenger hunt',
    'profil.signOutLoses.trip.one': 'your trip list ({n} city)',
    'profil.signOutLoses.trip.other': 'your trip list ({n} cities)',
    'profil.signOutLoses.draft': 'the story you’re writing',
    'profil.signOutLoses.rally': 'the rally you’re planning',
    'signup.ageConfirm': 'I am at least 16 years old.',
    'signup.errConfirmAge':
        'Please confirm that you are at least 16 years old.',
    'moderation.reportStory': 'Report story',
    'moderation.reportPlayer': 'Report',
    'moderation.blockAuthor': 'Block author',
    'moderation.blockPlayer': 'Block',
    'moderation.reportStoryTitle': 'Report story',
    'moderation.reportPlayerTitle': 'Report {name}',
    'moderation.reportIntro': 'What breaks our rules? We look at every report.',
    'moderation.reason.offensive': 'Offensive or hateful',
    'moderation.reason.sexual': 'Sexual content',
    'moderation.reason.violence': 'Violence or extremism',
    'moderation.reason.spam': 'Advertising or spam',
    'moderation.reason.personal_data': 'Private details about others',
    'moderation.reason.impersonation': 'Pretends to be someone else',
    'moderation.reason.incorrect': 'This isn’t true',
    'moderation.reason.other': 'Something else',
    'moderation.reportPhoto': 'Report photo',
    'moderation.reportPhotoIntro':
        'What’s wrong with the photo? We look at every report.',
    'moderation.reason.depicts_me': 'I’m in this photo',
    'moderation.reason.my_photo': 'This is my photo',
    'moderation.reason.wrongPlace': 'Doesn’t show this place',
    'moderation.photoHidden':
        'Thanks for reporting. The photo is hidden now, and we’ll take a look.',
    'moderation.photoGone': 'The photo is no longer available.',
    'moderation.photoGuest':
        'You need an account to report this. Without one, send us an email:\n{address}',
    'moderation.photoMail': 'Write an email',
    'moderation.photoMailSubject': 'Report photo ({id})',
    'moderation.commentMailSubject': 'Report comment ({id})',
    'moderation.detailsLabel': 'Anything else we should know? (optional)',
    'moderation.send': 'Report',
    'moderation.reported': "Thanks for reporting. We'll take a look.",
    'moderation.alreadyReported':
        "You've already reported this. We'll take a look.",
    'moderation.blockAuthorTitle': 'Block author?',
    'moderation.blockAuthorBody':
        "You won't see any more stories by the person who wrote this one. If there's no name on it, you won't find out who it is. They won't be told about you.",
    'moderation.blockPlayerTitle': 'Block {name}?',
    'moderation.blockPlayerBody':
        "{name} disappears from your leaderboard and you won't see their player card any more. {name} won't be told.",
    'moderation.blockConfirm': 'Block',
    'moderation.blockedAuthor':
        "Blocked. You won't see stories by this person any more.",
    'moderation.blockedPlayer': '{name} is blocked.',
    'moderation.undoLater': 'You can undo this later.',
    'moderation.undoWhere':
        'To undo this, open your profile and go to “{section}”, then “{page}”.',
    'moderation.blocks.title': 'Blocked people',
    'moderation.blocks.intro':
        'Everyone you have blocked is listed here. You can unblock them at any time.',
    'moderation.blocks.empty': "You haven't blocked anyone.",
    'moderation.blocks.signedOut':
        'You need an account to block people. Sign in to see your list here.',
    'moderation.blocks.unnamedPlayer': 'Person without a name',
    'moderation.blocks.storyAuthor': 'Author of “{title}”',
    'moderation.blocks.untitledStoryAuthor': 'Author of a story',
    'moderation.blocks.playerScope': 'Hidden from your leaderboard',
    'moderation.blocks.storyScope': 'Stories hidden',
    'moderation.blocks.lift': 'Unblock',
    'moderation.blocks.liftLabel': 'Unblock: {name}',
    'moderation.blocks.liftPlayerBody':
        "You'll see this person on the leaderboard again.",
    'moderation.blocks.liftStoryBody':
        "You'll see all stories by this person again.",
    'moderation.blocks.lifted': 'Unblocked.',
    'moderation.error.accountRequired':
        'You need an account to report or block. Sign in and try again.',
    'moderation.error.limit':
        "You've reported a lot today. Please try again tomorrow.",
    'moderation.error.notAvailableYet':
        "Reporting and blocking aren't switched on yet. Please try again in a few days.",
    'moderation.error.gone': 'This no longer exists.',
    'moderation.error.unavailable':
        "That didn't work. Check your connection and try again.",
    // Ortsfragen (P130).
    'placeQuestions.agree': 'I agree',
    'placeQuestions.alreadyAnswered':
        'This question has already been answered. Please ask it again.',
    'placeQuestions.alreadyReported': 'Already reported.',
    'placeQuestions.answer': 'AI answer',
    'placeQuestions.collectFirst': 'Collect the story first, then you can ask.',
    'placeQuestions.consent':
        "An AI answers here. Your question and our texts about this place are sent to Anthropic in the USA. Don't include anything personal.",
    'placeQuestions.consentFailed':
        "That didn't get through. Please try again.",
    'placeQuestions.counterAria': '{n} of {max} characters',
    'placeQuestions.day.1': 'Monday',
    'placeQuestions.day.2': 'Tuesday',
    'placeQuestions.day.3': 'Wednesday',
    'placeQuestions.day.4': 'Thursday',
    'placeQuestions.day.5': 'Friday',
    'placeQuestions.day.6': 'Saturday',
    'placeQuestions.day.7': 'Sunday',
    'placeQuestions.decline': 'No thanks',
    'placeQuestions.discard': 'Discard',
    'placeQuestions.fetchAgain': 'Fetch again',
    'placeQuestions.fromSheet': 'From: place notes, {heading}',
    'placeQuestions.fromStory': 'From: this story',
    'placeQuestions.left.one': '{n} question left, more from {day}',
    'placeQuestions.left.other': '{n} questions left, more from {day}',
    'placeQuestions.limit':
        'You’ve asked a lot of questions. You can ask more {time}.',
    'placeQuestions.limitLater':
        'You’ve asked a lot of questions. You can ask more later.',
    'placeQuestions.linkFailed': "The source couldn't be opened.",
    'placeQuestions.lost':
        'The answer got lost on the way. Fetching it again will not count twice.',
    'placeQuestions.newVersion':
        'The consent text is new. Please get the latest version of the app, then you can read it and ask again.',
    'placeQuestions.none': 'No questions left. You get more on {day}.',
    'placeQuestions.nothing':
        "Our texts don't cover that. Try asking something else about this place. This question doesn't count.",
    'placeQuestions.offline':
        'Questions need a connection. Your text stays here.',
    'placeQuestions.paused':
        'Questions about places are taking a break. You keep the ones you have left.',
    'placeQuestions.purchased.one':
        'Your {n} purchased question stays in case you change your mind.',
    'placeQuestions.purchased.other':
        'Your {n} purchased questions stay in case you change your mind.',
    'placeQuestions.report': 'Report answer',
    'placeQuestions.reportFailed':
        "Your report didn't get through. Please try again.",
    'placeQuestions.reportIntro':
        'Your question and the answer are sent to us.',
    'placeQuestions.reportReason.inappropriate': 'Inappropriate',
    'placeQuestions.reportReason.other': 'Another reason',
    'placeQuestions.reportReason.source_mismatch': "Doesn't match the source",
    'placeQuestions.reportReason.untrue': 'Not true',
    'placeQuestions.reported': "Thanks, we'll take a look.",
    'placeQuestions.retry': 'Try again',
    'placeQuestions.revised':
        'This story has just been revised. You can ask again soon.',
    'placeQuestions.setting': 'Allow questions to the AI about places',
    'placeQuestions.settingSub':
        'Your questions are sent to Anthropic in the USA',
    'placeQuestions.signedOut':
        "You're no longer signed in. Your text stays here.",
    'placeQuestions.syncing':
        'Your collection is still syncing. You can ask in a moment.',
    'placeQuestions.today': 'today at {time}',
    'placeQuestions.tomorrow': 'tomorrow at {time}',
    'placeQuestions.wait': 'Just a moment.',
    'placeQuestions.yourQuestion': 'Your question: {question}',
    'comments.empty': 'Have you been there? Tell us what you noticed.',
    'comments.all': 'All {n} comments',
    'comments.coinsHint': '2 coins once your comment is live.',
    'comments.pending': 'Being checked. Until then only you can see it.',
    'comments.live': 'Everyone can read your comment now.',
    'comments.credited.one': '+{n} coin',
    'comments.credited.other': '+{n} coins',
    'comments.rejected': 'Not published',
    'comments.rejectedBecause': 'Not published: {reason}',
    'comments.removed': 'Removed',
    'comments.removedBecause': 'Removed: {reason}',
    'comments.visible': 'Everyone can read it',
    'comments.appeal': 'Think we got it wrong? Write to {address}.',
    'comments.reason.offensive': 'Offensive',
    'comments.reason.sexual': 'Sexual content',
    'comments.reason.violence': 'Violence',
    'comments.reason.spam': 'Advertising',
    'comments.reason.personal_data': 'Private details about others',
    'comments.reason.impersonation': 'Impersonation',
    'comments.reason.off_topic': 'Not about this place',
    'comments.reason.outdated': 'Out of date by now, thanks for the pointer',
    'comments.reason.spoiler': 'Gives away a puzzle',
    'comments.reason.other': 'Another reason',
    'comments.failure.notCollected':
        'Collect the story first, then you can comment.',
    'comments.failure.syncing':
        'Your collection is still syncing. You can comment in a moment.',
    'comments.failure.usernameRequired':
        'Comments appear under your username. Pick one first.',
    'comments.failure.factArchived':
        'This story is archived. It takes no new comments.',
    'comments.failure.link':
        "Links aren't allowed here. Please use your own words.",
    'comments.failure.repeated': "You've just written that already.",
    'comments.failure.factLimit':
        'Three comments per story is the limit. Delete one to make room.',
    'comments.failure.dayLimit':
        'Ten comments a day is the limit. You can write more {time}.',
    'comments.failure.dayLimitLater':
        'Ten comments a day is the limit. You can write more tomorrow.',
    'comments.failure.paused':
        'We had to turn down three of your comments. You can write again from {date}.',
    'comments.failure.pausedLater':
        "We had to turn down three of your comments. You can't write new ones right now.",
    'comments.failure.offline': "You're offline. Your text stays here.",
    'comments.failure.unclear':
        "We don't know yet whether your comment arrived.",
    'comments.failure.accountRequired':
        "You're no longer signed in. Your text stays here.",
    'comments.failure.factUnavailable': 'This story no longer exists.',
    'comments.failure.disabled': 'Comments are switched off right now.',
    'comments.failure.badLength': 'A comment can have up to 500 characters.',
    'comments.failure.unexpected': "That didn't work. Please try again.",
    'comments.loadFailed': 'Comments need a connection.',
    'comments.listFailed': "This couldn't be loaded. Check your connection.",
    'comments.today': 'today at {time}',
    'comments.tomorrow': 'tomorrow at {time}',
    'comments.retry': 'Try again',
    'comments.sendAgain': 'Send again',
    'comments.counterAria': '{n} of {max} characters',
    'comments.delete': 'Delete',
    'comments.deleteTitle': 'Delete this comment?',
    'comments.deleteBody': "You can't undo this.",
    'comments.deleteFailed':
        'The comment is still there. Check your connection and try again.',
    'comments.nameHidden': 'Name hidden',
    'comments.you': 'You',
    'comments.storyAuthor': 'Wrote this story',
    'comments.more': 'Show more',
    'comments.less': 'Show less',
    'comments.options': 'Report or block: {name}',
    'comments.language.de': 'in German',
    'comments.language.en': 'in English',
    'comments.minutesAgo.one': '{n} minute ago',
    'comments.minutesAgo.other': '{n} minutes ago',
    'comments.hoursAgo.one': '{n} hour ago',
    'comments.hoursAgo.other': '{n} hours ago',
    'comments.daysAgo.one': '{n} day ago',
    'comments.daysAgo.other': '{n} days ago',
    'comments.likeFailed': "Your like didn't arrive. Please try again.",
    'comments.likeLimit':
        "That's enough likes for today. You can like more tomorrow.",
    'comments.likeGone': 'You can no longer like this story.',
    'comments.mine.title': 'My comments',
    'comments.mine.empty': "You haven't written anything yet.",
    'comments.mine.signedOut': 'Sign in to see your comments here.',
    'comments.mine.storyGone': 'Story no longer available',
    'comments.news.one': '{n} new comment',
    'comments.news.other': '{n} new comments',
    'comments.newsAria': '{tab}, new comments',
    'comments.review.title': 'Review comments',
    'comments.review.pending': 'Waiting',
    'comments.review.reported': 'Reported',
    'comments.review.unchecked': 'Not looked at',
    'comments.review.refused': 'Turned down',
    'comments.review.empty': 'Nothing to do here right now.',
    'comments.review.notAllowed': 'This page is for moderators only.',
    'comments.review.notReady': "The review page isn't switched on yet.",
    'comments.review.approve': 'Approve',
    'comments.review.reject': 'Turn down',
    'comments.review.remove': 'Remove',
    'comments.review.check': 'Looked at',
    'comments.review.restore': 'Show after all',
    'comments.review.rejectTitle': 'Turn down comment',
    'comments.review.removeTitle': 'Remove comment',
    'comments.review.reasonIntro':
        'The person sees the reason under “My comments”.',
    'comments.review.note': 'Note to the person, they will read it',
    'comments.review.noteNeeded': '“Another reason” needs a note.',
    'comments.review.hits': 'Word list: {words}',
    'comments.review.refusals.one': '{n} turned down in 90 days',
    'comments.review.refusals.other': '{n} turned down in 90 days',
    'comments.review.reports.one': '{n} open report',
    'comments.review.reports.other': '{n} open reports',
    'comments.review.deleted':
        'Deleted by the person since. This is what was reported:',
    'comments.review.unnamed': 'No username',
    'comments.review.conflict': 'Already decided. The list has been reloaded.',
    'comments.review.unclear':
        "We don't know whether this arrived. Tap again, it only counts once.",
    'comments.name.title': 'Your username',
    'comments.name.body':
        'Others will see your comments under this name. You can only pick it once.',
    'comments.name.save': 'Use this name',
    'comments.name.failed':
        "The name couldn't be saved. Check your connection and try again.",
    'moderation.blockCommentBody':
        "You won't see comments by {name} any more, and {name} disappears from your leaderboard. {name} won't be told.",
    'moderation.reportCommentTitle': 'Report comment',
    'moderation.blockUnnamedTitle': 'Block this person?',
    'moderation.blockUnnamedBody':
        "You won't see comments by this person any more, and they disappear from your leaderboard. They won't be told.",
    'moderation.blockedUnnamed': 'The person is blocked.',
    'comments.appealSubject': 'My comment {id}',
    'moderation.blockPlayerBodyWithComments':
        "{name} disappears from your leaderboard and you won't see their player card or comments any more. {name} won't be told.",
    'moderation.blocks.playerScopeWithComments':
        'Hidden from your leaderboard and comments',
    'moderation.blocks.liftPlayerBodyWithComments':
        "You'll see this person on the leaderboard again, and their comments too.",
    'comments.name.hint': '3 to 24 characters: letters, digits and _',
    'username.notAllowed': 'Not allowed',
    'profil.support': 'Help and contact',
    'profil.supportOpenFailed':
        "Couldn't open your email app. Please write to us at {address}.",
    'profil.supportMailSubject': 'FACT: question or problem',
    'profil.supportMailBody':
        'What is it about?\n\n\n\nFACT version: {version}',
    'profil.licenses': 'Open-source licences',
    'profil.version': 'Version {version}',
    'imprint.operator':
        'Information under Section 5 DDG (German Digital Services Act)',
    'imprint.country': 'Germany',
    'imprint.contact': 'Contact',
    'imprint.email': 'Email: {address}',
    'imprint.responsible': 'Responsible for content under Section 18(2) MStV',
    'imprint.dispute': 'Consumer dispute resolution',
    'imprint.disputeBody':
        'We are neither willing nor obliged to take part in dispute resolution proceedings before a consumer arbitration board.',
    'imprint.mapData': 'Map data',
    'imprint.mapDataBody':
        'Map data © OpenStreetMap contributors, available under the Open Database License. Map tiles by OpenFreeMap, map schema © OpenMapTiles.',
    'map.attribution.show': 'Show map sources',
    'map.attribution.hint': 'Opens the OpenStreetMap copyright page',
    'map.attribution.openFailed':
        "Couldn't open the page. You can find it at {address}.",
    'thenAndNow.hint': 'What this place used to look like',
    'thenAndNow.loadFailed': 'The picture won’t load right now',
    'thenAndNow.retry': 'Try again',
    'thenAndNow.rotate': 'Rotate',
    'thenAndNow.zoomIn': 'Zoom in',
    'thenAndNow.zoomOut': 'Zoom out',
    'thenAndNow.curtain': 'Curtain',
    'thenAndNow.share': 'Then: {percent} percent',
    'thenAndNow.guide.unknown': 'Taken facing {direction}',
    'thenAndNow.guide.far': 'Taken facing {direction}, {distance} from here',
    'thenAndNow.guide.walk': '{distance} to go, then face {direction}',
    'thenAndNow.guide.hold': 'Stand still for a moment',
    'thenAndNow.guide.right': 'Turn right',
    'thenAndNow.guide.left': 'Turn left',
    'thenAndNow.guide.look': 'Face {direction}',
    'thenAndNow.guide.aligned': 'The camera stood about here',
    'pictureCredit.author': 'By {author}',
    'pictureCredit.noAuthor': 'Unknown author',
    'pictureCredit.titleOnly': '“{title}”, unknown author',
    'pictureCredit.noLicense': 'Licence not stated',
    'pictureCredit.source': 'Source: {name}',
    'pictureCredit.mayReveal': 'The source may give the answer away.',
    'pictureCredit.showAnyway': 'Show it anyway',
    'cityintro.credit.label': 'Image credit: {credit}',
    'cityintro.credit.hint': 'Opens the full credit',
    'cityintro.credit.title': 'Image credit',
    'cityintro.credit.pageTitle': 'Image credits',
    'cityintro.credit.pageIntro':
        'FACT shows these photos in its introductions to the cities. Thanks to everyone who made them free to use.',
    'cityintro.credit.titleBy': '“{title}” by {author}',
    'cityintro.credit.editedBy': 'edited by {editor}',
    'cityintro.credit.changes': 'Cropped, reduced in size',
    'cityintro.credit.changesPlates': 'number plates obscured',
    'cityintro.credit.changesTint': 'tinted',
    'cityintro.credit.changesTintSome': 'tinted on some cards',
    'cityintro.credit.source': 'Source: Wikimedia Commons',
    'cityintro.credit.original': 'Original on Flickr',
    'cityintro.credit.license': 'Licence: {name}',
    'cityintro.credit.publicDomain': 'public domain',
    'cityintro.credit.publicDomainLink': "Public domain, author's statement",
    'cityintro.credit.openFailed':
        "Couldn't open the page. You can find it at {address}",
    'round.setup.body':
        'Everyone plays on their own phone. The route starts close to you.',
    'round.setup.minutes': 'min',
    'round.setup.start.loading': 'Loading the stops…',
    'round.setup.start.loadFailed':
        'The stops won’t load right now. Check your connection.',
    'round.setup.start.missing':
        'No location found. Pick the starting point on the map.',
    'round.setup.start.vague':
        'Your location isn’t precise enough right now. Pick the starting point on the map.',
    'round.setup.start.allow': 'Allow location',
    'round.setup.start.pick': 'Pick a starting point',
    'round.setup.start.other': 'Different start',
    'round.setup.start.own': 'Start where we are',
    'round.setup.start.here': 'Start: around here',
    'round.setup.start.hereBody':
        'The others only see it to within about 100 m.',
    'round.setup.start.chosen': 'Start: your point on the map',
    'round.setup.start.moved': 'Start: {name}, {distance} from you',
    'round.setup.start.movedChosen':
        'Start: {name}, {distance} from your point',
    'round.setup.start.somewhere': 'a good spot',
    'round.setup.walk.one':
        'About a minute on foot, already counted in your time.',
    'round.setup.walk.other':
        'About {n} minutes on foot, already counted in your time.',
    'round.setup.stations': 'stops',
    'round.setup.length': 'on foot',
    'round.setup.time': 'minutes or so',
    'round.setup.sketch':
        '{stations} stops, {distance} on foot, about {minutes} minutes.',
    'round.setup.another': 'Another route',
    'round.setup.noOther': 'There are no other stops here right now.',
    'round.setup.tooThin':
        'There aren’t enough stops here. Pick a different starting point.',
    'round.setup.tooThinLonger':
        'There aren’t enough stops here for {n} minutes. Pick more time or a different starting point.',
    'round.setup.invite': 'Invite friends',
    'round.setup.needsAccount':
        'You need an account for this. Joining works without one.',
    'round.setup.existing.title': 'You’re already in a round',
    'round.setup.existing.body':
        'You can open a new one once the old one is over or you leave it.',
    'round.existing.back': 'Back to your round',
    'round.setup.map.title': 'Where do you start?',
    'round.setup.map.hint':
        'Move the map until your starting point is under the flag. That exact spot is what the others see.',
    'round.setup.map.confirm': 'Start here',
    'round.setup.map.own': 'Go to where we are',
    'round.setup.map.label': 'Map with the starting point in the middle',
    'round.sending': 'One moment…',
    'round.retry': 'Try again',
    'round.name.tooLong': '{n} characters at most.',
    'round.name.noLetter': 'It needs at least one letter or number.',
    'round.name.hidden': 'There’s a character in there that nobody can see.',
    'round.name.notAllowed': 'We can’t accept this name.',
    'round.fail.offline':
        'A round needs a connection. Nothing you picked is lost.',
    'round.fail.unavailable': 'That isn’t working right now. Try again soon.',
    'round.fail.noStations':
        'We can’t put a route together here right now. Pick a different starting point.',
    'round.fail.already': 'You’re already in a round.',
    'round.fail.account': 'You need an account for this.',
    'round.fail.tooMany': 'Try again at {time}.',
    'round.fail.update': 'Please update FACT, then you can play.',
    'round.fail.notFound': 'There’s no round for this code.',
    'round.fail.full': 'This round is full ({n} people).',
    'round.fail.halfOver':
        'This round is more than halfway through. Nobody can join any more.',
    'round.fail.removed': 'You’re no longer in this round.',
    'round.own.open.title': 'Your round is set up',
    'round.own.open.body': 'Already in: {n}',
    'round.own.open.action': 'To the waiting room',
    'round.own.running.body': 'Stop {n} of {total}',
    'round.own.running.done': 'Your team has finished every stop.',
    'round.own.running.action': 'Keep playing',
    'round.own.finished.title': 'Your round is over',
    'round.own.finished.body': 'See how you did.',
    'round.own.finished.action': 'See the result',
    'round.own.cancelled.title': 'The round is off',
    'round.own.cancelled.action': 'Take a look',
    'round.choice.huntRuns':
        'Your scavenger hunt is still on. Pick it up here.',
    'round.signOut':
        'You are in a round right now. Signing out takes you out of it.',
    'round.report.done': 'Thanks, we’ll look into it.',
    'round.report.failed': 'That didn’t work. Try again in a moment.',
    'round.trial.title': 'Trial run without a server',
    'round.trial.answers':
        'The first choice is always right here. For the compass it is north, for everything else 7. For the estimate, guess whatever you like.',
    'round.trial.addMate': 'Add a player',
    'round.trial.nobody': 'Nobody else can join right now.',
    'round.trial.invite': 'Get an invitation',
    'round.trial.invited': 'Your code: {code}',
    'round.trial.noRoute':
        'There is no route here. Allow your location or pick another city.',
    'round.join.title': 'Your friends are waiting',
    'round.join.body': 'Ask them for the code. It has five characters.',
    'round.join.code': 'Round code',
    'round.join.wrongCharacter': 'The character {char} isn’t in any code.',
    'round.join.offline':
        'You need a connection to join. Your code stays right here.',
    'round.join.city': 'Round in {city}',
    'round.join.start': 'Starting near {place}',
    'round.join.minutes': '{n} minutes',
    'round.join.stations': '{n} stops',
    'round.join.late': 'The round has already started. You’ll go straight in.',
    'round.join.huntWaits': 'Your scavenger hunt will wait for you.',
    'round.join.guest':
        'You can play along without an account. You need one to collect stories and coins.',
    'round.join.other': 'You’re in another round right now.',
    'round.join.switch': 'Leave it and join this one',
    'round.join.own': 'You’re already in this round.',
    'round.room.title': 'Your round',
    'round.room.howJoin':
        'In FACT, your friends tap “Play” and then “Join with a code”.',
    'round.room.howJoinPicture':
        'Scan it with the camera. Or tap “Play” in FACT and then “Join with a code”.',
    'round.room.shareText':
        'Join our round in FACT! Tap “Play”, then “Join with a code”. The code is {code}.',
    'round.room.shareCopied': 'Invitation copied. Paste it into your chat.',
    'round.room.copyFailed':
        'Copying didn’t work. Just read the code out loud.',
    'round.room.inviteMore': 'Someone missing?',
    'round.room.nobody':
        'It’s just you so far. Anyone who joins shows up here.',
    'round.room.joined': '{name} is in.',
    'round.room.someone': 'Player',
    'round.room.missing': 'Two teams need one more person.',
    'round.room.oneTeam': 'Play as one team',
    'round.room.alone':
        'You can start on your own. People can still join until half the time is up.',
    'round.room.ready':
        'Everyone here? People can still join until half the time is up.',
    'round.room.waitBody': 'Keep the app open and you’ll see when it starts.',
    'round.room.leadSilent':
        '{name} hasn’t been around for a while. You can start too.',
    'round.room.noLead': 'The host has left. Any of you can start now.',
    'round.room.tip':
        'Leave your location on and the questions open by themselves.',
    'round.room.startNear': 'Starting near',
    'round.room.showStart': 'Show on the map',
    'round.room.more': 'More about {name}',
    'round.room.removeInfo':
        'Anyone you take out can’t get back in with this code.',
    'round.room.remove': 'Take out of the round',
    'round.room.report': 'Report',
    'round.room.renew': 'New code',
    'round.room.renewTitle': 'Get a new code?',
    'round.room.renewBody':
        'The old one stops working. Everyone who’s in stays in.',
    'round.room.leave': 'Leave the round',
    'round.room.leaveTitle': 'Leave the round?',
    'round.room.leaveBody':
        'You can come back with the code until half the time is up.',
    'round.room.leaveLeadBody':
        'The round stays open and someone else gets to start it. You can come back with the code until half the time is up.',
    'round.room.cancel': 'Call off the round',
    'round.room.cancelTitle': 'Call off the round?',
    'round.room.cancelBody': 'It ends for everyone and the code stops working.',
    'round.room.cancelConfirm': 'Call it off',
    'round.room.offline.title': 'No connection',
    'round.room.offline.body':
        'This is the last thing we heard. It picks up again once you’re online.',
    'round.room.cancelled.title': 'The round was called off',
    'round.room.cancelled.body': 'You can open one yourself any time.',
    'round.room.expired.title': 'The round has expired',
    'round.room.expired.body':
        'A waiting room stays open for three hours. Just open a new one.',
    'round.room.gone.title': 'This round no longer exists',
    'round.room.removed.body': 'The host took you out of the round.',
    'round.room.ok': 'Got it',
    // Die Rallye mit Freunden (P126, R5). Der Prototyp verspricht an diesen
    // Stellen etwas anderes oder kennt den Fall nicht.
    'rally.team.1': 'Lions',
    'rally.team.2': 'Foxes',
    // Geplante Runde (R16).
    'rally.team.3': 'Owls',
    'rally.team.4': 'Bears',
    'rally.team.5': 'Hedgehogs',
    'rally.team.6': 'Otters',
    'rally.team.7': 'Falcons',
    'rally.team.8': 'Badgers',
    // Der Planer (P126, R14).
    'rally.plan.card.title': 'Plan a rally',
    'rally.plan.load': 'Loading the stops…',
    'rally.plan.loadFailed':
        'The stops can’t be reached right now. Your answers stay on this phone.',
    'rally.plan.stationCount.one': 'One stop',
    'rally.plan.stationCount.other': '{n} stops',
    'rally.plan.peopleCount.one': 'One person',
    'rally.plan.peopleCount.other': '{n} people',
    'rally.plan.teamCount.one': 'One team',
    'rally.plan.teamCount.other': '{n} teams',
    'rally.plan.occasion.title': 'What’s the occasion?',
    'rally.plan.occasion.birthday': 'Birthday',
    'rally.plan.occasion.birthdayBody':
        'With questions about the birthday star, if you like',
    'rally.plan.occasion.company': 'Company or club',
    'rally.plan.occasion.companyBody': 'A random draw can mix the departments',
    'rally.plan.occasion.bachelorParty': 'Bachelor or hen party',
    'rally.plan.occasion.bachelorPartyBody':
        'Fewer stops, more time in between',
    'rally.plan.occasion.kids': 'School class or kids',
    'rally.plan.occasion.kidsBody': 'One adult per team holds the phone',
    'rally.plan.occasion.justSo': 'Just for fun',
    'rally.plan.occasion.justSoBody': 'No special reason',
    'rally.plan.name.birthday': 'Birthday rally',
    'rally.plan.name.company': 'Team rally',
    'rally.plan.name.bachelorParty': 'Party rally',
    'rally.plan.name.kids': 'Kids’ rally',
    'rally.plan.name.justSo': 'Our rally',
    'rally.plan.people.title': 'How many are coming?',
    'rally.plan.people.unit': 'people',
    'rally.plan.people.even': '{teams} of {n}.',
    'rally.plan.people.uneven': '{teams} of {n} or {more}.',
    'rally.plan.people.alone': '{teams} of one.',
    'rally.plan.people.roughly': 'You don’t need the exact number yet.',
    'rally.plan.people.few':
        'You need at least four people for teams. With two or three, just start playing right away.',
    'rally.plan.people.quick': 'Start playing now',
    'rally.plan.people.most': 'A rally has room for {n} people at most.',
    'rally.plan.place.title': 'Where are you meeting?',
    'rally.plan.place.elsewhereBody':
        'Search for an address or point on the map',
    'rally.plan.place.fewTitle': 'Not enough going on here',
    'rally.plan.place.few.one':
        'There’s only one stop around {place}. A rally needs at least three.',
    'rally.plan.place.few.other':
        'There are only {n} stops around {place}. A rally needs at least three.',
    'rally.plan.place.few.none':
        'There are no stops around {place} yet. Pick another place to meet.',
    'rally.plan.place.there': 'this point',
    'rally.plan.place.emptyTitle': 'No stops here yet',
    'rally.plan.place.empty':
        'FACT doesn’t have any stories with questions in {city} yet. Look for a meeting place in another city.',
    'rally.plan.place.emptyHere':
        'FACT doesn’t have any stories with questions around here yet. Look for a meeting place somewhere else.',
    'rally.plan.search.title': 'Where’s the meeting place?',
    'rally.plan.pin.title': 'Point to the meeting place',
    'rally.plan.pin.here': 'We’re meeting here',
    'rally.plan.pin.good':
        'Move the map until the flag is right. There are enough stops here.',
    'rally.plan.pin.few':
        'Keep moving the map. There aren’t enough stops here for a rally.',
    'rally.plan.pin.move':
        'Move the map until the flag is on your meeting place.',
    'rally.plan.time.title': 'How long should it take?',
    'rally.plan.time.clock':
        'You meet at {meet}, set off around {start} and are back at about {end}.',
    'rally.plan.time.open': 'Add a quarter of an hour until everyone’s there.',
    'rally.plan.time.fewer': 'There aren’t any more suitable stops nearby.',
    'rally.plan.time.none':
        'There aren’t enough stops close together for this. Move the slider or choose another meeting place.',
    'rally.plan.time.spoken': '{minutes}, {stations}, {distance} on foot',
    'rally.plan.time.onFoot': '{distance} on foot',
    'rally.plan.sum':
        '{distance} on foot, about {n} minutes with the questions',
    'rally.plan.row.title': 'Name',
    'rally.plan.row.occasion': 'Occasion',
    'rally.plan.row.stations': 'Stops',
    'rally.plan.row.people': 'People',
    'rally.plan.row.place': 'Meeting place',
    'rally.plan.row.when': 'Date',
    'rally.plan.row.time': 'Length',
    'rally.plan.row.phones': 'Phones',
    'rally.plan.row.peopleTeams': '{n}, in {teams}',
    'rally.plan.row.unnamed': 'Chosen on the map',
    'rally.plan.row.unset': 'Still open',
    'rally.plan.undo': 'Undo',
    'rally.plan.newWay': 'Find a new route',
    'rally.plan.newWayTitle': 'Find a new route?',
    'rally.plan.newWayBody':
        'With this meeting place, FACT picks different stops. Anything you wrote yourself stays in. “Undo” brings the old route back.',
    'rally.plan.copy': 'Make a copy',
    'rally.plan.copyTitle': '{title} (copy)',
    'rally.plan.delete': 'Delete rally',
    'rally.plan.deleteTitle': 'Delete this rally?',
    'rally.plan.deleteBody':
        'It will be gone from all your devices. Anything you’ve already arranged with it stays.',
    'rally.plan.discard': 'Discard draft',
    'rally.plan.discardTitle': 'Discard this draft?',
    'rally.plan.discardBody':
        'It’s only on this phone and can’t be brought back afterwards.',
    'rally.save.title': 'Keep this route?',
    'rally.save.body':
        'Save it as your own rally. Then you can change it and send others out on it.',
    'rally.save.guest':
        'With an account, you can save it as your own rally and send others out on it.',
    'rally.save.save': 'Save the route',
    'rally.save.name': 'Round from {date}',
    'rally.save.doneTitle': 'Saved',
    'rally.save.done': 'You’ll find the route under “Play”, with your rallies.',
    'rally.save.open': 'Take a look',
    'rally.save.full':
        'You already have {n} saved rallies. Delete one under “Play” to make room for this route.',
    'rally.plan.save': 'Save',
    'rally.plan.invite': 'Invite guests',
    'rally.plan.later': 'Later',
    'rally.plan.signIn': 'Sign in',
    'rally.plan.fixFirst': 'This needs sorting out before you invite anyone.',
    'rally.plan.state.sending': 'Saving…',
    'rally.plan.state.waitingTitle': 'No connection',
    'rally.plan.state.waiting':
        'Your changes are on this phone. FACT saves them by itself as soon as you’re back online.',
    'rally.plan.state.accountTitle': 'You need an account for this',
    'rally.plan.state.account':
        'Your plan is already on this phone. After signing in, you carry on right here.',
    'rally.plan.state.conflictTitle': 'Changed somewhere else',
    'rally.plan.state.conflict':
        'You’ve changed this rally on another device too. Which version do you want to use?',
    'rally.plan.state.mine': 'Keep this one as a copy',
    'rally.plan.state.theirs': 'Use the other one',
    'rally.plan.state.goneTitle': 'Deleted somewhere else',
    'rally.plan.state.gone':
        'You deleted this rally on another device. It’s still here.',
    'rally.plan.state.goneKeep': 'Save as a new rally',
    'rally.plan.state.goneDrop': 'Delete it here too',
    'rally.plan.state.fullTitle': 'No room left',
    'rally.plan.state.full':
        'You already have {n} saved rallies. Delete one of them. Until then, this one stays on this phone.',
    'rally.plan.state.refusedTitle': 'This couldn’t be saved',
    'rally.plan.done.title': 'Your rally is ready',
    'rally.plan.done.body':
        'You’ll find it under “Play” on every phone with your account. From now on, FACT saves changes by itself.',
    'rally.plan.station.title': 'Stop {n}',
    'rally.plan.station.from': 'Question from FACT',
    'rally.plan.station.secret':
        'The answer isn’t shown here. You might be playing too.',
    'rally.plan.station.gone':
        'This story is no longer available. Choose another place or leave this stop out.',
    'rally.plan.station.goneShort': 'No longer available',
    'rally.plan.station.swap': 'Choose another place',
    'rally.plan.station.earlier': 'Move earlier',
    'rally.plan.station.later': 'Move later',
    'rally.plan.station.remove': 'Remove stop',
    'rally.plan.station.earlierOf': 'Move stop {n} earlier',
    'rally.plan.station.laterOf': 'Move stop {n} later',
    'rally.plan.station.moved': 'Now stop {n}',
    'rally.plan.station.add': 'Add a stop',
    'rally.plan.row.allFact': '{n}, all from FACT',
    'rally.plan.row.allOwn': '{n}, all yours',
    'rally.plan.row.someOwn.one': '{all}, including one of yours',
    'rally.plan.row.someOwn.other': '{all}, including {n} of yours',
    'rally.plan.arranged.title': 'Already arranged',
    'rally.plan.arranged':
        'Your arranged rally keeps the stops and questions from the day you sent the invitation. Changes you make now only count for the next one.',
    'rally.plan.station.yours': 'Your question',
    'rally.plan.station.yourEstimate': 'Your guessing question',
    'rally.plan.station.textOnly': 'Just a text',
    'rally.plan.station.nothing': 'No question',
    'rally.plan.station.empty':
        'Teams only pass by here. Write them something or ask a question.',
    'rally.plan.station.unsolved': 'The right answer is still missing.',
    'rally.plan.station.own': 'Ask your own question',
    'rally.plan.station.ownChange': 'Change the question',
    'rally.plan.station.tip': 'Hint and explanation',
    'rally.plan.station.explanation': 'Add an explanation',
    'rally.plan.station.wordsOnly': 'No question, just a text',
    'rally.plan.station.words': 'Text for this stop',
    'rally.plan.station.fact': 'Back to the question from FACT',
    'rally.plan.station.note': 'Message for afterwards',
    'rally.plan.station.noteBody': 'Shows up once a team is done here',
    'rally.plan.station.preview': 'See it the way teams do',
    'rally.plan.station.placeTitle': 'Place and order',
    'rally.plan.station.rename': 'Rename this place',
    'rally.plan.spot.unnamed': 'Your place',
    'rally.plan.spot.choose': 'A place of your own',
    'rally.plan.spot.chooseBody': 'You show where on the map',
    'rally.plan.spot.title': 'Where is the stop?',
    'rally.plan.spot.body': 'Move the map until the flag is in the right spot.',
    'rally.plan.spot.here': 'The stop is here',
    'rally.plan.issue.write': 'Write one',
    'rally.plan.issue.noEstimate':
        'No guessing question yet. Without one, you often know the winner before the finale.',
    'rally.plan.issue.noQuestion': 'Stop {n} doesn’t have a question yet.',
    'rally.plan.issue.noAnswer': 'Stop {n} is still missing the right answer.',
    'rally.plan.issue.noWrong':
        'Stop {n} still needs a wrong answer to choose from.',
    'rally.plan.issue.sameAnswers': 'Stop {n} has the same answer twice.',
    'rally.plan.issue.number':
        'The number at stop {n} is too large, or the leeway is below zero.',
    'rally.plan.issue.tolerance':
        'The number at stop {n} has to be spot on. Better to allow a little leeway.',
    'rally.plan.issue.nothing':
        'There’s nothing to read or solve at stop {n} yet.',
    'rally.plan.issue.noName': 'Stop {n} doesn’t have a name yet.',
    'rally.own.left.one': 'Room for one more',
    'rally.own.left.other': 'Room for {n} more',
    'rally.own.take': 'Use this',
    'rally.own.care':
        'Every team can read this. Leave out anything that would embarrass someone.',
    'rally.own.coins': 'Your own questions earn points, but no coins.',
    'rally.own.question.title': 'What do you want to know?',
    'rally.own.question.field': 'Your question',
    'rally.own.idea.title': 'Or start with one of these:',
    'rally.own.idea.birthday.bike':
        'How many kilometres did the birthday star cycle last year?',
    'rally.own.idea.birthday.year':
        'What year did the birthday star move to this city?',
    'rally.own.idea.birthday.lost':
        'What did the birthday star lose right here?',
    'rally.own.idea.birthday.pet':
        'What was the name of the birthday star’s first pet?',
    'rally.own.idea.company.coffee':
        'How many cups of coffee do we drink in a month?',
    'rally.own.idea.company.sign': 'What did our very first company sign say?',
    'rally.own.idea.company.longest': 'Who has been with us the longest?',
    'rally.own.idea.bachelorParty.messages':
        'How many messages did the two of them send in their first week?',
    'rally.own.idea.bachelorParty.met': 'Where did the two of them meet?',
    'rally.own.idea.bachelorParty.first': 'Who said “I love you” first?',
    'rally.own.idea.kids.steps':
        'How many steps does it take to walk around the square?',
    'rally.own.idea.kids.windows':
        'How many windows does the house in front of you have?',
    'rally.own.idea.kids.animal': 'Which animal is hiding here?',
    'rally.own.idea.justSo.stairs':
        'How many steps lead all the way to the top?',
    'rally.own.idea.justSo.before': 'What used to be in this building?',
    'rally.own.idea.justSo.door': 'What colour is the door?',
    'rally.own.kind.title': 'How do teams answer?',
    'rally.own.kind.choice': 'Pick an answer',
    'rally.own.kind.choiceBody': 'Several answers, one is right',
    'rally.own.kind.text': 'Type a word',
    'rally.own.kind.textBody': 'Small typos don’t matter',
    'rally.own.kind.number': 'Type a number',
    'rally.own.kind.numberBody': 'It has to be exactly right',
    'rally.own.kind.estimate': 'Guess',
    'rally.own.kind.estimateBody':
        'The closest team wins. You find out in the finale',
    'rally.own.answer.title': 'What’s the right answer?',
    'rally.own.answer.right': 'Right answer',
    'rally.own.answer.wrong': 'Wrong answer',
    'rally.own.answer.wrongToo': 'Another wrong one',
    'rally.own.answer.spelling': 'This counts too',
    'rally.own.answer.number': 'Right number',
    'rally.own.answer.range': 'Still counts if it’s off by',
    'rally.own.answer.value': 'Actual value',
    'rally.own.answer.more': 'Add another answer',
    'rally.own.answer.moreSpelling': 'Accept something else too',
    'rally.own.answer.choiceBody': 'Teams see the answers in a shuffled order.',
    'rally.own.answer.textBody':
        'Upper or lower case, with or without accents: it’s all fine.',
    'rally.own.answer.numberBody': 'Teams can type “1.5” or “1,5”.',
    'rally.own.answer.estimateBody': 'Nobody sees the value before the finale.',
    'rally.own.tip.title': 'Want to help a little?',
    'rally.own.tip.hint': 'Hint',
    'rally.own.tip.hintBody': 'Teams that open it get fewer points.',
    'rally.own.tip.explanation': 'Explanation',
    'rally.own.tip.explanationBody':
        'The story behind it. Teams that get it right read it straight away, everyone else after the rally.',
    'rally.own.words.title': 'What should teams read here?',
    'rally.own.words.field': 'Your text',
    'rally.own.words.body':
        'It shows up when a team arrives. There’s nothing to solve, so there are no points either.',
    'rally.own.words.bodyToo':
        'It shows up above the question when a team arrives.',
    'rally.own.message.title': 'What comes next?',
    'rally.own.message.field': 'Your message',
    'rally.own.message.body':
        'A team only reads it when they’re done here, even after a wrong answer.',
    'rally.own.spot.title': 'What’s this place called?',
    'rally.own.spot.field': 'Name of the place',
    'rally.own.spot.body':
        'Teams see it on their way. Pick a name that helps them find the spot.',
    'rally.preview.title': 'What the teams see',
    'rally.preview.body': 'Just for looking, nothing to tap here.',
    'rally.preview.after': 'And afterwards:',
    'rally.preview.fact': 'This is where teams type or pick their answer.',
    'rally.plan.swap.title': 'Which place instead?',
    'rally.plan.add.title': 'Which stop would you like to add?',
    'rally.plan.add.none': 'There are no more stops nearby.',
    'rally.plan.add.full': '{n} stops is the maximum.',
    'rally.plan.add.away': '{category}, {distance} from your route',
    'rally.plan.swap.away': '{category}, {distance} from the old spot',
    'rally.plan.issue.title': 'Give your rally a name.',
    'rally.plan.issue.fix': 'Change',
    'rally.plan.issue.none': 'Your rally doesn’t have any stops yet.',
    'rally.plan.issue.few.one':
        'With just one stop, it’s over quickly. Three or more are more fun.',
    'rally.plan.issue.few.other':
        'With just {n} stops, it’s over quickly. Three or more are more fun.',
    'rally.plan.issue.many': '{n} stops is the maximum. Take a few out.',
    'rally.plan.issue.gone': 'The story at stop {n} is no longer available.',
    'rally.plan.issue.puzzle':
        'The question at stop {n} is no longer available.',
    'rally.plan.issue.repeated':
        'Stop {n} asks the same question as stop {other}.',
    'rally.plan.issue.close':
        'Stop {n} is almost in the same place as stop {other}.',
    'rally.plan.issue.entry':
        'You may need to go inside at stop {n}. Check the opening hours first.',
    'rally.plan.issue.open': 'Something is still missing at stop {n}.',
    'rally.plan.issue.crowded':
        'You have more teams than stops. Some will be following each other.',
    'rally.plan.issue.unfair':
        'With {teams} teams, some walk much further than others. A different number of teams helps.',
    'rally.plan.issue.limit':
        'The slowest team needs about {minutes} minutes, longer than your time limit.',
    'rally.plan.issue.long':
        'The slowest team will be out for about {minutes} minutes. Plan a break.',
    'rally.plan.list.title': 'Your rallies',
    'rally.plan.list.new': 'Plan a new rally',
    'rally.plan.list.newBody':
        'Five short questions and you’ll have a suggestion.',
    'rally.plan.list.drafts': 'Not saved yet',
    'rally.plan.list.saved': 'Saved',
    'rally.plan.list.offline': 'You’re offline. This is what’s on this phone.',
    'rally.plan.list.full':
        'You have {n} saved rallies and there’s no room for more. Delete one to plan a new one.',
    'rally.plan.list.changed': 'Changes not saved yet',
    'rally.plan.list.unfinished': 'Some answers are still missing',
    'rally.plan.goneTitle': 'This rally no longer exists',
    'rally.plan.gone': 'You may have deleted it on another device.',
    'rally.plan.mapPlace': 'Map around your meeting place',
    'rally.plan.mapSpot': 'Map around the stop',
    'rally.plan.mapRoute': 'Map with your stops',
    // Ende Planer.
    'rally.meet.card.title': 'Plan a rally with friends',
    'rally.meet.card.body':
        'With a date, a guest list and teams. For a birthday, for example.',
    'rally.meet.next': 'Next',
    'rally.meet.done': 'Done',
    'rally.meet.failed': 'That didn’t work.',
    'rally.meet.plan.title': 'Which rally would you like?',
    'rally.meet.plan.place': '{stations}, meet at {place}',
    'rally.meet.plan.none': 'You need a finished rally for this first.',
    'rally.meet.phones.title': 'Who needs a phone?',
    'rally.meet.phones.team': 'One phone per team',
    'rally.meet.phones.teamBody':
        'Only one phone per team needs FACT. Everyone else just plays along, kids too.',
    'rally.meet.phones.own': 'Everyone with their own phone',
    'rally.meet.phones.ownBody': 'Each person gets FACT and enters the code.',
    'rally.meet.phones.coins':
        'Coins go to whoever plays with their account. With one phone per team, that’s only the account on that phone.',
    'rally.meet.phones.fixed':
        'You can’t change this any more, someone has already joined.',
    'rally.meet.when.title': 'When are you meeting?',
    'rally.meet.when.today': 'Today',
    'rally.meet.when.tomorrow': 'Tomorrow',
    'rally.meet.when.otherDay': 'Another day',
    'rally.meet.when.open': 'Not decided yet',
    'rally.meet.when.clock': 'What time?',
    'rally.meet.when.otherTime': 'Another time',
    'rally.meet.when.noTime': 'Time still open',
    'rally.meet.when.late':
        'Our suggestions for today have already passed. Pick another time or another day.',
    'rally.meet.guests.title': 'Who’s coming?',
    'rally.meet.guests.bodyTeams':
        'First names are enough. FACT uses them to draw the teams. Each team’s phone only sees its own team’s names, and the list is gone after the rally.',
    'rally.meet.guests.bodyLead':
        'First names are enough. FACT uses them to draw the teams. Only you can see the list, and it’s gone after the rally.',
    'rally.meet.guests.bodyOwn':
        'First names are enough. They show you who has joined. Only you can see the list, and it’s gone after the rally.',
    'rally.meet.guests.placeholder': 'Emma',
    'rally.meet.guests.field': 'Names, separated by commas',
    'rally.meet.guests.add': 'Add',
    'rally.meet.guests.count.one': 'One name on the list',
    'rally.meet.guests.count.other': '{n} names on the list',
    'rally.meet.guests.skip': 'Continue without a list',
    'rally.meet.guests.twice':
        '{name} is already there. If two people share a name, add the start of the surname.',
    'rally.meet.guests.full': 'The list holds {n} names at most.',
    'rally.meet.guests.remove': 'Take {name} off the list',
    'rally.meet.guests.none': 'No names yet',
    'rally.meet.teams.title': 'How many teams?',
    'rally.meet.teams.body':
        'About four people per team works well. You can change it until the start.',
    'rally.meet.teams.count.one': 'One team',
    'rally.meet.teams.count.other': '{n} teams in all',
    'rally.meet.name.title': 'What’s your rally called?',
    'rally.meet.name.field': 'Rally name',
    'rally.meet.name.mine': 'Your first name',
    'rally.meet.name.mineHint': 'Everyone who plays can see it.',
    'rally.meet.name.bad': 'The rally can’t be called that.',
    'rally.meet.create': 'Create the rally',
    'rally.meet.fail.plan': 'This rally has just been changed. Pick it again.',
    'rally.meet.fail.errors':
        'Something is still missing from this rally, so it can’t be played yet.',
    'rally.meet.fail.limit':
        'You already have {n} open rallies. Cancel one of them first.',
    'rally.meet.fail.past':
        'That time has already passed at the meeting point. Pick a later one.',
    'rally.meet.fail.notListed':
        'That name isn’t on the list or is already taken. Ask the host.',
    'rally.meet.fail.taken': 'This team already has a phone.',
    'rally.meet.fail.elsewhere':
        'You’re playing in another round right now. Leave that one first.',
    'rally.meet.home.title': 'Your rally',
    'rally.meet.home.guestTitle': 'Your team rally',
    'rally.meet.home.inDays.one': 'In one day',
    'rally.meet.home.inDays.other': 'In {n} days',
    'rally.meet.home.past': 'The date has passed',
    'rally.meet.home.pastBody': 'Pick a new day, or just start now.',
    'rally.meet.home.noDate': 'No date yet',
    'rally.meet.home.at': '{day}, {time}',
    'rally.meet.home.localTime': 'Local time at the meeting point',
    'rally.meet.home.place': 'Meet at {place}',
    'rally.meet.home.open': 'View',
    'rally.meet.home.running': 'Running now',
    'rally.meet.home.leading': 'You’re the host',
    'rally.meet.invite.title': 'Invite the others',
    'rally.meet.invite.teams':
        'Only the people bringing a phone for a team need the code.',
    'rally.meet.invite.own': 'Everyone who plays needs this code.',
    'rally.meet.invite.send': 'Send the invitation',
    'rally.meet.invite.again':
        'FACT doesn’t send reminders. If you change the date, send the invitation again.',
    'rally.meet.share.intro': 'You’re invited: {title}',
    'rally.meet.share.when': 'When: {when}',
    'rally.meet.share.where': 'Where: {place}',
    'rally.meet.share.teams':
        'One phone per team is enough. Are you bringing it? Then get FACT, tap “Play” and then “Join with a code”. The code is {code}.',
    'rally.meet.share.own':
        'Get FACT, tap “Play” and then “Join with a code”. The code is {code}.',
    'rally.meet.row.when': 'Date',
    'rally.meet.row.guests': 'Guest list',
    'rally.meet.row.phones': 'Phones',
    'rally.meet.row.teams': 'Your teams',
    'rally.meet.row.split': 'Team split',
    'rally.meet.row.change': '{label}: {value}. Change',
    'rally.meet.split.title': 'Who goes in which team?',
    'rally.meet.split.draw': 'Draw lots',
    'rally.meet.split.drawBody': 'FACT shuffles everyone at the meeting point.',
    'rally.meet.split.choose': 'Everyone picks their own',
    'rally.meet.split.chooseBody':
        'Anyone who doesn’t pick joins the smallest team.',
    'rally.meet.split.fixed': 'You decide',
    'rally.meet.split.fixedBody':
        'Sort people into teams beforehand or at the meeting point.',
    'rally.meet.split.leadPlays': 'I’m playing too',
    'rally.meet.split.leadPlaysBody':
        'Then you get a team at the start as well.',
    'rally.meet.joined.none': 'Nobody has joined yet',
    'rally.meet.joined.one': 'One phone has joined',
    'rally.meet.joined.other': '{n} phones have joined',
    'rally.meet.go': 'We’re at the meeting point',
    'rally.meet.cancel': 'Cancel the rally',
    'rally.meet.cancelTitle': 'Cancel the rally?',
    'rally.meet.cancelBody':
        'Anyone who has joined will see it the next time they open FACT. The guest list will be deleted.',
    'rally.meet.missing.title': 'Who’s missing?',
    'rally.meet.missing.body':
        'Tap anyone who isn’t here. Everyone else gets a team.',
    'rally.meet.missing.bodyOwn':
        'Anyone who has opened FACT today counts as here. Tap a name if that’s wrong.',
    'rally.meet.missing.all': 'All {n} are here',
    'rally.meet.missing.one': 'One person is here',
    'rally.meet.missing.some': '{n} of {total} are here',
    'rally.meet.missing.notJoined': 'Not joined yet: {names}',
    'rally.meet.missing.few': 'You need at least two people for two teams.',
    'rally.meet.missing.fewTeams':
        'There aren’t enough people for {n} teams. Choose fewer teams.',
    'rally.meet.missing.here': '{name}, here',
    'rally.meet.missing.away': '{name}, missing',
    'rally.meet.missing.draw': 'Draw the teams',
    'rally.meet.split.show': 'On to the teams',
    'rally.meet.split.fit':
        'Not quite right? Tap a person and move them to another team.',
    'rally.meet.split.without': 'No team yet',
    'rally.meet.split.nobody': 'Nobody yet',
    'rally.meet.split.again': 'Draw again',
    'rally.meet.split.againBody':
        'All teams are shuffled again, including anyone you moved yourself.',
    'rally.meet.split.move': 'Where should {name} go?',
    'rally.meet.split.toPhones': 'On to the phones',
    'rally.meet.connect.title': 'One phone for each team',
    'rally.meet.connect.body':
        'In FACT, tap “Play”, then “Join with a code”. After that, each phone picks its team.',
    'rally.meet.connect.waiting': 'Waiting for a phone',
    'rally.meet.connect.ready': 'Phone connected',
    'rally.meet.connect.all': 'All teams are ready',
    'rally.meet.connect.some.one': '{n} of {total} teams has a phone',
    'rally.meet.connect.some.other': '{n} of {total} teams have a phone',
    'rally.meet.connect.mine': 'My phone plays for a team',
    'rally.meet.connect.mineNone': 'None, I’m just hosting',
    'rally.meet.connect.free': 'Disconnect the phone of team {team}?',
    'rally.meet.connect.freeBody':
        'Then another phone can take over for this team. Stops and points stay.',
    'rally.meet.connect.freeYes': 'Disconnect',
    'rally.meet.start': 'Start the rally',
    'rally.meet.start.needNet': 'You need a connection to start.',
    'rally.meet.start.withoutTitle': 'Start without {teams}?',
    'rally.meet.start.withoutPhones':
        'There’s still a phone missing. Anyone in those teams joins the others.',
    'rally.meet.start.withoutPeople': 'Nobody is there yet.',
    'rally.meet.start.withoutYes': 'Start without them',
    'rally.meet.start.wait': 'Wait a bit',
    'rally.meet.start.twoPhones':
        'At least two teams need a phone before you can start.',
    'rally.meet.start.twoPeople':
        'There need to be people in at least two teams before you can start.',
    'rally.meet.and': '{a} and {b}',
    'rally.meet.run.title': 'The rally is on',
    'rally.meet.run.progress': '{done} of {total} stops',
    'rally.meet.run.finished': 'Finished',
    'rally.meet.run.noPhone': 'No phone connected',
    'rally.meet.run.spare':
        'Phone out of battery? Join with this code on another one and pick the team.',
    'rally.meet.guest.hello': 'You’re in, {name}',
    'rally.meet.guest.helloPhone': 'This phone is in',
    'rally.meet.guest.bring':
        'Open FACT again at the meeting point. Then you pick your team here. A full battery helps.',
    'rally.meet.guest.bringOwn':
        'Open FACT again at the meeting point. That tells {lead} you’re there.',
    'rally.meet.guest.meanwhile': 'Until then you can use FACT as usual.',
    'rally.meet.guest.draw': 'The draw is coming up',
    'rally.meet.guest.drawBody':
        'Once {lead} has sorted the teams, you pick yours here.',
    'rally.meet.guest.choose': 'Which team is this phone playing for?',
    'rally.meet.guest.chooseOwn': 'Which team do you want to join?',
    'rally.meet.guest.takenRow': 'Already has a phone',
    'rally.meet.guest.playsFor': 'This phone is playing for',
    'rally.meet.guest.youPlayFor': 'You’re playing for',
    'rally.meet.guest.soon': 'It begins as soon as {lead} starts it.',
    'rally.meet.guest.share': 'Feel free to pass the phone around on the way.',
    'rally.meet.guest.other': 'Pick another team',
    'rally.meet.guest.coins':
        'Facts and coins go to the account signed in on this phone.',
    'rally.meet.guest.noCoins':
        'No account is signed in on this phone. You can still play, you just won’t get coins.',
    'rally.meet.guest.leave': 'Can’t make it',
    'rally.meet.guest.leaveTitle': 'Not playing after all?',
    'rally.meet.guest.leaveBody':
        'Your spot opens up. You can join again with the code.',
    'rally.meet.guest.leaveYes': 'Yes, drop out',
    'rally.meet.guest.host': 'the host',
    'rally.meet.late.title': 'The rally has already started',
    'rally.meet.late.body':
        'Is this phone taking over from another one? Then pick the team.',
    'rally.meet.late.take': 'Take over {team}?',
    'rally.meet.late.takeBody':
        'The other phone has gone quiet. This one carries on with all the points.',
    'rally.meet.late.takeYes': 'Take over',
    'rally.meet.late.active':
        'Another phone is still playing for this team. If it’s broken down, try again in three minutes or ask {lead}.',
    'rally.meet.late.elsewhere': 'Go to the other round',
    'rally.meet.late.replaced': 'Another phone is now playing for your team',
    'rally.meet.late.replacedBody':
        'Want this one to take over again? Then pick your team once more.',
    'rally.meet.late.pick': 'Pick a team',
    'rally.meet.over.gone': 'This rally is gone.',
    'rally.meet.trial.plan': 'Laura’s birthday',
    'rally.meet.trial.invite': 'Get invited to a planned rally',
    'rally.meet.join.phone':
        'This phone plays for a whole team. No name needed, you pick the team next.',
    'rally.meet.join.people':
        'You can join now and play anything else until then.',
    // Unterwegs leiten (R17).
    'rally.lead.minutes': '{n} min',
    'rally.lead.minutesLeft.one': 'One minute left',
    'rally.lead.minutesLeft.other': '{n} minutes left',
    'rally.lead.endsAt': 'Ends at {time}',
    'rally.lead.timeUp': 'Time’s up',
    'rally.lead.noLimit': 'No time limit',
    'rally.lead.noLimitBody':
        'It’s over when everyone has finished or you end the rally.',
    'rally.lead.message': 'Message',
    'rally.lead.close': 'Close a stop',
    'rally.lead.time': 'Time',
    'rally.lead.more': 'More',
    'rally.lead.short': 'This will be tight',
    'rally.lead.shortBody':
        'Going by the plan, there isn’t enough time for {teams}.',
    'rally.lead.shortHelp': 'What can I do?',
    'rally.lead.read.none':
        'No team has read it yet. It shows up as soon as they open FACT.',
    'rally.lead.read.some':
        'Read by {n} of {total} teams. The others will see it as soon as they open FACT.',
    'rally.lead.read.all': 'All the teams have read it.',
    'rally.lead.teams': 'Where the teams are',
    'rally.lead.next': '{progress}, next up: {place}',
    'rally.lead.sign.now': 'Last heard from just now',
    'rally.lead.sign.one': 'Last heard from a minute ago',
    'rally.lead.sign.other': 'Last heard from {n} minutes ago',
    'rally.lead.silent': 'Nothing for {n} minutes',
    'rally.lead.silentBody':
        'The team can keep playing without a connection, their answers will arrive later. If you’re worried, give them a call.',
    'rally.lead.excluded': 'Not on the leaderboard',
    'rally.lead.noMap':
        'FACT never shows you where anyone is. You’ll all see the points together in the finale.',
    'rally.lead.message.title': 'Message to all teams',
    'rally.lead.message.body':
        'It shows up as soon as a team has FACT open. They can’t reply.',
    'rally.lead.message.own': 'Or in your own words',
    'rally.lead.message.send': 'Send',
    'rally.lead.message.quote': '“{text}”',
    'rally.lead.message.sent': 'Your message has been sent',
    'rally.lead.phrase.toFinish': 'Please come to the finish now',
    'rally.lead.phrase.meetingPointMoved':
        'The meeting point has changed, give me a call',
    'rally.lead.phrase.takeBreak':
        'Take a break if you like, there’s plenty of time',
    'rally.lead.phrase.hurryUp': 'Please hurry up a little',
    'rally.lead.phrase.unknown':
        'Your app can’t show this message yet. Update FACT and it will.',
    'rally.lead.close.title': 'Which stop?',
    'rally.lead.close.body':
        'It won’t count for any team, not even for those who’ve already been there. Everyone will be told.',
    'rally.lead.close.none': 'Nobody has been there yet',
    'rally.lead.close.one': 'One team has been there',
    'rally.lead.close.other': '{n} teams have been there',
    'rally.lead.close.all': 'Everyone has been there',
    'rally.lead.close.closed': 'Already closed',
    'rally.lead.close.ask': 'Close {place}?',
    'rally.lead.close.askPoints':
        'Points from there are gone, for {teams} too.',
    'rally.lead.close.askEnd':
        'After that no team has anything left to do, and the finale starts.',
    'rally.lead.close.askFinal': 'You can’t undo this.',
    'rally.lead.close.yes': 'Close it',
    'rally.lead.close.done': '{place} is closed',
    'rally.lead.time.fine':
        'Going by the plan, there’s enough time for everyone.',
    'rally.lead.time.auto': 'When it’s up, the finale starts on its own.',
    'rally.lead.time.add': 'Add {n} minutes',
    'rally.lead.time.addBody':
        'It then ends at {time}. All the teams will be told.',
    'rally.lead.time.max': 'You’ve added time twice, that’s the limit.',
    'rally.lead.time.added': 'It now ends at {time}',
    'rally.lead.time.closeBody':
        'Saves a walk for everyone who still has to go there',
    'rally.lead.time.call': 'Call everyone to the finish',
    'rally.lead.time.callBody':
        'Sends everyone “Please come to the finish now”',
    'rally.lead.end': 'Go to the finale',
    'rally.lead.endTitle': 'Go to the finale now?',
    'rally.lead.endBody':
        'Playing stops for everyone and you reveal the result',
    'rally.lead.points': 'Change points',
    'rally.lead.pointsBody':
        'The team is told right away, the others see it in the finale.',
    'rally.lead.exclude': 'Take off the leaderboard',
    'rally.lead.excludeBody':
        'They keep playing but won’t get a place. They’re told right away.',
    'rally.lead.readmit': 'Put back on the leaderboard',
    'rally.lead.readmitBody': 'Everything counts as before.',
    'rally.lead.freeBody': 'If another one should take over for this team',
    'rally.lead.free': 'Disconnect the phone',
    'rally.lead.entries': 'What you’ve changed',
    'rally.lead.undo': 'Undo',
    'rally.lead.undoOf': 'Undo {entry}',
    'rally.lead.points.title': 'Points for {team}',
    'rally.lead.points.less': '{n} less',
    'rally.lead.points.more': '{n} more',
    'rally.lead.points.plus.one': '{n} point added',
    'rally.lead.points.plus.other': '{n} points added',
    'rally.lead.points.minus.one': '{n} point taken off',
    'rally.lead.points.minus.other': '{n} points taken off',
    'rally.lead.points.why': 'Why? Everyone will read this in the finale.',
    'rally.lead.points.own': 'Or another reason',
    'rally.lead.points.save': 'Save',
    'rally.lead.points.saved': 'Saved',
    'rally.lead.reason.closed': 'Stop was closed off',
    'rally.lead.reason.taxi': 'Took a taxi',
    'rally.lead.reason.costume': 'Best costume',
    'rally.lead.reason.question': 'The question was wrong',
    'rally.lead.reason.undo': 'Undone',
    'rally.lead.spare': 'Connect a spare phone',
    'rally.lead.spareBody': 'If a team’s battery has run out',
    'rally.lead.join': 'Bring someone else in',
    'rally.lead.joinBody': 'With the code they can still join',
    'rally.lead.leads': 'Who’s leading with you?',
    'rally.lead.leads.row': 'Game leads',
    'rally.lead.leads.onlyMe': 'Just you',
    'rally.lead.leads.body':
        'Up to three of you can lead. Anyone who does can do everything you can, and sees the guest list too.',
    'rally.lead.leads.host': 'Set up the rally',
    'rally.lead.leads.leads': 'Leading too',
    'rally.lead.leads.nobody':
        'Nobody else is here yet. Anyone who should lead with you joins with the code first.',
    'rally.lead.leads.phone': 'Phone of team {team}',
    'rally.lead.leads.loose': 'Phone without a team',
    'rally.lead.leads.ask': 'Should {name} lead with you?',
    'rally.lead.leads.askPhone': 'Lead with this phone too?',
    'rally.lead.leads.askBody':
        'That includes changing points and ending the rally. The phone has to be signed in to a FACT account.',
    'rally.lead.leads.yes': 'Yes, lead too',
    'rally.lead.leads.stop': 'Stop leading?',
    'rally.lead.leads.stopBody': 'Playing goes on as before.',
    'rally.lead.leads.stopYes': 'Stop leading',
    'rally.lead.open': 'Lead the rally',
    'rally.lead.back': 'To the game',
    'rally.lead.fail.account':
        'That phone isn’t signed in to an account. You need one to lead.',
    'rally.lead.fail.leads': 'No more than three people can lead.',
    'rally.lead.fail.entries': 'That’s the limit for this rally.',
    'rally.lead.fail.text':
        'This text won’t work. It may contain a word FACT doesn’t allow.',
    'rally.lead.fail.final': 'The rally is over and the result is final.',
    'rally.lead.fail.notLead': 'You’re no longer leading this rally.',
    'rally.lead.erase': 'Delete the rally',
    'rally.lead.erase.title': 'Delete it for everyone?',
    'rally.lead.erase.body':
        'The result and the guest list disappear on every phone. The coins stay. If you do nothing, FACT deletes everything after 30 days.',
    'rally.lead.erase.yes': 'Delete for everyone',
    'rally.news.message': 'Message from {name}',
    'rally.news.messageLead': 'Message from the game lead',
    'rally.news.time': 'You’ve got more time',
    'rally.news.closed': 'Stop closed',
    'rally.news.closedBody': '{place} is closed and doesn’t count for anyone.',
    'rally.news.excluded': 'You’re not on the leaderboard',
    'rally.news.excludedBody':
        'Do keep playing. You won’t get a place, but nothing changes about your coins.',
    'rally.news.readmitted': 'You’re back on the leaderboard',
    'rally.news.readmittedBody': 'Everything counts as before.',
    'rally.news.back': 'Back on the leaderboard',
    'rally.news.read': 'Got it',
    'rally.news.arrived': 'News from the game lead',
    'rally.notice.closed':
        '{place} is closed. Your answer there no longer counts.',
    'rally.score.closed': 'Closed',
    'rally.score.others': 'You’ll see the other teams’ points in the finale.',
    'rally.lead.trial.later': 'Skip ahead 20 minutes',
    'rally.lead.trial.quiet': 'One team loses its connection',
    'rally.lead.trial.loud': 'The team is back online',
    // Das Finale (R18).
    'rally.reveal.title': 'The finale',
    'rally.reveal.estimate': 'Estimate',
    'rally.reveal.places': 'Award ceremony',
    'rally.reveal.here': 'Everyone here?',
    'rally.reveal.soon': 'Results coming up',
    'rally.reveal.open.one': 'One estimate is still open',
    'rally.reveal.open.other': '{n} estimates are still open',
    'rally.reveal.open.none': 'The award ceremony is next',
    'rally.reveal.follows': 'Your phone follows when {lead} moves on',
    'rally.reveal.leadBody':
        'You move things along and every phone follows. You can still change points until the award ceremony starts.',
    'rally.reveal.points': '{points} so far.',
    'rally.reveal.pointsAnd.one':
        '{points} so far. The estimate is still to come.',
    'rally.reveal.pointsAnd.other':
        '{points} so far. The estimates are still to come.',
    'rally.reveal.byLead': 'The game lead ended the game.',
    'rally.reveal.go.estimate': 'Show the estimate',
    'rally.reveal.go.next': 'Next estimate',
    'rally.reveal.go.value': 'And the answer is…',
    'rally.reveal.go.places': 'On to the awards',
    'rally.reveal.go.place': 'Next place',
    'rally.reveal.go.winner': 'Show the winners',
    'rally.reveal.go.end': 'End the rally',
    'rally.reveal.skip': 'Skip to the result',
    'rally.reveal.skip.title': 'Skip the finale?',
    'rally.reveal.skip.body':
        'Everyone will see the result right away. You can’t undo this.',
    'rally.reveal.skip.yes': 'Skip',
    'rally.reveal.at': 'Estimate at {place}',
    'rally.reveal.atOf': 'Estimate {n} of {total}, {place}',
    'rally.reveal.guesses': 'Here’s what the teams guessed.',
    'rally.reveal.noGuess': 'No team made a guess here.',
    'rally.reveal.noGuessOf': 'No guess from {teams}',
    'rally.reveal.off': 'off by {n}',
    'rally.reveal.exact': 'Spot on',
    'rally.reveal.you': '{team} (you)',
    'rally.reveal.backToFront': 'From last place to first.',
    'rally.reveal.secret': 'Still a secret',
    'rally.reveal.secretRange': 'Places 1 to {n}',
    'rally.reveal.winner': 'The winners',
    'rally.reveal.tie': 'Tied for first place',
    'rally.reveal.nobody': 'No winner this time',
    'rally.reveal.nobodyBody': 'None of the teams is on the leaderboard.',
    'rally.reveal.faster': 'Same points, but faster',
    'rally.reveal.said': 'Place {rank}: {team}, {points}',
    'rally.reveal.leaveBody':
        'The finale goes on without you. You keep your coins, and you’ll see the result here once everything is revealed.',
    'rally.reveal.offline':
        'No connection. This picks up again once you’re back online.',
    'rally.reveal.silent':
        'We haven’t heard from {lead} in a while. You can move things along, and every phone follows.',
    'rally.reveal.changePoints': 'For which team?',
    'rally.reveal.own.title': 'Your rally’s results are coming up',
    'rally.reveal.own.body': 'You’re about to find out who won.',
    'rally.reveal.own.action': 'Go to the finale',
    'rally.guess.label': 'Your number',
    'rally.guess.rule':
        'You get one guess. The finale shows how close you were.',
    'rally.guess.unreadable':
        'Just a number, please, with up to three decimals.',
    'rally.guess.done': 'Your guess is in',
    'rally.guess.later': 'The finale shows how close you were.',
    'rally.guess.yours': 'Your guess',
    'rally.score.guessed': 'Guess made',
    'rally.score.visited': 'been there',
    'rally.own.note': 'A message for you',
    'rally.own.writtenInGerman': 'Written in German',
    'rally.own.writtenInEnglish': 'Written in English',
    'rally.own.report': 'Report this text',
    'rally.own.reportName': 'the text at “{place}”',
    'rally.own.later': 'You’ll see the right answer after the rally.',
    'rally.own.solution': 'Correct answer: {answer}',
    'rally.own.solution.range': '{n}, give or take {range}',
    'rally.visit.body': 'Nothing to solve here.',
    'rally.visit.empty':
        'Nothing to solve here. Have a look around, then move on.',
    'rally.late.note': 'Stop {n}: there’s a message for you',
    'rally.late.read': 'Read it',
    'rally.result.noQuestion': 'A stop without a question',
    'rally.late.guessed': 'Stop {n}: your guess has arrived',
    'rally.done.planned':
        'The finale starts once every team is done. Stay close by.',
    'rally.done.plannedWaiting':
        'Your last answers are still waiting for a connection. They count if they arrive before the finale.',
    'rally.reward.notPlaying':
        'You led the rally and didn’t play yourself. Coins are for playing.',
    'rally.reward.placesOpen':
        'You could open these questions from anywhere. You only get coins when you have to go to the places.',
    'rally.reward.tooFewFact':
        'You get coins once your team has answered {n} FACT puzzles. Questions written by the game lead don’t count.',
    'rally.reward.phoneOnly':
        'You get them because you played with your account. Teammates without a phone don’t get any.',
    'rally.result.answers': 'The answers',
    'rally.result.knew.one': '{n} of {total} teams got it right',
    'rally.result.knew.other': '{n} of {total} teams got it right',
    'rally.result.knewNone': 'No team got it right',
    'rally.result.closed': 'Closed, doesn’t count for anyone',
    'rally.result.best': 'Closest: {teams}',
    'rally.result.own': 'You: {text}',
    'rally.result.noSolutions':
        'FACT doesn’t give away answers a team didn’t find. Anyone can still try on their own at the place.',
    'rally.lead.endAsk.body':
        'Playing then stops for everyone. Open stops no longer count.',
    'rally.lead.endAsk.onWay': 'Still on the way: {teams}.',
    'rally.lead.endAsk.silent':
        'Not online for a while: {teams}. Answers still waiting there would arrive too late.',
    'rally.trial.estimate': 'How many steps did Mia take yesterday?',
    'rally.trial.question': 'What’s the name of the app you’re playing with?',
    'rally.trial.words':
        'Nothing to solve here. Take a photo of your team and move on.',
    'rally.trial.note': 'Nicely done! Next up: a wild guess.',
    // Ende geplante Runde.
    'rally.round.loading': 'Loading your round…',
    'rally.round.needsNet': 'Your round will show up as soon as you’re online.',
    'rally.round.retry': 'Try again',
    'rally.round.none': 'You’re not in a round right now.',
    'rally.sync.offline':
        'No connection. Keep playing, your answers will be sent later.',
    'rally.sync.off':
        'Rounds with friends aren’t available right now. Check back later.',
    'rally.sync.refreshing': 'updating',
    'rally.sync.update': 'Please update FACT to keep playing.',
    'rally.time.left': '{n} min left',
    'rally.time.seconds': '{time} left',
    'rally.time.five': '5 minutes left',
    'rally.way.cannotReach': 'We can’t get there',
    'rally.way.cannotBody':
        'You’re there but your phone hasn’t noticed? Open the question yourselves. If the place is closed, skip it.',
    'rally.way.cannotBodyNoQuestion':
        'You’re there but your phone hasn’t noticed? Open the stop yourselves. If the place is closed, skip it.',
    'rally.way.hintNoQuestion':
        'Walk to the spot on the map. The stop opens once you’re less than {r} m away.',
    'rally.way.reportedNote':
        'If you open more than half of the stops this way, there’s no bonus.',
    'rally.way.skip': 'Skip this stop',
    'rally.way.skipBody':
        'You won’t get any points for this stop. That goes for your whole team.',
    'rally.way.locationOff':
        'Your location is off. Turn it on and the questions open by themselves.',
    'rally.way.locationAsk':
        'With your location, the questions open by themselves. Your friends can’t see it.',
    'rally.way.mapsFailed': 'Couldn’t open the maps app.',
    'rally.way.openSettings': 'Open settings',
    'rally.sent.title': 'Your answer is waiting for a connection',
    'rally.sent.body':
        'It’ll be sent automatically. Feel free to move on. The result will follow.',
    'rally.sent.secondTry':
        'If it was wrong, your second try expires once you reach the next stop.',
    'rally.late.right': 'Stop {n}: correct!',
    'rally.late.wrong': 'Stop {n}: not quite',
    'rally.late.open': 'Stop {n} wasn’t right yet. You can try again.',
    'rally.late.show': 'Show',
    'rally.late.back': 'Back to the question',
    'rally.answer.mateWrong': '{name} answered “{answer}”. That wasn’t it.',
    'rally.answer.wrong': '“{answer}” wasn’t it.',
    'rally.answer.giveUp': 'Move on without a second try',
    'rally.answer.lapsed': 'You didn’t use your second try.',
    'rally.answer.inFact': 'You’ll find out more in the story.',
    'rally.answer.toResult': 'See the result',
    'rally.hint.offline': 'You need a connection for the hint.',
    'rally.notice.faster':
        '{name} was faster. {name}’s answer counts for your team.',
    'rally.notice.ownPhone':
        'Your other phone had already answered. That one counts.',
    'rally.notice.movedOn':
        'Stop {n}: your team had already moved on. Your answer no longer counts.',
    'rally.notice.notReadable':
        'Stop {n}: this one needed a number. The answer doesn’t count, but it didn’t cost you a try either.',
    'rally.notice.tooLate':
        'One answer arrived after the end. It no longer counts.',
    'rally.notice.lost':
        'We couldn’t hand in one of your answers. It doesn’t count.',
    'rally.notice.ok': 'Got it',
    'rally.failure.offline': 'No connection. Try again in a moment.',
    'rally.map.offline': 'Without a connection, the map often stays empty.',
    'rally.last.body':
        'The last answers are still coming in. Your result will be here in a moment.',
    'rally.last.offline': 'Your result will show up as soon as you’re online.',
    'rally.done.title': 'All stops done!',
    'rally.done.body':
        'The result is final once the other team is done or time runs out.',
    'rally.done.waiting':
        'Your last answers are still waiting for a connection. Then you’ll see the result.',
    'rally.done.finished': 'done',
    'rally.leave.body':
        'Your team keeps playing without you. With the code you can come back until the end.',
    'rally.leave.lastOfTeam':
        'There’s nobody else left on your team. If you leave, it won’t answer any more questions.',
    'rally.leave.last':
        'You’re the only one left. If you leave, the round is over.',
    'rally.end.button': 'End the round',
    'rally.end.title': 'End the round for everyone?',
    'rally.end.body':
        'Everyone will see the result. Open stops no longer count.',
    'rally.end.confirm': 'End it',
    'rally.end.cancel': 'Keep playing',
    'rally.score.stations': 'Your stops',
    'rally.score.open': 'open',
    'rally.score.skipped': 'skipped',
    'rally.score.wrong': 'wrong',
    'rally.score.waiting': 'waiting for a connection',
    'rally.fact.collected': 'Already in your travel book',
    'rally.fact.archived': 'This story is no longer available.',
    'rally.fact.guest': 'With an account you can collect this story.',
    'rally.fact.offline': 'The story will show up as soon as you’re online.',
    // Das Ergebnis der Runde (P126, R6).
    'rally.end.timeUp': 'Time ran out.',
    'rally.end.byLead': 'The round was ended early.',
    'rally.end.stats.answered': 'Answered',
    'rally.speed.notFinished':
        'You only get the finish bonus once every stop is done.',
    'rally.speed.skipped':
        'You can skip one stop at most if you want the finish bonus.',
    'rally.speed.tooManyReported':
        'No finish bonus, because you opened more than half of the stops with “We’re here”.',
    'rally.speed.tooFast':
        'Nobody walks that fast, so there was no finish bonus.',
    'rally.cancelled.title': 'This round isn’t happening',
    'rally.cancelled.byLead': 'It was cancelled.',
    'rally.cancelled.expired': 'Nobody started it in time.',
    'rally.reward.coins.one': '+1 coin',
    'rally.reward.coins.other': '+{n} coins',
    'rally.reward.paid': 'The bonus for your round is in your account.',
    'rally.reward.claiming': 'The bonus for your round is being added.',
    'rally.reward.waiting':
        'The bonus for your round will be added once you’re online.',
    'rally.reward.later':
        'You’ll get the bonus for your round when you open FACT again later.',
    'rally.reward.none': 'No coins this time',
    'rally.reward.left': 'You left before the end.',
    'rally.reward.alone':
        'You get coins when at least two people are still in at the end.',
    'rally.reward.tooFew':
        'You get coins once your team has answered {n} stops.',
    'rally.reward.tooManyReported':
        'You opened more than half of the stops with “We’re here”.',
    'rally.reward.joinedLate':
        'Your team was already halfway through when you joined.',
    'rally.reward.alreadyToday':
        'There’s one bonus a day, and you already had it that day.',
    'rally.reward.guestTitle': 'Coins come with an account',
    'rally.reward.guestBody':
        'With an account you’ll collect stories and coins next time.',
    // Der Rundgang (P125).
    'walk.wish.title': 'What are you in the mood for?',
    'walk.wish.highlights': 'Highlights',
    'walk.wish.all': 'Everything',
    'walk.noTours': 'There are no tours here yet.',
    'walk.allKnown': 'You already know every story here.',
    'walk.almostAllKnown': 'You already know almost every story here.',
    'walk.elsewhere': 'Somewhere else',
    'walk.retry': 'Try again',
    'walk.start.here': 'Right where I am',
    'walk.start.highlights': 'Right among the highlights',
    'walk.start.onFoot.one': '{n} minute on foot',
    'walk.start.onFoot.other': '{n} minutes on foot',
    'walk.start.away': '{distance} from you',
    'walk.start.elsewhereSub': 'Search or point on the map',
    'walk.start.onMap': 'Choose on the map',
    'walk.start.searchTitle': 'Where would you like to start?',
    'walk.start.pinTitle': 'Point to your start',
    'walk.around.many': 'Many stories around here',
    'walk.around.some': 'Some stories around here',
    'walk.around.few': 'Few stories around here',
    'walk.around.none': 'No stories around here',
    'walk.time.title': 'How much time do you have?',
    'walk.time.unit': 'minutes',
    'walk.time.spoken': '{minutes}, {stops}, {distance}',
    'walk.tooShort.now': '{n} minutes is too short for a tour here.',
    'walk.filled': '{matching} and {others} along the way.',
    'walk.filled.highlights.one': '{n} highlight',
    'walk.filled.highlights.other': '{n} highlights',
    'walk.filled.matching.one': '{n} matching story',
    'walk.filled.matching.other': '{n} matching stories',
    'walk.filled.others.one': '{n} other story',
    'walk.filled.others.other': '{n} other stories',
    'walk.filled.none':
        'None of that is on the way here, but {n} other stories are.',
    'walk.overview.topics': 'Topics',
    'walk.overview.start': 'Start',
    'walk.overview.time': 'Time',
    'walk.overview.stops': 'Stops',
    'walk.stops.highlight': 'Highlight',
    'walk.stops.least': 'At least three stops stay in.',
    'walk.map.city': 'Map with the stories of the city',
    'walk.map.start': 'Map around your start',
    'walk.map.route': 'Map with your route',
    'walk.minutes': '{n} minutes',
    'walk.replan': 'Plan again',
    'walk.replanAsk':
        'Plan again? You will lose the changes you made to your stops.',
    'walk.keepStops': 'Keep my stops',
    'walk.loading': 'Loading stories…',
    'walk.loadFailed': 'The stories won\'t load right now.',
    'walk.tooFew': 'There are too few stories here yet. Choose another start.',
    'walk.tooShort':
        '{n} minutes is too short for a tour here. {from} minutes is enough.',
    'walk.short': 'Your choice is good for {n} minutes here at most.',
    'walk.matches': '{n} of {total} stops match {topics}.',
    'walk.start.title': 'Where do you start?',
    'walk.start.imprecise': 'Your location isn\'t precise enough right now.',
    'walk.start.share': 'Share my location',
    'walk.start.off': 'Location is turned off.',
    'walk.start.settings': 'Open settings',
    'walk.start.useHere': 'Start here',
    'walk.start.moveMap': 'Move the map until the flag is on your start.',
    'walk.note.proposal':
        'This route is a suggestion. Watch out for traffic and paths.',
    'walk.note.meters': 'Distances are estimated from straight lines.',
    'walk.note.onFoot': 'Distance and time are for the real walking route.',
    'walk.note.longer':
        'On foot this takes about {n} minutes longer than you wanted. Remove '
        'stops if you want it shorter.',
    'walk.note.open':
        'Keep the app open while you walk, or the stories won\'t pop up.',
    'walk.stopsGone': 'Some stories are gone. We updated your route and time.',
    'walk.allCollected':
        'You already had all of those stops. Here\'s a new route.',
    'walk.collected.one': 'You already have {n} stop, so the route is shorter.',
    'walk.collected.other':
        'You already have {n} stops, so the route is shorter.',
    'walk.go': 'Start walking',
    'walk.away':
        'The start is {distance} away. We\'ll head straight for the first stop.',
    'walk.tooFar':
        'The start is {distance} away. You can set off within 10 km.',
    'walk.replanHere': 'Plan a tour here',
    'walk.needsLocation': 'We need your location to set off.',
    'walk.searching': 'Finding your location',
    'walk.startTour': 'Start tour',
    'walk.endTour': 'End tour',
    'walk.endTourAsk': 'End your tour?',
    'walk.toGoal': 'To the finish',
    'walk.doneAtGoal': 'You\'re at the finish.',
    'walk.goalAnnounce': 'You\'re at the finish',
    'walk.sealed': 'Opens when you get there',
    'walk.sealedSpoken': 'Stop {n}. Opens when you get there',
    'walk.readAnyway': 'Read it anyway',
    'walk.oneAtATime': 'You can only do one tour at a time.',
    'walk.stop': 'Stop {n} of {total}',
    'walk.detour': 'Detour on the way',
    'walk.resume': 'Picking up at stop {n} of {total}',
    'walk.row': 'Stop {n}: {category}, {distance}',
    'walk.direction': '{distance}, {direction}',
    'walk.collect': 'Collect',
    'walk.skip': 'Skip',
    'walk.skipAria': 'Skip stop {n}',
    'walk.unskip': 'Bring back',
    'walk.unskipAria': 'Bring back stop {n}',
    'walk.reached': 'done',
    'walk.skipped': 'skipped',
    'walk.gone': 'no longer there',
    'walk.allStops': 'All stops',
    'walk.fewerStops': 'Hide stops',
    'walk.end': 'End tour',
    'walk.endAsk': 'End your tour?',
    'walk.goOn': 'Keep walking',
    'walk.toStart': 'Back to the start',
    'walk.toStartSub': 'All your stops are done.',
    'walk.endHere': 'Finish here',
    'walk.done': 'You made it!',
    'walk.doneSub': 'You\'re back where you started.',
    'walk.showResult': 'See your result',
    'walk.stillGoing': 'You started this tour over a day ago. Keep walking?',
    'walk.storiesGone': 'These stories are gone.',
    'walk.waiting': 'Your tour is waiting for a connection.',
    'walk.result.title': 'Your tour',
    'walk.result.stops': 'stops',
    'walk.result.detours.one': 'detour',
    'walk.result.detours.other': 'detours',
    'walk.result.walked': 'walked',
    'walk.result.time': 'planned {n} min',
    'walk.result.minutes': '{n} min',
    'walk.result.about': 'about {distance}',
    'walk.result.ofTotal': '{n} of {total}',
    'walk.reachedAnnounce': 'Stop {n} of {total} done',
    'walk.homeAnnounce': 'You\'re back at the start',
    'walk.huntAsk': 'You can\'t do a hunt and a tour at the same time.',
    'steps.progress': 'Question {n} of {total}',
    'daily.circle.intro': "There's a new story here every morning. Tap it!",
    'daily.circle.label': 'Story of the day, {month} {day}',
    'daily.circle.months':
        'January February March April May June July August September October November December',
    // P141: die Seite der Redaktion.
    'editorial.title': 'Editors',
    'editorial.loading': 'Loading stories',
    'editorial.loadFailed': "We couldn't load the stories.",
    'editorial.failed.title': "This isn't working right now",
    'editorial.retry': 'Try again',
    'editorial.leave': 'Back to profile',
    'editorial.noAccount.title': 'Please sign in',
    'editorial.noAccount.body':
        "This page is for our editors. You'll need your account.",
    'editorial.refusal.notAllowed.title': 'This is for our editors',
    'editorial.refusal.notAllowed':
        "Your account isn't on the team, or isn't any more.",
    'editorial.refusal.notAvailableYet.title': 'Not switched on yet',
    'editorial.refusal.notAvailableYet':
        "The server can't hand out the stories yet. They'll show up here once it can.",
    'editorial.card.waiting.one': '{n} story is waiting',
    'editorial.card.waiting.other': '{n} stories are waiting',
    'editorial.card.oldest': 'The oldest has been waiting {since}',
    'editorial.card.none': 'Nothing is waiting for you right now.',
    'editorial.sinceToday': 'since today',
    'editorial.since.one': 'since yesterday',
    'editorial.since.other': 'for {n} days',
    'editorial.waiting.one': '{n} story is waiting',
    'editorial.waiting.other': '{n} stories are waiting',
    'editorial.intro':
        'One at a time, oldest first. You can stop whenever you like.',
    'editorial.begin': 'Start',
    'editorial.continue': 'Carry on',
    'editorial.checkAgain': 'Check again',
    'editorial.empty.title': 'All caught up',
    'editorial.empty.body': 'No story is waiting right now.',
    'editorial.empty.taken.one': "You've taken one that still needs something.",
    'editorial.empty.taken.other':
        "You've taken {n} that still need something.",
    'editorial.all': 'See all',
    'editorial.all.taken.one': "You've already taken one of them",
    'editorial.all.taken.other': "You've already taken {n} of them",
    'editorial.all.fresh': 'Still to read',
    'editorial.all.takenTitle': 'Taken, but not finished',
    'editorial.decided': 'Recent decisions',
    'editorial.decided.sub': 'Since you opened the app',
    'editorial.untitled': 'Untitled',
    'editorial.gone.title': 'This story is no longer open',
    'editorial.gone.body':
        'Someone else has already decided, or it was withdrawn.',
    'editorial.gone.next': 'Next',
    'editorial.left': '{n} left to read',
    'editorial.later': 'Later',
    'editorial.laterBatch': 'Later, all in one go',
    'editorial.giveBack': 'Send back',
    'editorial.take': 'Take it',
    'editorial.source': 'Source',
    'editorial.source.none': 'Not given',
    'editorial.author': 'Told by {name}',
    'editorial.author.none': 'Prefers to stay anonymous',
    'editorial.place': 'Name of the spot',
    'editorial.place.show': 'Show it with the story',
    'editorial.nearby': 'Already nearby',
    'editorial.nearby.failed': "The text can't be loaded right now.",
    'editorial.second':
        'This is a new version of a story that was sent back before.',
    'editorial.secondWith': 'A new version. It was sent back with: “{reason}”',
    'editorial.remark.unreadable':
        "Part of this story can't be read. You can only send it back.",
    'editorial.remark.published':
        "It wants to change a story that's already on the map. That isn't possible yet, you can only send it back.",
    'editorial.remark.noCity':
        "None of our cities is close by, so it can't go on the map yet.",
    'editorial.remark.mine':
        "You wrote this one yourself. It's best to let someone else decide.",
    'editorial.remark.nearby':
        "There's already a story right next to it. Is it the same one?",
    'editorial.remark.phone': "There's a phone number in it.",
    'editorial.remark.mail': "There's an email address in it.",
    'editorial.remark.link': "There's a link in the text.",
    'editorial.remark.otherCity':
        "The spot belongs to {city}. That's where it will appear.",
    'editorial.remark.noSource':
        "It doesn't say where the story comes from. If you take it, you'll add that.",
    'editorial.back.title': 'What should they know?',
    'editorial.back.intro': "They'll read exactly what you write here.",
    'editorial.back.field': 'Your note to them',
    'editorial.back.again':
        "They can change the story and send it again. There's no final no yet.",
    'editorial.back.send': 'Send back',
    'editorial.back.more': 'Tell us more',
    'editorial.back.more.text':
        'Great start! Tell us when it happened and who was there.',
    'editorial.back.source': 'How do you know?',
    'editorial.back.source.text':
        'How do you know this? Add a short note, even “from my grandma” is fine.',
    'editorial.back.privacy': 'Private details',
    'editorial.back.privacy.text':
        "Please take out the full name and contact details. Then we'd love to have it.",
    'editorial.back.known': 'Already there',
    'editorial.back.known.text':
        "This story is already on the map here. Do you know something that's missing from it?",
    'editorial.back.place': 'Wrong spot',
    'editorial.back.place.text':
        'The balloon is in the wrong place. Please move it to where it happened.',
    'editorial.back.ad': 'Advertising',
    'editorial.back.ad.text':
        'This is advertising. Only stories about the place go on the map.',
    'editorial.category.title': 'Which balloon fits?',
    'editorial.category.change': 'Pick another balloon',
    'editorial.language.de': 'German',
    'editorial.language.en': 'English',
    'editorial.translate.title': 'Now in {language}',
    'editorial.translate.intro':
        'A story needs both languages to go on the map.',
    'editorial.translate.step1':
        'Copy the original. Title, story and source go together.',
    'editorial.translate.step2':
        'Translate it to {language} in your translation app. Leave the numbers in brackets.',
    'editorial.translate.step3': 'Copy the translation and paste it here.',
    'editorial.translate.copy': 'Copy original',
    'editorial.translate.copied': 'Copied',
    'editorial.translate.paste': 'Paste translation',
    'editorial.translate.write': "I'd rather write it",
    'editorial.paste.empty': 'Nothing copied yet.',
    'editorial.paste.same':
        "That's still the original. Translate it first, then copy the translation.",
    'editorial.paste.unsplit':
        'The numbers in brackets are missing, so everything went into the story. Please move the title up.',
    'editorial.compare.title': 'Does it sound right?',
    'editorial.compare.intro':
        'Original on top, {language} below. Tap to change anything.',
    'editorial.wording.title': 'Fix the text',
    'editorial.wording.intro':
        'Small things like typos. If something is missing, send it back instead.',
    'editorial.wording.source':
        "Where does the story come from? Without a source it can't go on the map.",
    'editorial.field.title': 'Title',
    'editorial.field.body': 'Story',
    'editorial.field.source': 'Source',
    'editorial.field.sourceEmpty': 'If left empty, the original is shown.',
    'editorial.fits': 'Looks good',
    'editorial.lastLook.title': "How it'll look on the map",
    'editorial.fix': 'Fix',
    'editorial.unfinished': 'Something is still missing from the text.',
    'editorial.tooLong':
        'One of the texts is too long for the map. Please shorten it.',
    'editorial.quality.title': 'How often should tours and hunts stop here?',
    'editorial.quality.1': 'Rarely',
    'editorial.quality.2': 'Sometimes',
    'editorial.quality.3': 'Often',
    'editorial.publish': 'Put it on the map',
    'editorial.undo': 'Undo',
    'editorial.look': 'View',
    'editorial.held.approve': '“{title}” is about to go on the map.',
    'editorial.held.back': '“{title}” is about to be sent back.',
    'editorial.held.failed':
        "“{title}” didn't go through. Everything is still here.",
    'editorial.held.gone':
        'Someone else got to “{title}” first, or it was withdrawn.',
    'editorial.state.approve.held': 'About to go on the map',
    'editorial.state.approve.sending': 'Sending',
    'editorial.state.approve.done': 'On the map',
    'editorial.state.back.held': 'About to be sent back',
    'editorial.state.back.sending': 'Sending',
    'editorial.state.back.done': 'Sent back',
    'editorial.failure.offline':
        "Didn't go through. Try again when you're online.",
    'editorial.failure.unexpected':
        'Something went wrong on the server. Please try again.',
    'editorial.failure.notAllowed':
        "The server said no. Your account isn't an editor right now.",
    'editorial.failure.notAvailableYet': "The server can't do this yet.",
    'editorial.failure.gone':
        'Already decided or withdrawn. Nothing from you was saved.',
    'editorial.failure.tooFar': 'The spot is too far from the city.',
    'editorial.failure.incomplete':
        'The server is missing something. Check that both languages and the source are there.',
    'editorial.failure.refused':
        "The server won't accept it like this. Open it and take another look.",
    'editorial.sendAgain': 'Send again',
    'editorial.reopen': 'Open again',
    'editorial.photo.row': 'Photo',
    'editorial.photo.row.open': 'Not decided yet',
    'editorial.photo.row.texts': 'Still needs a description',
    'editorial.photo.row.take': 'Goes on the map too',
    'editorial.photo.row.refuse': 'Left out: {reason}',
    'editorial.photo.row.later': 'Will be checked later',
    'editorial.photo.unknown':
        'We can’t tell right now whether there’s a photo. If there is one, it’ll be on the overview later.',
    'editorial.photo.title': 'Does the photo work?',
    'editorial.photo.intro':
        'Zoom in. Can you recognize anyone or read a license plate?',
    'editorial.photo.refuse': 'Leave it out',
    'editorial.photo.later': 'Photo later',
    'editorial.photo.label': 'Photo for the story',
    'editorial.photo.loading': 'Loading the photo',
    'editorial.photo.failed':
        'The photo won’t load right now. You can’t take it without seeing it.',
    'editorial.photo.missing':
        'The photo can’t be opened. It may have just been removed.',
    'editorial.photo.gone.title': 'The photo is gone',
    'editorial.photo.gone.body':
        'It was removed, or someone else got to it first.',
    'editorial.photo.unknownStory':
        'The server doesn’t say which story it belongs to yet. If you’re not sure about the place, leave it for now.',
    'editorial.photo.texts.title': 'What does it show?',
    'editorial.photo.texts.intro':
        'This is for people who can’t see the photo. One sentence is enough.',
    'editorial.photo.texts.same': 'That’s the same sentence as the German one.',
    'editorial.photo.text.de': 'In German',
    'editorial.photo.text.en': 'In English',
    'editorial.photo.show': 'Show the photo',
    'editorial.photo.why': 'Why not?',
    'editorial.photo.why.intro':
        'The person will see the reason with their story.',
    'editorial.photo.whyRemove': 'Why does it have to go?',
    'editorial.photo.whyRemove.intro':
        'Once a photo is removed, it’s gone for good. The person will see the reason.',
    'editorial.photo.reason.person': 'Someone can be recognized',
    'editorial.photo.reason.plate': 'Readable license plate',
    'editorial.photo.reason.wrongPlace': 'Not this place',
    'editorial.photo.reason.notOwn': 'Not their own photo',
    'editorial.photo.reason.blurry': 'Blurry',
    'editorial.photo.reason.unsuitable': 'Doesn’t fit the story',
    'editorial.photo.back.waits':
        'The photo stays with it. You’ll check it with the new version.',
    'editorial.photo.back.refused':
        'You’re also turning down the photo: {reason}.',
    'editorial.photos.waiting.one': '{n} photo is waiting',
    'editorial.photos.waiting.other': '{n} photos are waiting',
    'editorial.photos.reported': 'Reported: {n}',
    'editorial.photos.off':
        'You can’t check photos yet. The server doesn’t support it.',
    'editorial.photos.title': 'Photos',
    'editorial.photos.intro':
        'The story has already been decided, or someone reported the photo.',
    'editorial.photos.empty': 'No photos are waiting.',
    'editorial.photos.hidden': 'Reported and hidden',
    'editorial.photos.stillShown': 'Reported, still showing',
    'editorial.photo.of': 'Photo for “{title}”',
    'editorial.photo.ofUnknown': 'Photo for a story',
    'editorial.photo.report.hidden': 'This photo is hidden right now',
    'editorial.photo.report.published': 'This photo was reported',
    'editorial.photo.report.label': 'What people reported',
    'editorial.photo.report.before': 'It was reported before and stayed up.',
    'editorial.photo.report.depictsMe': 'I’m in this picture',
    'editorial.photo.report.myPhoto': 'This is my photo',
    'editorial.photo.restore': 'Show it again',
    'editorial.photo.keep': 'Keep it up',
    'editorial.photo.remove': 'Remove',
    'editorial.photo.held.with':
        '“{title}” is about to go on the map with its photo.',
    'editorial.photo.held.without':
        '“{title}” is about to go on the map without the photo.',
    'editorial.photo.held.approve': 'The photo is about to show.',
    'editorial.photo.held.reject': 'The photo is about to be turned down.',
    'editorial.photo.held.restore':
        'The report on the photo is about to be closed.',
    'editorial.photo.held.remove': 'The photo is about to be removed.',
    'editorial.photo.held.failed':
        'Your decision on the photo didn’t go through. It’s still here.',
    'editorial.photo.held.gone':
        'Someone else got to the photo first, or it was removed.',
    'editorial.photo.state.approve.held': 'About to show',
    'editorial.photo.state.approve.done': 'Approved',
    'editorial.photo.state.reject.held': 'About to be turned down',
    'editorial.photo.state.reject.done': 'Turned down',
    'editorial.photo.state.restore.held': 'Report about to be closed',
    'editorial.photo.state.restore.done': 'Report closed, the photo stays',
    'editorial.photo.state.remove.held': 'About to be removed',
    'editorial.photo.state.remove.done': 'Removed',
    'editorial.photo.failure.gone':
        'This was already decided. Nothing from you was saved.',
    'editorial.photo.failure.refused':
        'The server won’t accept it like this. Open the photo and take another look.',
    'editorial.photo.now.published': 'The photo is approved.',
    'editorial.photo.now.hidden': 'The photo is hidden.',
    'editorial.photo.now.rejected': 'The photo was turned down.',
    'editorial.photo.now.removed': 'The photo was removed.',
    // „Entdecken“ auf der Karte (E20, E22).
    'tab.discover': 'Discover',
    'discover.city.choose': 'Choose a city',
    'discover.city.aria': '{city}. Choose another city',
    'discover.shuffle': 'Shuffle',
    'discover.sheet.larger': 'Make Discover larger',
    'discover.sheet.smaller': 'Make Discover smaller',
    'tab.map.sheetHint': 'Shows Discover half open',
    'discover.kind.guessQuestion': 'Take a guess',
    'discover.kind.tour': 'Walking tour',
    'discover.kind.theme': 'Topic',
    'discover.kind.otherCity': 'Another city',
    'discover.stage.position': 'Card {n} of {total}',
    'discover.news.rallyInvite': 'Rally invitation',
    'discover.news.yesterday': 'Your day yesterday',
    'discover.news.newContent': 'New for you',
    'discover.news.thenAndNow': 'Then and now nearby',
    'discover.news.medal': 'Medal almost yours',
    'discover.row.resume': 'Continue',
    'discover.row.themes': 'Topics',
    'discover.row.districts': 'Neighbourhoods',
    'discover.row.tours': 'Tours',
    'discover.row.reading': 'A quick read',
    'discover.row.games': 'Puzzles and games',
    'discover.row.cities': 'Cities',
    'discover.length.all': 'All',
    'discover.length.short': 'Up to 1 h',
    'discover.length.medium': '1 to 2 h',
    'discover.length.long': 'Over 2 h',
    'discover.minutes': '{n} min',
    'discover.stories.one': '{n} story',
    'discover.stories.other': '{n} stories',
    'discover.empty': 'Nothing to discover here yet.',
    'discover.failed': 'This page didn’t load.',
    'discover.retry': 'Try again',
    'discover.kind.district': 'Neighbourhood',
    'discover.kind.story': 'Story',
    'discover.kind.city': 'City',
    'discover.door.title': 'Keep exploring',
    'discover.door.body': 'Stories and puzzles from every city',
    'discover.next': 'Up next',
    'discover.detail.gone': 'This page no longer exists.',
    'discover.tour.duration': 'Duration',
    'discover.tour.length': 'Distance',
    'discover.tour.stops': 'Stops',
    'discover.tour.from': 'Start: {place}',
    'discover.tour.to': 'Finish: {place}',
    'discover.tour.onSpot': 'Each story opens on the spot.',
    'discover.topic.tours': 'Tours on this topic',
    'discover.district.tours': 'Tours in this neighbourhood',
    'discover.topic.stories': 'Stories',
    'discover.sample.question.oldTown': 'What lies around Marienplatz?',
    'discover.sample.question.river': 'Where does the Isar take you?',
    'discover.sample.question.evening':
        'What does the city look like at night?',
    'discover.sample.question.gates': 'What links the three gates?',
    'discover.sample.question.gardens': 'How far can you get among the trees?',
    'discover.sample.question.long': 'What fits into one afternoon?',
    'discover.sample.question.beer': 'Where do you come across beer?',
    'discover.sample.question.history': 'Where did it all begin?',
    'discover.sample.question.water': 'Where does water run through the city?',
    'discover.sample.question.haidhausen':
        'What is there to find in Haidhausen?',
    'discover.sample.question.schwabing': 'What is there to find in Schwabing?',
    'discover.sample.question.giesing': 'What is there to find in Giesing?',
    'discover.sample.history': 'How Munich began',
    'discover.sample.beer': 'Beer in Munich',
    'discover.sample.water': 'Water in the city',
    'discover.sample.quiz': 'A look at Odeonsplatz',
    'discover.sample.rally': 'Saturday round',
    'discover.sample.tour.oldTown': 'Around the old town',
    'discover.sample.tour.river': 'Along the Isar',
    'discover.sample.tour.evening': 'The city in the evening',
    'discover.sample.tour.gates': 'From gate to gate',
    'discover.sample.tour.gardens': 'Through the gardens',
    'discover.sample.tour.long': 'A long afternoon',
    'discover.sample.read.gates': 'The old city gates',
    'discover.sample.read.bridges': 'Bridges over the Isar',
    'discover.sample.read.markets': 'Markets in the city',
    'discover.sample.game.hunt': 'Scavenger hunt',
    'discover.sample.game.pictures': 'Picture puzzle',
  },
};

/// Die Ergänzung für [language], leer wenn es für sie keine gibt.
Map<String, String> supplementTextsFor(AppLanguage language) =>
    supplementTextsByLanguage[language] ?? const <String, String>{};
