import 'dart:io';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/app_strings_supplement.dart';
import 'package:fact_app/core/localization/generated/app_strings_index.g.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:flutter_test/flutter_test.dart';

/// Verhalten der handgepflegten Ergänzung (E-39).
///
/// Die Gegenprüfung gegen die PWA gehört bewusst **nicht** hierher, sondern in
/// `tool/generate_i18n.dart`. Ein Test, der die PWA braucht, würde `flutter
/// test` auf jedem Rechner ohne Lese-Repo rot machen, und der Generator ist
/// die Stelle, an der die Quelle ohnehin schon offen liegt.
void main() {
  group('Bestand', () {
    test('jede ausgelieferte Sprache hat eine Ergänzung', () {
      for (final language in AppLanguage.values) {
        expect(
          supplementTextsByLanguage.containsKey(language),
          isTrue,
          reason: 'keine Ergänzung für ${language.code}',
        );
      }
    });

    test('alle Sprachen tragen denselben Schlüsselsatz', () {
      final reference = supplementTextsFor(
        AppLanguage.values.first,
      ).keys.toSet();
      for (final language in AppLanguage.values) {
        expect(
          supplementTextsFor(language).keys.toSet(),
          reference,
          reason: 'Ergänzung von ${language.code} weicht ab',
        );
      }
    });

    test('die Ergänzung trägt genau die belegten Schlüssel', () {
      // Wächst diese Menge, gehört jeder neue Eintrag zu einem Text, den die
      // PWA sichtbar anzeigt, ohne ihn als Schlüssel zu führen, oder zu einem
      // eigenen Wortlaut für eine Lage, die die PWA nicht kennt. Alles andere
      // gehört in die Quelle. Führt die PWA einen Schlüssel inzwischen selbst,
      // kommt er aus dem Generator und fliegt hier heraus.
      //
      // Abgeschrieben aus der PWA: `fact.fileNumber` (`screen-fact.jsx:367`),
      // die `challenge.`-Schlüssel des Schnitzeljagd-Assistenten
      // (`screen-challenge.jsx:1545`, `:1551`, `:1574-1576`, `:1660`,
      // `:1851-1867`, `:1896`, `:1900-1902`, `:1912` und `:1986`), die
      // `challenge.hotspot.`-Schlüssel des Startpunkt-Pickers
      // (`screen-challenge.jsx:3005-3007`, `:3015-3018`, `:3025`, `:3034`,
      // `:3046`, `:3055`, `:3057`, `:3059` und `:3093`; die englischen Werte
      // sind hergeleitet und warten auf Freigabe, E-46) und die
      // `wallet.`-Schlüssel des Reisebuchs: `shelfVolumeLabel`
      // (`screen-wallet.jsx:968`, ein hartcodiertes deutsches `aria-label`,
      // das genau die Nutzer trifft, die es am wenigsten umgehen können),
      // und `statSincePlaceholder` (`:551`). `coverBrand` ist mit P123 weg,
      // das rote Schild gibt es auf dem Deckel nicht mehr. `chaptersTotal`
      // ist seit P63 durch `wallet.totalInCity` ersetzt.
      //
      // Hartcodiertes Deutsch der Quelle ist ein Defekt und keine Parität
      // (E-61): die englische Karte trägt einen eigenen Wortlaut. Welche
      // wenigen Schlüssel in beiden Karten denselben Wert tragen und warum,
      // steht in der Ausnahmeliste des Tests „kein englischer Wert bleibt
      // versehentlich deutsch" gleich im Anschluss.
      //
      // Eigener Wortlaut ohne Vorlage in der PWA: `username.hintOnce` (der
      // Name wird einmal gesetzt, „später änderbar" wäre falsch),
      // `map.teaser.gpsTooInaccurate` (E2), die `map.cities.`-Schlüssel für
      // das Städte-Blatt ohne Liste (J19), `ranking.` (J22, J23),
      // `profil.delete…` (J26) und drei entschiedene Sätze: der Standort
      // (J13), Tutorial-Schritt 4 (J10) und die Jagd außerhalb jeder Stadt
      // (J18).
      expect(supplementTextsFor(AppLanguage.de).keys.toSet(), {
        // Trennlinie auf Anmeldung und Registrierung (P46, E-125).
        'auth.divider.or',
        // Link aus der Rücksetz-Mail, der sich nicht einlösen ließ (P74).
        'auth.resetLink.invalid',
        'auth.resetLink.otherDevice',
        // Mail noch einmal senden (P117, J112).
        'login.confirmResend',
        'login.confirmResendWait',
        'login.confirmResent',
        'login.confirmResendRateLimit',
        'login.confirmResendNetwork',
        // Zahl ohne Netz und ohne gemerkten Stand (P117, E-330).
        // Sammeln ohne Netz (P117, J115).
        'collect.offlineHint',
        'fact.collectPlain',
        'standing.unknownAria',
        'standing.stale',
        'standing.unknown',
        'map.coinsUnknownAria',
        'map.levelUnknownAria',
        'map.levelPop.unknown',
        'kiosk.balanceUnknown',
        // Unbekannte Kategorie (P48), Schnitzeljagd ohne Freunde (P50, J35).
        'cat.unknown',
        'challenge.hero.descSolo',
        'tour.hunt.title',
        'tour.hunt.body',
        'ranking.points.one',
        'ranking.points.other',
        'ranking.failed',
        'ranking.cardGone',
        'ranking.showMe',
        'profil.deleteLosses',
        'profil.deleteKept',
        'profil.deleteUnderstood',
        'profil.deleteRunning',
        'profil.deleteDoneTitle',
        'profil.deleteDoneBody',
        'profil.deleteStillThereTitle',
        'profil.deleteOffline',
        'profil.deleteHasRole',
        'profil.deleteUnknownTitle',
        'profil.deleteUnknownBody',
        'map.locPrime.bodyTrue',
        'tour.journal.body',
        'challenge.hotspot.noCityHere',
        'map.cities.titleUnknown',
        'map.cityOrb.aria',
        'map.cities.empty',
        'map.cities.failed',
        'map.teaser.gpsTooInaccurate',
        // P101: Karte zu einem schon gesammelten Fakt.
        'map.teaser.collected',
        'username.hintOnce',
        // P123: die Einzahl von „Coins“ (E-350), das nächste Level im Pass und
        // der Hinweis aufs Konto ohne Funktionen, die es nicht gibt (E-365).
        'kiosk.coinLine.one',
        'kiosk.coinLine.other',
        'kiosk.coinAria.one',
        'kiosk.coinAria.other',
        'kiosk.missingOne',
        'profil.guestBenefits',
        'profil.nextLevel',
        'fact.fileNumber',
        'challenge.bubbleTitle',
        'challenge.setup.easyDesc',
        'challenge.setup.mediumDesc',
        'challenge.setup.hardDesc',
        'challenge.setup.durationLabel',
        'challenge.setup.durationCard',
        'challenge.setup.stopsSuffix',
        'challenge.setup.topicsLabel',
        'challenge.setup.topicsClear',
        // Kein Fakt zu den gewählten Themen (P51).
        'challenge.genre.noMatch',
        // Nichts Offenes oder nichts in der Sprache, Stand unbekannt (P52).
        'hunt.gen.noneInLanguage',
        'hunt.gen.allDone',
        'hunt.gen.progressUnknown',
        // Merken hat nicht geklappt (P09c). Die PWA schweigt dann.
        'fact.saveFailed',
        'fact.unsaveFailed',
        'fact.saveGone',
        // Der Satz vor dem geteilten Link (P94). Die PWA teilt nur den
        // Titel; vorläufig, Wortlaut offen als J80.
        'fact.shareText',
        // Der Hinweis auf einem archivierten Fakt in der Akte (P96). Die PWA
        // kennt kein Archiv; vorläufig, Wortlaut offen in J79.
        'fact.archivedNote',
        // Laden ohne Netz (E-141). Die PWA nennt den Fakt dann „nicht
        // gefunden“ und zeigt im Reisebuch ein leeres Regal.
        'fact.loadFailed',
        'library.loadFailed',
        // Geschichte des Tages (P22). Die PWA las alles aus dem Bündel und
        // kannte weder Ladefehler noch Leere. Wortlaut wartet auf J41.
        'daily.loadFailed',
        'daily.sendFailed',
        'daily.gone',
        'daily.none',
        // Medaillen (P23). Namen, Einheiten und Stufen stehen in der PWA als
        // Daten in `medals.jsx`; Gast-Satz und Ladefehler sind neu (J42).
        for (final String medal in <String>[
          'collector',
          'globetrotter',
          'riddler',
          'walker',
          'teamplayer',
          'earlybird',
          'nightowl',
        ]) ...<String>['medal.name.$medal', 'medal.unit.$medal'],
        'medal.tier.bronze',
        'medal.tier.silver',
        'medal.tier.gold',
        'medal.tier.platinum',
        'medal.guest',
        'medal.loadFailed',
        'showcase.saveFailed',
        // P66, P99, neu in P107: der Creator. Die Sätze der PWA versprechen
        // Münzen, verlangen eine Kategorie und kennen nur GPS. Dazu die
        // Zustände, die der Server kennt und die PWA nicht zeigt.
        'creator.guest.title',
        'creator.guest.body',
        'creator.guest.signIn',
        'creator.hint.title',
        'creator.hint.body',
        'creator.submitFailed',
        'creator.tooLong',
        'creator.where.question',
        'creator.where.search',
        'creator.where.searchShort',
        'creator.where.address',
        'creator.where.clear',
        'creator.where.searching',
        'creator.where.found.one',
        'creator.where.found.other',
        'creator.where.noNumber',
        'creator.where.nothing',
        'creator.where.offline',
        'creator.where.unavailable',
        'creator.where.credit',
        // P109: derselbe Satz zum festen Dienst.
        'creator.where.creditOrs',
        // P41: was die Entfernung zum gezeigten Weg bedeutet.
        'map.way.onFoot',
        'map.way.beeline',
        'creator.where.near',
        'creator.where.here',
        'creator.where.adjust',
        'creator.where.map',
        'creator.place.change',
        'creator.place.tooFar',
        'creator.place.closer',
        'creator.place.confirm',
        'creator.place.ownMissing',
        'creator.place.north',
        'creator.place.east',
        'creator.place.south',
        'creator.place.west',
        'creator.place.zoomIn',
        'creator.place.zoomOut',
        'creator.place.outside',
        'creator.place.public',
        'creator.write.what',
        'creator.write.who',
        'creator.write.today',
        'creator.write.placeholder',
        'creator.write.start',
        'creator.write.missing',
        'creator.write.next',
        'creator.name.question',
        'creator.name.placeholder',
        'creator.name.source',
        'creator.name.optional',
        'creator.name.sourcePlaceholder',
        'creator.name.sourceShown',
        'creator.name.balloon',
        'creator.name.balloonOpen',
        'creator.name.missing',
        'creator.name.look',
        'creator.look.openCategory',
        'creator.look.editors',
        'creator.look.send',
        'creator.sent.tag',
        'creator.sent.title',
        'creator.sent.body',
        'creator.sent.earlier',
        'creator.sent.earlierNamed',
        'creator.sent.earlierTitle',
        'creator.sent.earlierUnnamed',
        'creator.sent.earlierText',
        'creator.sent.copy',
        'creator.sent.copied',
        'creator.sent.done',
        'creator.returned.title',
        'creator.returned.body',
        'creator.write.note',
        'creator.map.center',
        'creator.entry.title',
        'creator.entry.body',
        'creator.entry.untitled',
        'creator.entry.keep',
        'creator.entry.replace',
        'creator.entry.revise',
        'creator.story.failedTitle',
        'creator.story.failed',
        'creator.story.note',
        'creator.story.revise',
        'creator.entry.continue',
        'creator.story.newer',
        'creator.story.newerTitle',
        'creator.story.newerBody',
        'creator.story.remove',
        'creator.story.removeTitle',
        'creator.story.removeBody',
        'creator.state.revised',
        'creator.superseded',
        'creator.state.draft',
        'creator.state.submitted',
        'creator.state.approved',
        'creator.state.rejected',
        'creator.state.withdrawn',
        // P111: der Name an der Geschichte und die Münzen, die Quelle hat
        // beides nicht.
        'creator.byline.label',
        'creator.byline.off',
        'creator.byline.onUnnamed',
        'creator.byline.before',
        'creator.byline.after',
        'creator.byline.block',
        // Warum neben „Ohne Namen“ kein Name steht (P118, J118).
        'creator.byline.blocked',
        'creator.byline.unsure',
        'creator.byline.refused',
        'creator.coins.one',
        'creator.coins.other',
        'fact.toldBy',
        'wallet.myStoryDraft',
        'wallet.myStoryRejected',
        'wallet.myStoryWithdrawn',
        'wallet.myStoriesFailed',
        // P44b: Zustände des Kaufs, die die PWA nicht kennt (E-185), und die
        // Namen der Teile, die die PWA nur im Code führt (`kiosk.jsx:30-82`).
        // `kiosk.notVisibleYet` (J60) ist mit P44d weg.
        'kiosk.guestHint',
        'kiosk.priceChanged',
        'kiosk.buyUnreachable',
        'kiosk.buyRejected',
        'kiosk.retry',
        'kiosk.loadFailed',
        'kiosk.equipFailed',
        'kiosk.cityFrom',
        for (final String key in kioskLooks.keys) 'kiosk.item.$key',
        'challenge.setup.startCta',
        'challenge.hotspot.here',
        'challenge.hotspot.densityLocalHigh',
        'challenge.hotspot.densityLocalMedium',
        'challenge.hotspot.densityLocalLow',
        'challenge.hotspot.densityVeryHigh',
        'challenge.hotspot.densityHigh',
        'challenge.hotspot.densityMedium',
        'challenge.hotspot.density',
        'challenge.hotspot.walkMinutes',
        'challenge.hotspot.stepCounter',
        'challenge.hotspot.title',
        'challenge.hotspot.subtitle',
        'challenge.hotspot.startCta',
        'challenge.hotspot.empty',
        'challenge.huntPause.difficulty.leicht',
        'challenge.huntPause.difficulty.mittel',
        'challenge.huntPause.difficulty.schwer',
        'wallet.shelfVolumeLabel',
        'wallet.statSincePlaceholder',
        // Rätsel und Jagd gegen den Server (P21). Eigener Wortlaut.
        'puzzle.section.title',
        'puzzle.signInHint',
        'puzzle.checking',
        'puzzle.wrongFinal',
        'puzzle.lockedToday',
        'puzzle.lockedTomorrow',
        'puzzle.lockedUnknown',
        'puzzle.alreadySolved',
        'puzzle.outdated',
        'puzzle.gone',
        'puzzle.unreadable',
        'puzzle.noReply',
        'puzzle.loadFailed',
        'puzzle.notInLanguage',
        'puzzle.hint.ask',
        'puzzle.hint.next',
        'puzzle.hint.buy',
        'puzzle.hint.lowersReward',
        'puzzle.hint.none',
        'puzzle.hint.priceChanged',
        'puzzle.hint.tooExpensive',
        'hunt.station.total.one',
        'hunt.station.total.other',
        'hunt.station.factHere',
        'hunt.result.missedOnly.one',
        'hunt.result.missedOnly.other',
        // Abgelehntes Sammeln (P69, J66). Die PWA schreibt es nur ins
        // Protokoll, eine Vorlage gibt es nicht.
        'collect.notice.clock',
        'collect.notice.distance',
        'collect.notice.location',
        'collect.notice.fact',
        'collect.notice.account',
        'collect.notice.network',
        'collect.notice.unconfirmed',
        'collect.notice.alreadyCollected',
        // P72: die Datenschutzerklärung geht nicht auf (J68).
        'legal.privacyOpenFailed',
        // P73: Konto löschen per E-Mail, bis D10 erledigt ist (J72).
        'profil.deleteByMailTitle',
        'profil.deleteByMailBody',
        'profil.deleteByMailBtn',
        'profil.deleteByMailOpenFailed',
        'profil.deleteMailSubject',
        'profil.deleteMailBody',
        // P90: Mindestalter 16, die PWA fragt es nicht ab (E-242, J82).
        'signup.ageConfirm',
        'signup.errConfirmAge',
        // P84: Melden, Blockieren und Namensfilter, die PWA hat nichts davon
        // (E-243, E-244, J83).
        'moderation.reportStory',
        'moderation.reportPlayer',
        'moderation.blockAuthor',
        'moderation.blockPlayer',
        'moderation.reportStoryTitle',
        'moderation.reportPlayerTitle',
        'moderation.reportIntro',
        'moderation.reason.offensive',
        'moderation.reason.sexual',
        'moderation.reason.violence',
        'moderation.reason.spam',
        'moderation.reason.personal_data',
        'moderation.reason.impersonation',
        'moderation.reason.other',
        'moderation.detailsLabel',
        'moderation.send',
        'moderation.reported',
        'moderation.alreadyReported',
        'moderation.blockAuthorTitle',
        'moderation.blockAuthorBody',
        'moderation.blockPlayerTitle',
        'moderation.blockPlayerBody',
        'moderation.blockConfirm',
        'moderation.blockedAuthor',
        'moderation.blockedPlayer',
        'moderation.undoLater',
        'moderation.undoWhere',
        'moderation.blocks.title',
        'moderation.blocks.intro',
        'moderation.blocks.empty',
        'moderation.blocks.signedOut',
        'moderation.blocks.unnamedPlayer',
        'moderation.blocks.storyAuthor',
        'moderation.blocks.untitledStoryAuthor',
        'moderation.blocks.playerScope',
        'moderation.blocks.storyScope',
        'moderation.blocks.lift',
        'moderation.blocks.liftLabel',
        'moderation.blocks.liftPlayerBody',
        'moderation.blocks.liftStoryBody',
        'moderation.blocks.lifted',
        'moderation.error.accountRequired',
        'moderation.error.limit',
        'moderation.error.notAvailableYet',
        'moderation.error.gone',
        'moderation.error.unavailable',
        'username.notAllowed',
        // P83: Impressum, Hilfe, Lizenzen, Version und Kartennachweis. Die
        // PWA versteckt das Impressum und hat den Rest nicht (E-247, E-249,
        // J84).
        'profil.support',
        'profil.supportOpenFailed',
        'profil.supportMailSubject',
        'profil.supportMailBody',
        'profil.licenses',
        'profil.version',
        'imprint.operator',
        'imprint.contact',
        'imprint.email',
        'imprint.responsible',
        'imprint.dispute',
        'imprint.disputeBody',
        'imprint.mapData',
        'imprint.mapDataBody',
        'map.attribution.osm',
        'map.attribution.hint',
        'map.attribution.openFailed',
        // F1: Bildnachweis für alle Bilder.
        'thenAndNow.hint',
        'thenAndNow.loadFailed',
        'thenAndNow.retry',
        'thenAndNow.rotate',
        'thenAndNow.zoomIn',
        'thenAndNow.zoomOut',
        'thenAndNow.curtain',
        'thenAndNow.share',
        'thenAndNow.guide.unknown',
        'thenAndNow.guide.far',
        'thenAndNow.guide.walk',
        'thenAndNow.guide.hold',
        'thenAndNow.guide.right',
        'thenAndNow.guide.left',
        'thenAndNow.guide.look',
        'thenAndNow.guide.aligned',
        'pictureCredit.author',
        'pictureCredit.noAuthor',
        'pictureCredit.titleOnly',
        'pictureCredit.noLicense',
        'pictureCredit.source',
        'pictureCredit.mayReveal',
        'pictureCredit.showAnyway',
        // P95: Bildnachweise der Stadt-Intros. Die PWA hat nur eine Zeile
        // ohne Links (E-265, J89).
        'cityintro.credit.label',
        'cityintro.credit.hint',
        'cityintro.credit.title',
        'cityintro.credit.pageTitle',
        'cityintro.credit.pageIntro',
        'cityintro.credit.titleBy',
        'cityintro.credit.editedBy',
        'cityintro.credit.changes',
        'cityintro.credit.changesPlates',
        'cityintro.credit.changesTint',
        'cityintro.credit.changesTintSome',
        'cityintro.credit.source',
        'cityintro.credit.original',
        'cityintro.credit.license',
        'cityintro.credit.publicDomain',
        'cityintro.credit.publicDomainLink',
        'cityintro.credit.openFailed',
      });
    });

    test('kein englischer Wert bleibt versehentlich deutsch', () {
      // **Die Wache zu E-61.** Englischsprachige Nutzer sehen Englisch, ein
      // hartcodierter deutscher Text in der Quelle ist ein Defekt und keine
      // Parität.
      //
      // Der teure Fehler ist nicht der falsche Wortlaut, sondern der
      // **vergessene**: ein neuer Schlüssel, den jemand in beide Karten mit
      // demselben deutschen Satz schreibt, fällt sonst niemandem auf. Dieser
      // Test macht daraus einen roten Lauf.
      //
      // Die Ausnahmen stehen namentlich da, jede mit ihrem Grund. Eine
      // Ausnahmeliste ohne Begründung wird beim ersten Fehlalarm um einen
      // Eintrag länger, und dann bewacht sie nichts mehr.
      const Map<String, String> gleichMitGrund = <String, String>{
        'challenge.bubbleTitle': 'das Wort "Challenge" ist englisch',
        'challenge.setup.durationCard':
            '"{minutes} min" gilt in beiden Sprachen',
        'wallet.statSincePlaceholder': 'ein Gedankenstrich, sprachfrei',
        'medal.tier.bronze': 'Bronze heißt auf Englisch Bronze (medals.jsx)',
        'medal.tier.gold': 'Gold heißt auf Englisch Gold (medals.jsx)',
        'fact.shareText':
            'Markenname, Mittelpunkt und Titel, sprachfrei wie '
            '"FACT · " in daily.shareText (P94)',
        'profil.version': 'Version heißt auf Englisch Version (P83)',
      };

      final Map<String, String> deutsch = supplementTextsFor(AppLanguage.de);
      final Map<String, String> englisch = supplementTextsFor(AppLanguage.en);

      final List<String> unuebersetzt = <String>[];
      for (final MapEntry<String, String> eintrag in englisch.entries) {
        final String? de = deutsch[eintrag.key];
        if (de == eintrag.value && !gleichMitGrund.containsKey(eintrag.key)) {
          unuebersetzt.add('${eintrag.key} = "${eintrag.value}"');
        }
      }

      expect(
        unuebersetzt,
        isEmpty,
        reason:
            'Diese Schlüssel tragen in beiden Sprachen denselben Wert und '
            'stehen nicht auf der begründeten Ausnahmeliste. Entweder '
            'übersetzen oder mit Grund eintragen.',
      );

      // **Die Gegenprobe, ohne die die Liste verrottet.** Ein Eintrag, dessen
      // Werte inzwischen auseinanderlaufen, ist tot und gehört raus, sonst
      // deckt die Liste irgendwann echte Versäumnisse.
      final List<String> toteAusnahmen = <String>[];
      for (final String key in gleichMitGrund.keys) {
        if (!englisch.containsKey(key)) {
          toteAusnahmen.add('$key steht nicht mehr in der Ergänzung');
        } else if (deutsch[key] != englisch[key]) {
          toteAusnahmen.add('$key ist inzwischen übersetzt');
        }
      }

      expect(
        toteAusnahmen,
        isEmpty,
        reason: 'Ausnahmen, die keine mehr sind, gehören aus der Liste',
      );
    });

    test('kein Ergänzungs-Schlüssel steht in den erzeugten Tabellen', () {
      // Zweite Verteidigungslinie zur Prüfung im Generator: die greift nur,
      // wenn jemand den Generator startet, dieser Test bei jedem `flutter
      // test`. Er sieht allerdings nur den erzeugten Stand, nicht die PWA.
      for (final language in AppLanguage.values) {
        final generated = generatedTextsByLanguage[language.code]!;
        for (final key in supplementTextsFor(language).keys) {
          expect(
            generated.containsKey(key),
            isFalse,
            reason: '"$key" kommt in ${language.code} schon aus der Quelle',
          );
        }
      }
    });

    test('kein Ergänzungs-Wert ist leer', () {
      for (final language in AppLanguage.values) {
        for (final entry in supplementTextsFor(language).entries) {
          expect(entry.value, isNotEmpty, reason: entry.key);
        }
      }
    });
  });

  group('P47, der Wortlaut von Janek', () {
    // `map.locPrime.bodyTrue` stand hier bis P83 mit Janeks Satz aus J13. Der
    // war falsch (E-238) und ist ersetzt, die Wache dafür steht in der
    // Gruppe „P83“ unten.
    const Map<String, (String, String)> decided = <String, (String, String)>{
      'tour.journal.body': (
        'Im Reisebuch findest du jede Geschichte wieder, die du gesammelt hast.',
        "Your Travel Book keeps every story you've collected.",
      ),
      'challenge.hero.descSolo': (
        'Entschlüssele Hinweise, löse Rätsel direkt vor Ort und sammle dabei Fakten.',
        'Crack the clues, solve riddles on the spot and collect facts as you go.',
      ),
      'tour.hunt.title': ('Schnitzeljagd', 'Scavenger hunt'),
      'challenge.hotspot.noCityHere': (
        'Hier gibt es FACT noch nicht. Schieb die Karte in eine unserer Städte und starte dort.',
        "FACT isn't here yet. Move the map to one of our cities and start there.",
      ),
    };

    for (final MapEntry<String, (String, String)> entry in decided.entries) {
      test(entry.key, () {
        expect(AppStrings.of(AppLanguage.de).text(entry.key), entry.value.$1);
        expect(AppStrings.of(AppLanguage.en).text(entry.key), entry.value.$2);
      });
    }

    test('kein Text auf Spielen-Tab und Tutorial verspricht Freunde (J35)', () {
      // Bis zur Gruppen-Jagd (E3). Gesucht wird in jedem erzeugten Text, den
      // eine Datei unter `lib/` namentlich benutzt, und in der ganzen
      // Ergänzung. Wer die Gruppen-Jagd baut, löscht diesen Test.
      final RegExp promise = RegExp(
        r'freund|deinen leuten|gemeinsam|friend|crew|together|invite code'
        r'|einladungscode',
        caseSensitive: false,
      );
      final String code = <String>[
        for (final FileSystemEntity file in Directory(
          'lib',
        ).listSync(recursive: true))
          if (file is File &&
              file.path.endsWith('.dart') &&
              !file.path.endsWith('.g.dart'))
            file.readAsStringSync(),
      ].join();
      // Nur neben dem Rundgang-Umschalter sichtbar, der in v1 aus ist.
      expect(MapMode.switcherVisible, isFalse);
      const Set<String> hidden = <String>{'tour.v3.more.body'};

      for (final AppLanguage language in AppLanguage.values) {
        final AppStrings strings = AppStrings.of(language);
        final Iterable<String> used = <String>[
          for (final String key
              in generatedTextsByLanguage[language.code]!.keys)
            if (code.contains("'$key'") && !hidden.contains(key)) key,
          ...supplementTextsFor(language).keys,
        ];
        expect(used.length, greaterThan(200));
        for (final String key in used) {
          final String text =
              generatedTextsByLanguage[language.code]![key] ??
              supplementTextsFor(language)[key]!;
          expect(text, isNot(matches(promise)), reason: '$key: $text');
        }
        expect(strings.hasText('tour.hunt.body'), isTrue);
      }
    });

    test('die App benutzt den falschen Standort-Satz der PWA nirgends', () {
      // E-85. Der erzeugte Schlüssel bleibt in den Tabellen, weil die PWA ihn
      // führt; benutzen darf ihn niemand.
      final List<String> users = <String>[
        for (final FileSystemEntity file in Directory(
          'lib',
        ).listSync(recursive: true))
          if (file is File &&
              file.path.endsWith('.dart') &&
              !file.path.endsWith('.g.dart') &&
              file.readAsStringSync().contains("'map.locPrime.body'"))
            file.path,
      ];

      expect(users, isEmpty);
    });

    test('kein eigener Text behauptet, der Standort bleibe am Gerät', () {
      for (final AppLanguage language in AppLanguage.values) {
        for (final MapEntry<String, String> entry in supplementTextsFor(
          language,
        ).entries) {
          expect(
            entry.value,
            isNot(
              anyOf(
                contains('bleibt auf deinem Gerät'),
                contains('stays on your device'),
              ),
            ),
            reason: entry.key,
          );
        }
      }
    });
  });

  group('Ein Ergänzungsschlüssel mit Platzhaltern', () {
    // Bis P33 hing diese Gruppe an `tour.stepCounter`. Das neue Tutorial
    // zählt mit `tour.v3.stepOf` aus der Quelle; geprüft wird dieselbe
    // Mechanik jetzt an der Schrittzeile der Startpunkt-Wahl.
    test('liefert den Wortlaut in beiden Sprachen', () {
      expect(
        AppStrings.of(AppLanguage.de).text(
          'challenge.hotspot.stepCounter',
          params: {'step': '3', 'total': '3'},
        ),
        'Schritt 3 von 3',
      );
      expect(
        AppStrings.of(AppLanguage.en).text(
          'challenge.hotspot.stepCounter',
          params: {'step': '3', 'total': '3'},
        ),
        'Step 3 of 3',
      );
    });

    test('ein vergessener Platzhalter fällt im Debug-Lauf auf', () {
      // Dieselbe Zusicherung wie für erzeugte Texte: `_interpolate` prüft am
      // Ende, dass keine Klammer stehen geblieben ist.
      expect(
        () => AppStrings.of(
          AppLanguage.de,
        ).text('challenge.hotspot.stepCounter', params: {'step': '3'}),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () =>
            AppStrings.of(AppLanguage.de).text('challenge.hotspot.stepCounter'),
        throwsA(isA<AssertionError>()),
      );
    });

    test('hasText kennt den Ergänzungs-Schlüssel', () {
      for (final language in AppLanguage.values) {
        expect(
          AppStrings.of(language).hasText('challenge.hotspot.stepCounter'),
          isTrue,
        );
      }
    });

    test('textKeys bleibt die reine PWA-Fläche', () {
      // Die Ergänzung darf die Paritätszahlen nicht verschieben, sonst
      // verliert `app_strings_parity_test.dart` seine Aussage.
      expect(
        AppStrings.of(
          AppLanguage.de,
        ).textKeys.contains('challenge.hotspot.stepCounter'),
        isFalse,
      );
    });

    test('die alten Tutorial-Ergänzungen sind weg (P33)', () {
      for (final key in <String>[
        'tour.stepCounter',
        'tour.step1.meta',
        'tour.step9.meta',
      ]) {
        expect(
          supplementTextsFor(AppLanguage.de).containsKey(key),
          isFalse,
          reason: key,
        );
      }
    });
  });

  group('Die Fakt-Akte', () {
    test('die Aktennummer ist je Sprache übersetzt', () {
      // `screen-fact.jsx:367`: `Akte #{fact.nr || fact.id}` steht wörtlich
      // im JSX, ohne englische Fassung. Nach E-61 ist das ein Defekt der
      // Quelle und keine Parität; die englische Karte trägt einen eigenen
      // Wortlaut. Die Zusicherung gilt der Karte selbst und nicht nur dem
      // Ergebnis von `text()`, damit ein versehentlich zurückgebauter
      // englischer Eintrag hier auffällt und nicht erst über den Rückfall
      // verschwindet.
      expect(
        supplementTextsFor(AppLanguage.de)['fact.fileNumber'],
        'Akte #{nr}',
      );
      expect(
        supplementTextsFor(AppLanguage.en)['fact.fileNumber'],
        'File #{nr}',
      );
      expect(
        AppStrings.of(
          AppLanguage.de,
        ).text('fact.fileNumber', params: {'nr': 'MUC_004'}),
        'Akte #MUC_004',
      );
      expect(
        AppStrings.of(
          AppLanguage.en,
        ).text('fact.fileNumber', params: {'nr': 'MUC_004'}),
        'File #MUC_004',
      );
    });

    test('die Platzhalterzeile ist je Sprache eine andere', () {
      // `screen-fact.jsx:474`, beide Wortlaute stehen dort. Gegenprobe zu
      // einer Abschrift, die beide Karten gleich füllt wie bei der
      // Aktennummer. Aus der Quelle erzeugt: `translations.jsx:929` (DE) und
      // `:2356` (EN), gelesen in `screen-fact.jsx:674`.
      expect(
        AppStrings.of(AppLanguage.de).text('fact.sourceMissing'),
        'Quelle fehlt',
      );
      expect(
        AppStrings.of(AppLanguage.en).text('fact.sourceMissing'),
        'Source missing',
      );
    });

    test('die Aktennummer bleibt aus der PWA-Fläche heraus', () {
      // Bis P37 galt das für beide Schlüssel. `fact.sourceMissing` führt die
      // PWA seit ihrem Oktober-Stand selbst (siehe oben); der Schlüssel
      // gehört deshalb jetzt zur erzeugten Fläche. `fact.fileNumber` hat
      // die Quelle weiterhin nicht.
      for (final language in AppLanguage.values) {
        expect(AppStrings.of(language).hasText('fact.fileNumber'), isTrue);
        expect(
          AppStrings.of(language).textKeys.contains('fact.fileNumber'),
          isFalse,
        );
        expect(
          AppStrings.of(language).textKeys.contains('fact.sourceMissing'),
          isTrue,
        );
      }
    });
  });

  group('Der Schnitzeljagd-Assistent', () {
    // Zwölf Schlüssel, und für elf davon hat die Quelle **zwei**
    // Wortlaute. Geprüft wird deshalb jeder einzeln und in beiden Sprachen:
    // die beiden teuersten Verwechslungen dieses Bildschirms sind Schlüssel,
    // die es schon gibt und die etwas anderes sagen.

    test('der Titel der Blase ist in beiden Sprachen derselbe', () {
      // `screen-challenge.jsx:964` als Vorgabewert und `:1660` beim Aufruf,
      // beide Male wörtlich `'Challenge'`. Die Zusicherung gilt der Karte
      // selbst, weil über den Rückfall sonst zufällig dasselbe
      // herauskäme.
      for (final language in AppLanguage.values) {
        expect(
          supplementTextsFor(language)['challenge.bubbleTitle'],
          'Challenge',
          reason: language.code,
        );
      }
    });

    test('der Titel ist nicht die Beschriftung des Reiters', () {
      // `tab.challenge` trägt dasselbe Wort für ein anderes Element. Fällt
      // der Ergänzungs-Schlüssel weg und jemand nimmt den Reiter, ist das
      // heute unsichtbar und beim ersten Umbenennen ein Fehler.
      expect(
        AppStrings.of(
          AppLanguage.de,
        ).textKeys.contains('challenge.bubbleTitle'),
        isFalse,
      );
      expect(AppStrings.of(AppLanguage.de).hasText('tab.challenge'), isTrue);
    });

    test('die drei Schwierigkeitsbeschreibungen im Wortlaut der Quelle, ohne '
        'den Satz über Hinweise zum Kaufen', () {
      // `:1851-1853`, `:1858-1860`, `:1865-1867`.
      const Map<String, String> de = <String, String>{
        'challenge.setup.easyDesc':
            'Pfeil und Distanz weisen dir den Weg. Ideal für die erste '
            'Erkundung.',
        'challenge.setup.mediumDesc':
            'Nur Distanz, kein Pfeil. Für neugierige Stadtkenner.',
        'challenge.setup.hardDesc':
            'Nur das Rätsel, keine Navi. Nur für echte Locals.',
      };
      const Map<String, String> en = <String, String>{
        'challenge.setup.easyDesc':
            'Arrow and distance guide you. Perfect for a first exploration.',
        'challenge.setup.mediumDesc':
            'Distance only, no arrow. For the curious city-savvy.',
        'challenge.setup.hardDesc':
            'Riddles only, no navigation. Only for true locals.',
      };
      de.forEach((String key, String value) {
        expect(AppStrings.of(AppLanguage.de).text(key), value, reason: key);
      });
      en.forEach((String key, String value) {
        expect(AppStrings.of(AppLanguage.en).text(key), value, reason: key);
      });
    });

    test('die langen Beschreibungen sind nicht die kurzen aus der Quelle', () {
      // `challenge.easyDesc` und Geschwister gehören zur Tabelle `SNJD_DIFF`
      // (`:153-169`), also zum alten Demo-Pfad, und tragen kürzere Sätze.
      // Beide Fassungen stehen gleichzeitig in der PWA.
      for (final String stamm in <String>['easy', 'medium', 'hard']) {
        expect(
          AppStrings.of(AppLanguage.de).text('challenge.setup.${stamm}Desc'),
          isNot(AppStrings.of(AppLanguage.de).text('challenge.${stamm}Desc')),
          reason: stamm,
        );
      }
    });

    test('Dauer-Überschrift und Dauer-Karte', () {
      // `:1896` und `:1900-1902`. Die Karte trägt in beiden Sprachen `min`.
      expect(
        AppStrings.of(AppLanguage.de).text('challenge.setup.durationLabel'),
        'Dauer',
      );
      expect(
        AppStrings.of(AppLanguage.en).text('challenge.setup.durationLabel'),
        'Duration',
      );
      for (final language in AppLanguage.values) {
        expect(
          AppStrings.of(
            language,
          ).text('challenge.setup.durationCard', params: {'minutes': '60'}),
          '60 min',
          reason: language.code,
        );
      }
    });

    test('die Schnitzeljagd zählt Stationen, nicht Stopps', () {
      // `:1912` gegen `tour.stopsSuffix`. Die beiden Wörter zu vertauschen
      // ändert kein Layout und keine Zahl, nur den Text.
      expect(
        AppStrings.of(AppLanguage.de).text('challenge.setup.stopsSuffix'),
        'Stationen',
      );
      expect(
        AppStrings.of(AppLanguage.en).text('challenge.setup.stopsSuffix'),
        'stops',
      );
      expect(AppStrings.of(AppLanguage.de).text('tour.stopsSuffix'), 'Stopps');
    });

    test('der Kopf des Themen-Filters und der Alle-Knopf', () {
      // `:1545` und `:1551`.
      expect(
        AppStrings.of(AppLanguage.de).text('challenge.setup.topicsLabel'),
        'Themen (optional)',
      );
      expect(
        AppStrings.of(AppLanguage.en).text('challenge.setup.topicsLabel'),
        'Topics (optional)',
      );
      expect(
        AppStrings.of(AppLanguage.de).text('challenge.setup.topicsClear'),
        'Alle',
      );
      expect(
        AppStrings.of(AppLanguage.en).text('challenge.setup.topicsClear'),
        'All',
      );
    });

    test('der Startknopf sagt Starten und nicht Schnitzeljagd starten', () {
      // `:1986` gegen `challenge.cta.start`, das die lange Fassung mit Pfeil
      // trägt und zum alten Setup-Bildschirm gehört.
      expect(
        AppStrings.of(AppLanguage.de).text('challenge.setup.startCta'),
        'Starten',
      );
      expect(
        AppStrings.of(AppLanguage.en).text('challenge.setup.startCta'),
        'Start',
      );
      expect(
        AppStrings.of(AppLanguage.de).text('challenge.cta.start'),
        'Schnitzeljagd starten →',
      );
    });

    test('ein vergessener Platzhalter fällt im Debug-Lauf auf', () {
      expect(
        () =>
            AppStrings.of(AppLanguage.de).text('challenge.setup.durationCard'),
        throwsA(isA<AssertionError>()),
      );
    });

    test('die zwölf Schlüssel bleiben aus der PWA-Fläche heraus', () {
      for (final language in AppLanguage.values) {
        for (final key in supplementTextsFor(
          language,
        ).keys.where((String key) => key.startsWith('challenge.'))) {
          expect(AppStrings.of(language).hasText(key), isTrue, reason: key);
          expect(
            AppStrings.of(language).textKeys.contains(key),
            isFalse,
            reason: key,
          );
        }
      }
    });
  });

  group('Der Pausebildschirm der Jagd', () {
    test('die drei Schwierigkeitsstufen sind Datenwerte, keine Übersetzung '
        '(Entscheidung 3)', () {
      // Die Quelle zeigt `hunt.difficulty` roh an (`leicht`/`mittel`/
      // `schwer`). Nach E-61 ist das kein Grund, die englische Karte mit
      // denselben deutschen Rohwerten zu füllen; sie trägt eine echte
      // Übersetzung.
      //
      // `puzzle_difficulty.dart` verlangt ausdrücklich, dass eine Anzeige über
      // `AppStrings` läuft und nicht über `PuzzleDifficulty.code`. Genau dieser
      // Umweg zahlt sich hier aus: die englischen Wörter kosten zwei Werte in
      // `app_strings_supplement.dart` und keine einzige Zeile Code.
      //
      // Deutsch bleibt der rohe Datenwert, weil er zugleich das deutsche Wort
      // ist; Englisch ist eine eigene Übersetzung.
      expect(
        AppStrings.of(
          AppLanguage.de,
        ).text('challenge.huntPause.difficulty.leicht'),
        'leicht',
      );
      expect(
        AppStrings.of(
          AppLanguage.en,
        ).text('challenge.huntPause.difficulty.leicht'),
        'easy',
      );
      expect(
        AppStrings.of(
          AppLanguage.de,
        ).text('challenge.huntPause.difficulty.mittel'),
        'mittel',
      );
      expect(
        AppStrings.of(
          AppLanguage.en,
        ).text('challenge.huntPause.difficulty.mittel'),
        'medium',
      );
      expect(
        AppStrings.of(
          AppLanguage.de,
        ).text('challenge.huntPause.difficulty.schwer'),
        'schwer',
      );
      expect(
        AppStrings.of(
          AppLanguage.en,
        ).text('challenge.huntPause.difficulty.schwer'),
        'hard',
      );
    });
  });

  group('Suchreihenfolge', () {
    // An echten Daten nicht nachweisbar: die Ergänzung trägt per Konstruktion
    // nur Schlüssel, die in keiner erzeugten Tabelle stehen. Deshalb hier mit
    // gestellten Tabellen gegen `AppStrings.debugResolve`, also gegen genau
    // die Funktion, die `text()` benutzt.
    const key = 'demo.key';

    test('der erzeugte Wert schlägt den gleichnamigen Ergänzungs-Wert', () {
      expect(
        AppStrings.debugResolve(
          key,
          texts: const {key: 'aus der Quelle'},
          supplement: const {key: 'handgepflegt'},
          fallbackTexts: const {},
          fallbackSupplement: const {},
        ),
        'aus der Quelle',
      );
    });

    test(
      'die Ergänzung der gewählten Sprache kommt vor der Fallback-Sprache',
      () {
        expect(
          AppStrings.debugResolve(
            key,
            texts: const {},
            supplement: const {key: 'gewählte Sprache, handgepflegt'},
            fallbackTexts: const {key: 'Fallback, erzeugt'},
            fallbackSupplement: const {key: 'Fallback, handgepflegt'},
          ),
          'gewählte Sprache, handgepflegt',
        );
      },
    );

    test('die Fallback-Ergänzung ist die letzte Station', () {
      expect(
        AppStrings.debugResolve(
          key,
          texts: const {},
          supplement: const {},
          fallbackTexts: const {},
          fallbackSupplement: const {key: 'Fallback, handgepflegt'},
        ),
        'Fallback, handgepflegt',
      );
    });

    test('ohne Treffer bleibt es null, und darauf schlägt der assert an', () {
      expect(
        AppStrings.debugResolve(
          key,
          texts: const {},
          supplement: const {},
          fallbackTexts: const {},
          fallbackSupplement: const {},
        ),
        isNull,
      );
      expect(
        () => AppStrings.of(AppLanguage.de).text('gibt.es.wirklich.nicht'),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group(
    'P83, die Standort-Erklärkarte sagt, was wirklich geschieht (E-238)',
    () {
      // Der Wortlaut ist vorläufig (J84) und darf sich ändern. Was nicht
      // wieder verloren gehen darf: alle Fälle, in denen der Standort den
      // Server erreicht, seit P41 auch der Fußweg mit seinem Dienst, und kein
      // Versprechen, er werde nicht gespeichert. Abschnitt 4 von
      // `docs/legal/datenschutz.de.md` sagt dasselbe.
      final Map<AppLanguage, (RegExp, RegExp, RegExp, RegExp)> promises =
          <AppLanguage, (RegExp, RegExp, RegExp, RegExp)>{
            AppLanguage.de: (
              RegExp('sammel', caseSensitive: false),
              RegExp('einreich', caseSensitive: false),
              RegExp('Weg zeigen.*Server.*openrouteservice.*Fußweg'),
              RegExp(
                r'nicht\s+gespeichert|bleibt auf deinem',
                caseSensitive: false,
              ),
            ),
            AppLanguage.en: (
              RegExp('collect', caseSensitive: false),
              RegExp('submit', caseSensitive: false),
              RegExp('the way.*server.*openrouteservice.*walking route'),
              RegExp(r'not\s+stored|stays on your', caseSensitive: false),
            ),
          };

      for (final AppLanguage language in AppLanguage.values) {
        test(language.code, () {
          final String text = AppStrings.of(
            language,
          ).text('map.locPrime.bodyTrue');
          final (
            RegExp collect,
            RegExp submit,
            RegExp walk,
            RegExp falsePromise,
          ) = promises[language]!;

          expect(text, matches(collect), reason: 'nennt das Sammeln');
          expect(text, matches(submit), reason: 'nennt das Einreichen');
          expect(text, matches(walk), reason: 'nennt den Fußweg (P41)');
          expect(
            text,
            isNot(matches(falsePromise)),
            reason: 'verspricht nicht, dass nichts gespeichert wird',
          );
        });
      }

      test('der vorläufige Wortlaut aus J84, seit P41 mit dem Fußweg', () {
        expect(
          AppStrings.of(AppLanguage.de).text('map.locPrime.bodyTrue'),
          'Damit FACT dir zeigt, was um dich herum passiert ist, braucht die '
          'App deinen Standort. FACT bekommt ihn nur, wenn du etwas tust, das '
          'ihn braucht. Beim Sammeln prüfen wir damit, ob du vor Ort bist. '
          'Solange du dir mit „Weg zeigen“ einen Weg anzeigen lässt, geht er '
          'über unseren Server an den Dienst openrouteservice, der den Fußweg '
          'berechnet. Eine Geschichte, die du selbst einreichst, speichern wir '
          'mit ihrem Ort. Das ist dein Standort, wenn du keine andere Stelle '
          'auf der Karte wählst.',
        );
        expect(
          AppStrings.of(AppLanguage.en).text('map.locPrime.bodyTrue'),
          'To show you what happened right where you are standing, FACT needs '
          'your location. FACT only receives it when you do something that '
          'needs it. When you collect a story, we use it to check that you are '
          'really there. While you have FACT show you the way to a story, it '
          'goes through our server to openrouteservice, a service that works '
          'out the walking route. A story you submit yourself is saved with '
          'its place. That is your location unless you pick a different spot '
          'on the map.',
        );
      });
    },
  );
}
