import 'dart:io';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/app_strings_supplement.dart';
import 'package:fact_app/core/localization/generated/app_strings_index.g.dart';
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
      // Abgeschrieben aus der PWA:
      // `challenge.hotspot.empty` (Assistent und Startpunkt-Picker nehmen
      // sonst seit P123 die Schlüssel der PWA) und die
      // `wallet.`-Schlüssel des Reisebuchs: `shelfVolumeLabel`
      // (`screen-wallet.jsx:968`, ein hartcodiertes deutsches `aria-label`,
      // das genau die Nutzer trifft, die es am wenigsten umgehen können).
      // `statSincePlaceholder` ist mit E-853 weg, `coverBrand` mit P123,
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
        'auth.newPw.doneTitle',
        'auth.newPw.doneBody',
        'signup.cityMissing',
        'signup.cityMissingMany',
        'imprint.country',
        'audio.voice.numbered',
        'audio.voice.online',
        'audio.voice.accent.AT',
        'audio.voice.accent.CH',
        'audio.voice.accent.GB',
        'audio.voice.accent.US',
        'audio.voice.accent.AU',
        'audio.voice.accent.IN',
        // Trennlinie auf Anmeldung und Registrierung (P46, E-125).
        'auth.divider.or',
        // Stadt-Intro (P131e).
        'daily.intro.countOne',
        // Mini-Player (P131b).
        'audio.player.again',
        'audio.player.next',
        'audio.player.noVoice',
        // Ersatz für einen kaputten Bildschirm (P131d).
        'app.broken.title',
        'app.broken.body',
        'app.broken.restart',
        'app.broken.toMap',
        'app.broken.part',
        // Audio-Guide ohne Gesten (P131a, E-421).
        'audio.help.on',
        'audio.help.off',
        'audio.help.how',
        'audio.beacon.near',
        'audio.dialog.bodyTrue',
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
        // P126: die Runde mit Freunden, Einrichten, Beitreten, Warteraum.
        'round.setup.body',
        'round.setup.minutes',
        'round.setup.start.loading',
        'round.setup.start.loadFailed',
        'round.setup.start.missing',
        'round.setup.start.vague',
        'round.setup.start.allow',
        'round.setup.start.pick',
        'round.setup.start.other',
        'round.setup.start.own',
        'round.setup.start.here',
        'round.setup.start.hereBody',
        'round.setup.start.chosen',
        'round.setup.start.moved',
        'round.setup.start.movedChosen',
        'round.setup.start.somewhere',
        'round.setup.walk.one',
        'round.setup.walk.other',
        'round.setup.stations',
        'round.setup.length',
        'round.setup.time',
        'round.setup.sketch',
        'round.setup.another',
        'round.setup.noOther',
        'round.setup.tooThin',
        'round.setup.tooThinLonger',
        'round.setup.invite',
        'round.setup.needsAccount',
        'round.setup.existing.title',
        'round.setup.existing.body',
        'round.existing.back',
        'round.setup.map.title',
        'round.setup.map.hint',
        'round.setup.map.confirm',
        'round.setup.map.own',
        'round.setup.map.label',
        'round.sending',
        'round.retry',
        'round.name.tooLong',
        'round.name.noLetter',
        'round.name.hidden',
        'round.name.notAllowed',
        'round.fail.offline',
        'round.fail.unavailable',
        'round.fail.noStations',
        'round.fail.already',
        'round.fail.account',
        'round.fail.tooMany',
        'round.fail.update',
        'round.fail.notFound',
        'round.fail.full',
        'round.fail.halfOver',
        'round.fail.removed',
        'round.own.open.title',
        'round.own.open.body',
        'round.own.open.action',
        'round.own.running.body',
        'round.own.running.done',
        'round.own.running.action',
        'round.own.finished.title',
        'round.own.finished.body',
        'round.own.finished.action',
        'round.own.cancelled.title',
        'round.own.cancelled.action',
        'round.choice.huntRuns',
        'round.signOut',
        'round.report.done',
        'round.report.failed',
        'round.trial.title',
        'round.trial.answers',
        'round.trial.addMate',
        'round.trial.nobody',
        'round.trial.invite',
        'round.trial.invited',
        'round.trial.noRoute',
        'round.join.title',
        'round.join.body',
        'round.join.code',
        'round.join.wrongCharacter',
        'round.join.offline',
        'round.join.city',
        'round.join.start',
        'round.join.minutes',
        'round.join.stations',
        'round.join.late',
        'round.join.huntWaits',
        'round.join.guest',
        'round.join.other',
        'round.join.switch',
        'round.join.own',
        'round.room.title',
        'round.room.howJoin',
        'round.room.howJoinPicture',
        'round.room.shareText',
        'round.room.shareCopied',
        'round.room.copyFailed',
        'round.room.inviteMore',
        'round.room.nobody',
        'round.room.joined',
        'round.room.someone',
        'round.room.missing',
        'round.room.oneTeam',
        'round.room.alone',
        'round.room.ready',
        'round.room.waitBody',
        'round.room.leadSilent',
        'round.room.noLead',
        'round.room.tip',
        'round.room.startNear',
        'round.room.showStart',
        'round.room.more',
        'round.room.removeInfo',
        'round.room.remove',
        'round.room.report',
        'round.room.renew',
        'round.room.renewTitle',
        'round.room.renewBody',
        'round.room.leave',
        'round.room.leaveTitle',
        'round.room.leaveBody',
        'round.room.leaveLeadBody',
        'round.room.cancel',
        'round.room.cancelTitle',
        'round.room.cancelBody',
        'round.room.cancelConfirm',
        'round.room.offline.title',
        'round.room.offline.body',
        'round.room.cancelled.title',
        'round.room.cancelled.body',
        'round.room.expired.title',
        'round.room.expired.body',
        'round.room.gone.title',
        'round.room.removed.body',
        'round.room.ok',
        'map.levelUnknownAria',
        // Was Coins und Level bringt, mit und ohne Konto (P121).
        'map.coinsWithAccount',
        'map.coinsGuest',
        'level.guestNote',
        'map.levelPop.unknown',
        'kiosk.balanceUnknown',
        // Unbekannte Kategorie (P48), Schnitzeljagd ohne Freunde (P50, J35).
        'cat.unknown',
        'challenge.hero.descSolo',
        'tour.hunt.title',
        'tour.hunt.body',
        'ranking.points.one',
        'ranking.points.other',
        'ranking.pointsNote',
        'ranking.weekNote',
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
        // Seit J173 kurz auf der Karte, der lange Text hinter einem Link.
        'map.locPrime.short',
        'map.gps.approximate',
        'map.gps.serviceOff',
        'map.locPrime.detailsLink',
        'map.locPrime.details',
        'tour.journal.body',
        'challenge.hotspot.noCityHere',
        'map.cities.titleUnknown',
        'map.cityOrb.aria',
        'map.cities.empty',
        'map.cities.failed',
        'map.stories.failed',
        'map.teaser.gpsTooInaccurate',
        // P101: Karte zu einem schon gesammelten Fakt.
        'map.teaser.collected',
        // Nahe Ballons für Vorleser (P121, E-616).
        'map.balloon.label',
        'map.balloon.collected',
        'map.balloon.open',
        'username.hintOnce',
        'username.problem.space',
        'username.problem.characters',
        'username.problem.short',
        'signup.errUsernameMissing',
        'signup.errUsernameChecking',
        'signup.errUsername',
        // P123: die Einzahl von „Coins“ (E-350), das nächste Level im Pass und
        // der Hinweis aufs Konto ohne Funktionen, die es nicht gibt (E-365).
        'kiosk.coinLine.one',
        'kiosk.coinLine.other',
        'kiosk.coinAria.one',
        'kiosk.coinAria.other',
        'kiosk.missingOne',
        'profil.guestBenefits',
        'profil.nextLevel',
        // Der Kopf einer Geschichte ohne eigenes Bild (J172).
        'fact.head.viewOver',
        'fact.head.photoOf',
        'fact.head.pictureLabel',
        // Das Nutzerfoto und seine Meldung (P127, F14).
        'fact.head.photoBy',
        'fact.head.communityPhoto',
        'moderation.reportPhoto',
        'moderation.reportPhotoIntro',
        'moderation.reason.depicts_me',
        'moderation.reason.my_photo',
        'moderation.reason.wrongPlace',
        'moderation.photoHidden',
        'moderation.photoGone',
        'moderation.photoGuest',
        'moderation.photoMail',
        'moderation.photoMailSubject',
        // Ein Gast meldet einen Kommentar (P145, E-883).
        'moderation.commentMailSubject',
        // Kein Fakt zu den gewählten Themen (P51).
        'challenge.genre.noMatch',
        // Nichts Offenes oder nichts in der Sprache, Stand unbekannt (P52).
        'hunt.gen.noneInLanguage',
        'hunt.gen.allDone',
        'hunt.gen.progressUnknown',
        // Endrundtest vor dem Start (E-520 bis E-526).
        'hunt.story.read',
        'hunt.story.afterPuzzle',
        'hunt.result.openStory',
        'hunt.stopsUpTo.one',
        'hunt.stopsUpTo.other',
        'hunt.toStation',
        'hunt.pill.nearStop',
        'hunt.spot.nearestStory',
        'hunt.farStart.title',
        'hunt.farStart.text',
        'hunt.farStart.go',
        'hunt.farStart.other',
        'challenge.step.both',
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
        'failed.offline',
        'failed.ourSide',
        'library.loadFailed',
        // Geschichte des Tages (P22). Die PWA las alles aus dem Bündel und
        // kannte weder Ladefehler noch Leere. Wortlaut wartet auf J41.
        'daily.loadFailed',
        'daily.sendFailed',
        'daily.gone',
        'daily.none',
        'daily.stats.cityOne',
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
        ]) ...<String>[
          'medal.name.$medal',
          'medal.unit.$medal.one',
          'medal.unit.$medal.other',
        ],
        'medal.tier.bronze',
        'medal.tier.silver',
        'medal.tier.gold',
        'medal.tier.platinum',
        'medal.guest',
        'medal.collectorNote',
        'medal.earlybirdNote',
        'medal.nightowlNote',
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
        'creator.hint.draftTitle',
        'creator.hint.draft',
        'creator.hint.draftUntitled',
        'creator.tooShort',
        'creator.limitReached',
        'creator.write.care',
        'creator.name.language',
        'creator.state.live',
        'creator.state.edited',
        'creator.state.takenDown',
        'wallet.myStoryTakenDown',
        'moderation.reason.incorrect',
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
        // P127: eigene Fotos. Die PWA kennt keine.
        'creator.photo.title',
        'creator.photo.optional',
        'creator.photo.yours',
        'creator.photo.editors',
        'creator.photo.earlier',
        'creator.photo.camera',
        'creator.photo.library',
        'creator.photo.other',
        'creator.photo.remove',
        'creator.photo.settings',
        'creator.photo.cropTitle',
        'creator.photo.frame',
        'creator.photo.turn',
        'creator.photo.left',
        'creator.photo.right',
        'creator.photo.up',
        'creator.photo.down',
        'creator.photo.zoomed',
        'creator.photo.turned',
        'creator.photo.moved.left',
        'creator.photo.moved.right',
        'creator.photo.moved.up',
        'creator.photo.moved.down',
        'creator.photo.mine',
        'creator.photo.mineMissing',
        'creator.photo.people',
        'creator.photo.keep',
        'creator.photo.busy',
        'creator.photo.without',
        'creator.photo.keepOld',
        'creator.photo.trouble.title',
        'creator.photo.trouble.camera',
        'creator.photo.trouble.denied',
        'creator.photo.trouble.deniedForever',
        'creator.photo.trouble.noCamera',
        'creator.photo.trouble.unreadable',
        'creator.photo.trouble.tooSmall',
        'creator.photo.trouble.tooLarge',
        'creator.photo.trouble.notSaved',
        'creator.photo.send.title',
        'creator.photo.send.refused',
        'creator.photo.send.limit',
        'creator.photo.send.missing',
        'creator.photo.send.off',
        'creator.photo.send.offline',
        'creator.photo.sendWithout',
        'creator.photo.sendLater',
        'creator.photo.sendTomorrow',
        'creator.photo.state.reserved',
        'creator.photo.state.uploaded',
        'creator.photo.state.approved',
        'creator.photo.state.published',
        'creator.photo.state.hidden',
        'creator.photo.state.rejected',
        'creator.photo.state.removed',
        'creator.photo.state.replaced',
        // E-816: das eigene Foto wieder wegnehmen.
        'creator.photo.removeTitle',
        'creator.photo.removeBody',
        'creator.photo.removeOpen',
        'creator.photo.removing',
        'creator.photo.removed',
        'creator.photo.removeFailed',
        'creator.photo.removeSending',
        'creator.photo.removeAccount',
        'creator.photo.reason.person',
        'creator.photo.reason.plate',
        'creator.photo.reason.wrongPlace',
        'creator.photo.reason.notOwn',
        'creator.photo.reason.blurry',
        'creator.photo.reason.unsuitable',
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
        'challenge.hotspot.empty',
        'challenge.huntPause.difficulty.leicht',
        'challenge.huntPause.difficulty.mittel',
        'challenge.huntPause.difficulty.schwer',
        'wallet.shelfVolumeLabel',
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
        // F4: Rätsel mit Bild
        'puzzle.picture.loading',
        'puzzle.picture.failed',
        'puzzle.picture.needsSight',
        // F5: die Stelle im Bild
        'puzzle.type.spot',
        'puzzle.spot.howTo',
        'puzzle.spot.confirm',
        'puzzle.spot.useList',
        'puzzle.spot.usePicture',
        'puzzle.spot.listOnce',
        'puzzle.spot.listLater',
        'puzzle.spot.usePictureAgain',
        'puzzle.spot.useListAgain',
        'puzzle.spot.found',
        'puzzle.unreadable',
        'puzzle.noReply',
        'puzzle.loadFailed',
        'puzzle.notInLanguage',
        'puzzle.hint.ask',
        'puzzle.hint.next',
        'puzzle.hint.buy',
        'puzzle.hint.lowersReward',
        'puzzle.hint.fullReward',
        'puzzle.oneTryLeft',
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
        // Ein alter Passwort-Link bei bestehender Anmeldung (P121, E-693).
        'auth.resetLink.invalidSignedIn',
        'auth.resetLink.otherDeviceSignedIn',
        // Ein Passwort, das der Server nicht nimmt (P121, E-691).
        'auth.pw.tooLong',
        // Die Sitzung endete von außen (P121, E-690).
        'login.sessionEnded',
        // Was beim Abmelden verloren geht (P121, E-634).
        'profil.signOutLoses',
        'profil.signOutLoses.streak.one',
        'profil.signOutLoses.streak.other',
        'profil.signOutLoses.hunt',
        'profil.signOutLoses.trip.one',
        'profil.signOutLoses.trip.other',
        'profil.signOutLoses.draft',
        'profil.signOutLoses.rally',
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
        'map.attribution.hint',
        'map.attribution.show',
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
        // Die Runde mit Freunden (P126). Der Prototyp verspricht an diesen
        // Stellen etwas anderes oder kennt den Fall nicht.
        'rally.team.1',
        'rally.team.2',
        // Geplante Runde (R16).
        'rally.team.3',
        'rally.team.4',
        'rally.team.5',
        'rally.team.6',
        'rally.team.7',
        'rally.team.8',
        // Der Planer (P126, R14).
        'rally.plan.card.title',
        'rally.plan.load',
        'rally.plan.loadFailed',
        'rally.plan.stationCount.one',
        'rally.plan.stationCount.other',
        'rally.plan.peopleCount.one',
        'rally.plan.peopleCount.other',
        'rally.plan.teamCount.one',
        'rally.plan.teamCount.other',
        'rally.plan.occasion.title',
        'rally.plan.occasion.birthday',
        'rally.plan.occasion.birthdayBody',
        'rally.plan.occasion.company',
        'rally.plan.occasion.companyBody',
        'rally.plan.occasion.bachelorParty',
        'rally.plan.occasion.bachelorPartyBody',
        'rally.plan.occasion.kids',
        'rally.plan.occasion.kidsBody',
        'rally.plan.occasion.justSo',
        'rally.plan.occasion.justSoBody',
        'rally.plan.name.birthday',
        'rally.plan.name.company',
        'rally.plan.name.bachelorParty',
        'rally.plan.name.kids',
        'rally.plan.name.justSo',
        'rally.plan.people.title',
        'rally.plan.people.unit',
        'rally.plan.people.even',
        'rally.plan.people.uneven',
        'rally.plan.people.alone',
        'rally.plan.people.roughly',
        'rally.plan.people.few',
        'rally.plan.people.quick',
        'rally.plan.people.most',
        'rally.plan.place.title',
        'rally.plan.place.elsewhereBody',
        'rally.plan.place.fewTitle',
        'rally.plan.place.few.one',
        'rally.plan.place.few.other',
        'rally.plan.place.few.none',
        'rally.plan.place.there',
        'rally.plan.place.emptyTitle',
        'rally.plan.place.empty',
        'rally.plan.place.emptyHere',
        'rally.plan.search.title',
        'rally.plan.pin.title',
        'rally.plan.pin.here',
        'rally.plan.pin.good',
        'rally.plan.pin.few',
        'rally.plan.pin.move',
        'rally.plan.time.title',
        'rally.plan.time.clock',
        'rally.plan.time.open',
        'rally.plan.time.fewer',
        'rally.plan.time.none',
        'rally.plan.time.spoken',
        'rally.plan.time.onFoot',
        'rally.plan.sum',
        'rally.plan.row.title',
        'rally.plan.row.occasion',
        'rally.plan.row.stations',
        'rally.plan.row.people',
        'rally.plan.row.place',
        'rally.plan.row.when',
        'rally.plan.row.time',
        'rally.plan.row.phones',
        'rally.plan.row.peopleTeams',
        'rally.plan.row.unnamed',
        'rally.plan.row.unset',
        'rally.plan.undo',
        'rally.plan.copy',
        'rally.plan.copyTitle',
        'rally.plan.delete',
        'rally.plan.deleteTitle',
        'rally.plan.deleteBody',
        'rally.plan.discard',
        'rally.plan.discardTitle',
        'rally.plan.discardBody',
        'rally.plan.save',
        'rally.plan.invite',
        'rally.plan.later',
        'rally.plan.signIn',
        'rally.plan.fixFirst',
        'rally.plan.state.sending',
        'rally.plan.state.waitingTitle',
        'rally.plan.state.waiting',
        'rally.plan.state.accountTitle',
        'rally.plan.state.account',
        'rally.plan.state.conflictTitle',
        'rally.plan.state.conflict',
        'rally.plan.state.mine',
        'rally.plan.state.theirs',
        'rally.plan.state.goneTitle',
        'rally.plan.state.gone',
        'rally.plan.state.goneKeep',
        'rally.plan.state.goneDrop',
        'rally.plan.state.fullTitle',
        'rally.plan.state.full',
        'rally.plan.state.refusedTitle',
        'rally.plan.done.title',
        'rally.plan.done.body',
        'rally.plan.station.title',
        'rally.plan.station.from',
        'rally.plan.station.secret',
        'rally.plan.station.gone',
        'rally.plan.station.goneShort',
        'rally.plan.station.swap',
        'rally.plan.station.earlier',
        'rally.plan.station.later',
        'rally.plan.station.remove',
        'rally.plan.station.earlierOf',
        'rally.plan.station.laterOf',
        'rally.plan.station.moved',
        'rally.plan.station.add',
        'rally.plan.swap.title',
        'rally.plan.add.title',
        'rally.plan.add.none',
        'rally.plan.add.full',
        'rally.plan.add.away',
        'rally.plan.swap.away',
        'rally.plan.issue.title',
        'rally.plan.issue.fix',
        'rally.plan.issue.none',
        'rally.plan.issue.few.one',
        'rally.plan.issue.few.other',
        'rally.plan.issue.many',
        'rally.plan.issue.gone',
        'rally.plan.issue.puzzle',
        'rally.plan.issue.repeated',
        'rally.plan.issue.close',
        'rally.plan.issue.entry',
        'rally.plan.issue.open',
        'rally.plan.issue.crowded',
        'rally.plan.issue.unfair',
        'rally.plan.issue.limit',
        'rally.plan.issue.long',
        'rally.plan.list.title',
        'rally.plan.list.new',
        'rally.plan.list.newBody',
        'rally.plan.list.drafts',
        'rally.plan.list.saved',
        'rally.plan.list.offline',
        'rally.plan.list.full',
        'rally.plan.list.changed',
        'rally.plan.list.unfinished',
        'rally.plan.goneTitle',
        'rally.plan.gone',
        'rally.plan.mapPlace',
        'rally.plan.mapRoute',
        // Ende Planer.
        'rally.meet.card.title',
        'rally.meet.card.body',
        'rally.meet.next',
        'rally.meet.done',
        'rally.meet.failed',
        'rally.meet.plan.title',
        'rally.meet.plan.place',
        'rally.meet.plan.none',
        'rally.meet.phones.title',
        'rally.meet.phones.team',
        'rally.meet.phones.teamBody',
        'rally.meet.phones.own',
        'rally.meet.phones.ownBody',
        'rally.meet.phones.coins',
        'rally.meet.phones.fixed',
        'rally.meet.when.title',
        'rally.meet.when.today',
        'rally.meet.when.tomorrow',
        'rally.meet.when.otherDay',
        'rally.meet.when.open',
        'rally.meet.when.clock',
        'rally.meet.when.otherTime',
        'rally.meet.when.noTime',
        'rally.meet.when.late',
        'rally.meet.guests.title',
        'rally.meet.guests.bodyTeams',
        'rally.meet.guests.bodyLead',
        'rally.meet.guests.bodyOwn',
        'rally.meet.guests.placeholder',
        'rally.meet.guests.field',
        'rally.meet.guests.add',
        'rally.meet.guests.count.one',
        'rally.meet.guests.count.other',
        'rally.meet.guests.skip',
        'rally.meet.guests.twice',
        'rally.meet.guests.full',
        'rally.meet.guests.remove',
        'rally.meet.guests.none',
        'rally.meet.teams.title',
        'rally.meet.teams.body',
        'rally.meet.teams.count.one',
        'rally.meet.teams.count.other',
        'rally.meet.name.title',
        'rally.meet.name.field',
        'rally.meet.name.mine',
        'rally.meet.name.mineHint',
        'rally.meet.name.bad',
        'rally.meet.create',
        'rally.meet.fail.plan',
        'rally.meet.fail.errors',
        'rally.meet.fail.limit',
        'rally.meet.fail.past',
        'rally.meet.fail.notListed',
        'rally.meet.fail.taken',
        'rally.meet.fail.elsewhere',
        'rally.meet.home.title',
        'rally.meet.home.guestTitle',
        'rally.meet.home.inDays.one',
        'rally.meet.home.inDays.other',
        'rally.meet.home.past',
        'rally.meet.home.pastBody',
        'rally.meet.home.noDate',
        'rally.meet.home.at',
        'rally.meet.home.localTime',
        'rally.meet.home.place',
        'rally.meet.home.open',
        'rally.meet.home.running',
        'rally.meet.home.leading',
        'rally.meet.invite.title',
        'rally.meet.invite.teams',
        'rally.meet.invite.own',
        'rally.meet.invite.send',
        'rally.meet.invite.again',
        'rally.meet.share.intro',
        'rally.meet.share.when',
        'rally.meet.share.where',
        'rally.meet.share.teams',
        'rally.meet.share.own',
        'rally.meet.row.when',
        'rally.meet.row.guests',
        'rally.meet.row.phones',
        'rally.meet.row.teams',
        'rally.meet.row.split',
        'rally.meet.row.change',
        'rally.meet.split.title',
        'rally.meet.split.draw',
        'rally.meet.split.drawBody',
        'rally.meet.split.choose',
        'rally.meet.split.chooseBody',
        'rally.meet.split.fixed',
        'rally.meet.split.fixedBody',
        'rally.meet.split.leadPlays',
        'rally.meet.split.leadPlaysBody',
        'rally.meet.joined.none',
        'rally.meet.joined.one',
        'rally.meet.joined.other',
        'rally.meet.go',
        'rally.meet.cancel',
        'rally.meet.cancelTitle',
        'rally.meet.cancelBody',
        'rally.meet.missing.title',
        'rally.meet.missing.body',
        'rally.meet.missing.bodyOwn',
        'rally.meet.missing.all',
        'rally.meet.missing.some',
        'rally.meet.missing.notJoined',
        'rally.meet.missing.few',
        'rally.meet.missing.fewTeams',
        'rally.meet.missing.here',
        'rally.meet.missing.away',
        'rally.meet.missing.draw',
        'rally.meet.split.show',
        'rally.meet.split.fit',
        'rally.meet.split.without',
        'rally.meet.split.nobody',
        'rally.meet.split.again',
        'rally.meet.split.againBody',
        'rally.meet.split.move',
        'rally.meet.split.toPhones',
        'rally.meet.connect.title',
        'rally.meet.connect.body',
        'rally.meet.connect.waiting',
        'rally.meet.connect.ready',
        'rally.meet.connect.all',
        'rally.meet.connect.some',
        'rally.meet.connect.mine',
        'rally.meet.connect.mineNone',
        'rally.meet.connect.free',
        'rally.meet.connect.freeBody',
        'rally.meet.connect.freeYes',
        'rally.meet.start',
        'rally.meet.start.needNet',
        'rally.meet.start.withoutTitle',
        'rally.meet.start.withoutPhones',
        'rally.meet.start.withoutPeople',
        'rally.meet.start.withoutYes',
        'rally.meet.start.wait',
        'rally.meet.start.twoPhones',
        'rally.meet.start.twoPeople',
        'rally.meet.and',
        'rally.meet.run.title',
        'rally.meet.run.progress',
        'rally.meet.run.finished',
        'rally.meet.run.noPhone',
        'rally.meet.run.spare',
        'rally.meet.guest.hello',
        'rally.meet.guest.helloPhone',
        'rally.meet.guest.bring',
        'rally.meet.guest.bringOwn',
        'rally.meet.guest.meanwhile',
        'rally.meet.guest.draw',
        'rally.meet.guest.drawBody',
        'rally.meet.guest.choose',
        'rally.meet.guest.chooseOwn',
        'rally.meet.guest.takenRow',
        'rally.meet.guest.playsFor',
        'rally.meet.guest.youPlayFor',
        'rally.meet.guest.soon',
        'rally.meet.guest.share',
        'rally.meet.guest.other',
        'rally.meet.guest.coins',
        'rally.meet.guest.noCoins',
        'rally.meet.guest.leave',
        'rally.meet.guest.leaveTitle',
        'rally.meet.guest.leaveBody',
        'rally.meet.guest.leaveYes',
        'rally.meet.guest.host',
        'rally.meet.late.title',
        'rally.meet.late.body',
        'rally.meet.late.take',
        'rally.meet.late.takeBody',
        'rally.meet.late.takeYes',
        'rally.meet.late.active',
        'rally.meet.late.elsewhere',
        'rally.meet.late.replaced',
        'rally.meet.late.replacedBody',
        'rally.meet.late.pick',
        'rally.meet.over.gone',
        'rally.meet.trial.plan',
        'rally.meet.trial.invite',
        'rally.meet.join.phone',
        'rally.meet.join.people',
        // Unterwegs leiten (R17).
        'rally.lead.minutes',
        'rally.lead.minutesLeft.one',
        'rally.lead.minutesLeft.other',
        'rally.lead.endsAt',
        'rally.lead.timeUp',
        'rally.lead.noLimit',
        'rally.lead.noLimitBody',
        'rally.lead.message',
        'rally.lead.close',
        'rally.lead.time',
        'rally.lead.more',
        'rally.lead.short',
        'rally.lead.shortBody',
        'rally.lead.shortHelp',
        'rally.lead.read.none',
        'rally.lead.read.some',
        'rally.lead.read.all',
        'rally.lead.teams',
        'rally.lead.next',
        'rally.lead.sign.now',
        'rally.lead.sign.one',
        'rally.lead.sign.other',
        'rally.lead.silent',
        'rally.lead.silentBody',
        'rally.lead.excluded',
        'rally.lead.noMap',
        'rally.lead.message.title',
        'rally.lead.message.body',
        'rally.lead.message.own',
        'rally.lead.message.send',
        'rally.lead.message.quote',
        'rally.lead.message.sent',
        'rally.lead.phrase.toFinish',
        'rally.lead.phrase.meetingPointMoved',
        'rally.lead.phrase.takeBreak',
        'rally.lead.phrase.hurryUp',
        'rally.lead.phrase.unknown',
        'rally.lead.close.title',
        'rally.lead.close.body',
        'rally.lead.close.none',
        'rally.lead.close.one',
        'rally.lead.close.other',
        'rally.lead.close.all',
        'rally.lead.close.closed',
        'rally.lead.close.ask',
        'rally.lead.close.askPoints',
        'rally.lead.close.askEnd',
        'rally.lead.close.askFinal',
        'rally.lead.close.yes',
        'rally.lead.close.done',
        'rally.lead.time.fine',
        'rally.lead.time.auto',
        'rally.lead.time.add',
        'rally.lead.time.addBody',
        'rally.lead.time.max',
        'rally.lead.time.added',
        'rally.lead.time.closeBody',
        'rally.lead.time.call',
        'rally.lead.time.callBody',
        'rally.lead.end',
        'rally.lead.endTitle',
        'rally.lead.endBody',
        'rally.lead.points',
        'rally.lead.pointsBody',
        'rally.lead.exclude',
        'rally.lead.excludeBody',
        'rally.lead.readmit',
        'rally.lead.readmitBody',
        'rally.lead.freeBody',
        'rally.lead.free',
        'rally.lead.entries',
        'rally.lead.undo',
        'rally.lead.undoOf',
        'rally.lead.points.title',
        'rally.lead.points.less',
        'rally.lead.points.more',
        'rally.lead.points.plus.one',
        'rally.lead.points.plus.other',
        'rally.lead.points.minus.one',
        'rally.lead.points.minus.other',
        'rally.lead.points.why',
        'rally.lead.points.own',
        'rally.lead.points.save',
        'rally.lead.points.saved',
        'rally.lead.reason.closed',
        'rally.lead.reason.taxi',
        'rally.lead.reason.costume',
        'rally.lead.reason.question',
        'rally.lead.reason.undo',
        'rally.lead.spare',
        'rally.lead.spareBody',
        'rally.lead.join',
        'rally.lead.joinBody',
        'rally.lead.leads',
        'rally.lead.leads.row',
        'rally.lead.leads.onlyMe',
        'rally.lead.leads.body',
        'rally.lead.leads.host',
        'rally.lead.leads.leads',
        'rally.lead.leads.nobody',
        'rally.lead.leads.phone',
        'rally.lead.leads.loose',
        'rally.lead.leads.ask',
        'rally.lead.leads.askPhone',
        'rally.lead.leads.askBody',
        'rally.lead.leads.yes',
        'rally.lead.leads.stop',
        'rally.lead.leads.stopBody',
        'rally.lead.leads.stopYes',
        'rally.lead.open',
        'rally.lead.back',
        'rally.lead.fail.account',
        'rally.lead.fail.leads',
        'rally.lead.fail.entries',
        'rally.lead.fail.text',
        'rally.lead.fail.final',
        'rally.lead.fail.notLead',
        'rally.lead.erase',
        'rally.lead.erase.title',
        'rally.lead.erase.body',
        'rally.lead.erase.yes',
        'rally.news.message',
        'rally.news.messageLead',
        'rally.news.time',
        'rally.news.closed',
        'rally.news.closedBody',
        'rally.news.excluded',
        'rally.news.excludedBody',
        'rally.news.readmitted',
        'rally.news.readmittedBody',
        'rally.news.back',
        'rally.news.read',
        'rally.news.arrived',
        'rally.notice.closed',
        'rally.score.closed',
        'rally.score.others',
        'rally.lead.trial.later',
        'rally.lead.trial.quiet',
        'rally.lead.trial.loud',
        // Das Finale (R18).
        'rally.reveal.title',
        'rally.reveal.estimate',
        'rally.reveal.places',
        'rally.reveal.here',
        'rally.reveal.soon',
        'rally.reveal.open.one',
        'rally.reveal.open.other',
        'rally.reveal.open.none',
        'rally.reveal.follows',
        'rally.reveal.leadBody',
        'rally.reveal.points',
        'rally.reveal.pointsAnd.one',
        'rally.reveal.pointsAnd.other',
        'rally.reveal.byLead',
        'rally.reveal.go.estimate',
        'rally.reveal.go.next',
        'rally.reveal.go.value',
        'rally.reveal.go.places',
        'rally.reveal.go.place',
        'rally.reveal.go.winner',
        'rally.reveal.go.end',
        'rally.reveal.skip',
        'rally.reveal.skip.title',
        'rally.reveal.skip.body',
        'rally.reveal.skip.yes',
        'rally.reveal.at',
        'rally.reveal.atOf',
        'rally.reveal.guesses',
        'rally.reveal.noGuess',
        'rally.reveal.noGuessOf',
        'rally.reveal.off',
        'rally.reveal.exact',
        'rally.reveal.you',
        'rally.reveal.backToFront',
        'rally.reveal.secret',
        'rally.reveal.secretRange',
        'rally.reveal.winner',
        'rally.reveal.tie',
        'rally.reveal.nobody',
        'rally.reveal.nobodyBody',
        'rally.reveal.faster',
        'rally.reveal.said',
        'rally.reveal.leaveBody',
        'rally.reveal.offline',
        'rally.reveal.silent',
        'rally.reveal.changePoints',
        'rally.reveal.own.title',
        'rally.reveal.own.body',
        'rally.reveal.own.action',
        'rally.guess.label',
        'rally.guess.rule',
        'rally.guess.unreadable',
        'rally.guess.done',
        'rally.guess.later',
        'rally.guess.yours',
        'rally.score.guessed',
        'rally.late.guessed',
        'rally.done.planned',
        'rally.done.plannedWaiting',
        'rally.reward.notPlaying',
        'rally.reward.placesOpen',
        'rally.reward.tooFewFact',
        'rally.reward.phoneOnly',
        'rally.result.answers',
        'rally.result.knew',
        'rally.result.knewNone',
        'rally.result.closed',
        'rally.result.value',
        'rally.result.best',
        'rally.result.own',
        'rally.result.noSolutions',
        'rally.lead.endAsk.body',
        'rally.lead.endAsk.onWay',
        'rally.lead.endAsk.silent',
        'rally.trial.estimate',
        // Ende geplante Runde.
        'rally.round.loading',
        'rally.round.needsNet',
        'rally.round.retry',
        'rally.round.none',
        'rally.sync.offline',
        'rally.sync.off',
        'rally.sync.refreshing',
        'rally.sync.update',
        'rally.time.left',
        'rally.time.seconds',
        'rally.time.five',
        'rally.way.cannotReach',
        'rally.way.cannotBody',
        'rally.way.reportedNote',
        'rally.way.skip',
        'rally.way.skipBody',
        'rally.way.locationOff',
        'rally.way.locationAsk',
        'rally.way.mapsFailed',
        'rally.way.openSettings',
        'rally.sent.title',
        'rally.sent.body',
        'rally.sent.secondTry',
        'rally.late.right',
        'rally.late.wrong',
        'rally.late.open',
        'rally.late.show',
        'rally.late.back',
        'rally.answer.mateWrong',
        'rally.answer.wrong',
        'rally.answer.giveUp',
        'rally.answer.lapsed',
        'rally.answer.inFact',
        'rally.answer.toResult',
        'rally.hint.offline',
        'rally.notice.faster',
        'rally.notice.ownPhone',
        'rally.notice.movedOn',
        'rally.notice.notReadable',
        'rally.notice.tooLate',
        'rally.notice.lost',
        'rally.notice.ok',
        'rally.failure.offline',
        // Leere Karte ohne Netz (P145, E-876).
        'rally.map.offline',
        'rally.last.body',
        'rally.last.offline',
        'rally.done.title',
        'rally.done.body',
        'rally.done.waiting',
        'rally.done.finished',
        'rally.leave.body',
        'rally.leave.lastOfTeam',
        'rally.leave.last',
        'rally.end.button',
        'rally.end.title',
        'rally.end.body',
        'rally.end.confirm',
        'rally.end.cancel',
        'rally.score.stations',
        'rally.score.open',
        'rally.score.skipped',
        'rally.score.wrong',
        'rally.score.waiting',
        'rally.fact.collected',
        'rally.fact.archived',
        'rally.fact.guest',
        'rally.fact.offline',
        'rally.end.timeUp',
        'rally.end.byLead',
        'rally.end.stats.answered',
        'rally.speed.notFinished',
        'rally.speed.skipped',
        'rally.speed.tooManyReported',
        'rally.speed.tooFast',
        'rally.cancelled.title',
        'rally.cancelled.byLead',
        'rally.cancelled.expired',
        'rally.reward.coins.one',
        'rally.reward.coins.other',
        'rally.reward.paid',
        'rally.reward.claiming',
        'rally.reward.waiting',
        'rally.reward.later',
        'rally.reward.none',
        'rally.reward.left',
        'rally.reward.alone',
        'rally.reward.tooFew',
        'rally.reward.tooManyReported',
        'rally.reward.joinedLate',
        'rally.reward.alreadyToday',
        'rally.reward.guestTitle',
        'rally.reward.guestBody',
        // Ende der Runde.
        // P130: Ortsfragen. Einwilligung, Beleg, verlorene Antwort und
        // Pause kennt die PWA nicht. Wortlaut aus
        // `nv1-kommentare-faelle.md` Abschnitt 6, vorläufig.
        'placeQuestions.agree',
        'placeQuestions.alreadyAnswered',
        'placeQuestions.alreadyReported',
        'placeQuestions.answer',
        'placeQuestions.collectFirst',
        'placeQuestions.consent',
        'placeQuestions.consentFailed',
        'placeQuestions.counterAria',
        'placeQuestions.day.1',
        'placeQuestions.day.2',
        'placeQuestions.day.3',
        'placeQuestions.day.4',
        'placeQuestions.day.5',
        'placeQuestions.day.6',
        'placeQuestions.day.7',
        'placeQuestions.decline',
        'placeQuestions.discard',
        'placeQuestions.fetchAgain',
        'placeQuestions.fromSheet',
        'placeQuestions.fromStory',
        'placeQuestions.left.one',
        'placeQuestions.left.other',
        'placeQuestions.limit',
        'placeQuestions.limitLater',
        'placeQuestions.linkFailed',
        'placeQuestions.lost',
        'placeQuestions.newVersion',
        'placeQuestions.none',
        'placeQuestions.nothing',
        'placeQuestions.offline',
        'placeQuestions.paused',
        'placeQuestions.purchased.one',
        'placeQuestions.purchased.other',
        'placeQuestions.report',
        'placeQuestions.reportFailed',
        'placeQuestions.reportIntro',
        'placeQuestions.reportReason.inappropriate',
        'placeQuestions.reportReason.other',
        'placeQuestions.reportReason.source_mismatch',
        'placeQuestions.reportReason.untrue',
        'placeQuestions.reported',
        'placeQuestions.retry',
        'placeQuestions.revised',
        'placeQuestions.setting',
        'placeQuestions.settingSub',
        'placeQuestions.signedOut',
        'placeQuestions.syncing',
        'placeQuestions.today',
        'placeQuestions.tomorrow',
        'placeQuestions.wait',
        'placeQuestions.yourQuestion',
        // P129: Kommentare und Herzen. Prüfung, Grenzen,
        // Entwurf und Prüfseite kennt die PWA nicht. Wortlaut aus
        // `nv1-kommentare-faelle.md` Abschnitt 3, vorläufig.
        // P125: der Rundgang. Der Prototyp zeigt andere Zahlen und hat für die meisten
        // Lagen keinen Satz.
        'walk.wish.title',
        'walk.wish.highlights',
        'walk.wish.all',
        'walk.noTours',
        'walk.allKnown',
        'walk.almostAllKnown',
        'walk.elsewhere',
        'walk.retry',
        'walk.start.here',
        'walk.start.highlights',
        'walk.start.onFoot.one',
        'walk.start.onFoot.other',
        'walk.start.away',
        'walk.start.elsewhereSub',
        'walk.start.onMap',
        'walk.start.searchTitle',
        'walk.start.pinTitle',
        'walk.around.many',
        'walk.around.some',
        'walk.around.few',
        'walk.around.none',
        'walk.time.title',
        'walk.time.unit',
        'walk.time.spoken',
        'walk.tooShort.now',
        'walk.filled',
        'walk.filled.highlights.one',
        'walk.filled.highlights.other',
        'walk.filled.matching.one',
        'walk.filled.matching.other',
        'walk.filled.others.one',
        'walk.filled.others.other',
        'walk.filled.none',
        'walk.overview.topics',
        'walk.overview.start',
        'walk.overview.time',
        'walk.overview.stops',
        'walk.stops.highlight',
        'walk.stops.least',
        'walk.map.city',
        'walk.map.start',
        'walk.map.route',
        'walk.minutes',
        'walk.replan',
        'walk.replanAsk',
        'walk.keepStops',
        'walk.loading',
        'walk.loadFailed',
        'walk.tooFew',
        'walk.tooShort',
        'walk.short',
        'walk.matches',
        'walk.start.title',
        'walk.start.imprecise',
        'walk.start.share',
        'walk.start.off',
        'walk.start.settings',
        'walk.start.useHere',
        'walk.start.moveMap',
        'walk.note.proposal',
        'walk.note.meters',
        'walk.note.onFoot',
        'walk.note.longer',
        'walk.note.open',
        'walk.stopsGone',
        'walk.allCollected',
        'walk.collected.one',
        'walk.collected.other',
        'walk.go',
        'walk.away',
        'walk.tooFar',
        'walk.replanHere',
        'walk.needsLocation',
        'walk.searching',
        'walk.stop',
        'walk.detour',
        'walk.resume',
        'walk.row',
        'walk.direction',
        'walk.collect',
        'walk.skip',
        'walk.skipAria',
        'walk.unskip',
        'walk.unskipAria',
        'walk.reached',
        'walk.skipped',
        'walk.gone',
        'walk.allStops',
        'walk.fewerStops',
        'walk.end',
        'walk.endAsk',
        'walk.goOn',
        'walk.toStart',
        'walk.toStartSub',
        'walk.endHere',
        'walk.done',
        'walk.doneSub',
        'walk.showResult',
        'walk.stillGoing',
        'walk.storiesGone',
        'walk.waiting',
        'walk.result.title',
        'walk.result.stops',
        'walk.result.detours.one',
        'walk.result.detours.other',
        'walk.result.walked',
        'walk.result.time',
        'walk.result.minutes',
        'walk.result.about',
        'walk.result.ofTotal',
        'walk.reachedAnnounce',
        'walk.homeAnnounce',
        'walk.huntAsk',
        'steps.progress',
        'comments.empty',
        'comments.all',
        'comments.coinsHint',
        'comments.pending',
        'comments.live',
        'comments.credited.one',
        'comments.credited.other',
        'comments.rejected',
        'comments.rejectedBecause',
        'comments.removed',
        'comments.removedBecause',
        'comments.visible',
        'comments.appeal',
        'comments.reason.offensive',
        'comments.reason.sexual',
        'comments.reason.violence',
        'comments.reason.spam',
        'comments.reason.personal_data',
        'comments.reason.impersonation',
        'comments.reason.off_topic',
        'comments.reason.outdated',
        'comments.reason.spoiler',
        'comments.reason.other',
        'comments.failure.notCollected',
        'comments.failure.syncing',
        'comments.failure.usernameRequired',
        'comments.failure.factArchived',
        'comments.failure.link',
        'comments.failure.repeated',
        'comments.failure.factLimit',
        'comments.failure.dayLimit',
        'comments.failure.dayLimitLater',
        'comments.failure.paused',
        'comments.failure.pausedLater',
        'comments.failure.offline',
        'comments.failure.unclear',
        'comments.failure.accountRequired',
        'comments.failure.factUnavailable',
        'comments.failure.disabled',
        'comments.failure.badLength',
        'comments.failure.unexpected',
        'comments.loadFailed',
        'comments.listFailed',
        'comments.today',
        'comments.tomorrow',
        'comments.retry',
        'comments.sendAgain',
        'comments.counterAria',
        'comments.delete',
        'comments.deleteTitle',
        'comments.deleteBody',
        'comments.deleteFailed',
        'comments.nameHidden',
        'comments.you',
        'comments.storyAuthor',
        'comments.more',
        'comments.less',
        'comments.options',
        'comments.language.de',
        'comments.language.en',
        'comments.minutesAgo.one',
        'comments.minutesAgo.other',
        'comments.hoursAgo.one',
        'comments.hoursAgo.other',
        'comments.daysAgo.one',
        'comments.daysAgo.other',
        'comments.likeFailed',
        'comments.likeLimit',
        'comments.likeGone',
        'comments.mine.title',
        'comments.mine.empty',
        'comments.mine.signedOut',
        'comments.mine.storyGone',
        'comments.news.one',
        'comments.news.other',
        'comments.newsAria',
        'comments.review.title',
        'comments.review.pending',
        'comments.review.reported',
        'comments.review.unchecked',
        'comments.review.refused',
        'comments.review.empty',
        'comments.review.notAllowed',
        'comments.review.notReady',
        'comments.review.approve',
        'comments.review.reject',
        'comments.review.remove',
        'comments.review.check',
        'comments.review.restore',
        'comments.review.rejectTitle',
        'comments.review.removeTitle',
        'comments.review.reasonIntro',
        'comments.review.note',
        'comments.review.noteNeeded',
        'comments.review.hits',
        'comments.review.refusals.one',
        'comments.review.refusals.other',
        'comments.review.reports.one',
        'comments.review.reports.other',
        'comments.review.deleted',
        'comments.review.unnamed',
        'comments.review.conflict',
        'comments.review.unclear',
        'comments.name.title',
        'comments.name.body',
        'comments.name.save',
        'comments.name.failed',
        'moderation.blockCommentBody',
        'moderation.reportCommentTitle',
        'moderation.blockUnnamedTitle',
        'moderation.blockUnnamedBody',
        'moderation.blockedUnnamed',
        'comments.appealSubject',
        'moderation.blockPlayerBodyWithComments',
        'moderation.blocks.playerScopeWithComments',
        'moderation.blocks.liftPlayerBodyWithComments',
        'comments.name.hint',
        'daily.circle.intro',
        'daily.circle.label',
        'daily.circle.months',
        'editorial.title',
        'editorial.loading',
        'editorial.loadFailed',
        'editorial.failed.title',
        'editorial.retry',
        'editorial.leave',
        'editorial.noAccount.title',
        'editorial.noAccount.body',
        'editorial.refusal.notAllowed.title',
        'editorial.refusal.notAllowed',
        'editorial.refusal.notAvailableYet.title',
        'editorial.refusal.notAvailableYet',
        'editorial.card.waiting.one',
        'editorial.card.waiting.other',
        'editorial.card.oldest',
        'editorial.card.none',
        'editorial.sinceToday',
        'editorial.since.one',
        'editorial.since.other',
        'editorial.waiting.one',
        'editorial.waiting.other',
        'editorial.intro',
        'editorial.begin',
        'editorial.continue',
        'editorial.checkAgain',
        'editorial.empty.title',
        'editorial.empty.body',
        'editorial.empty.taken.one',
        'editorial.empty.taken.other',
        'editorial.all',
        'editorial.all.taken.one',
        'editorial.all.taken.other',
        'editorial.all.fresh',
        'editorial.all.takenTitle',
        'editorial.decided',
        'editorial.decided.sub',
        'editorial.untitled',
        'editorial.gone.title',
        'editorial.gone.body',
        'editorial.gone.next',
        'editorial.left',
        'editorial.later',
        'editorial.laterBatch',
        'editorial.giveBack',
        'editorial.take',
        'editorial.source',
        'editorial.source.none',
        'editorial.author',
        'editorial.author.none',
        'editorial.place',
        'editorial.place.show',
        'editorial.nearby',
        'editorial.nearby.failed',
        'editorial.second',
        'editorial.secondWith',
        'editorial.remark.unreadable',
        'editorial.remark.published',
        'editorial.remark.noCity',
        'editorial.remark.mine',
        'editorial.remark.nearby',
        'editorial.remark.phone',
        'editorial.remark.mail',
        'editorial.remark.link',
        'editorial.remark.otherCity',
        'editorial.remark.noSource',
        'editorial.back.title',
        'editorial.back.intro',
        'editorial.back.field',
        'editorial.back.again',
        'editorial.back.send',
        'editorial.back.more',
        'editorial.back.more.text',
        'editorial.back.source',
        'editorial.back.source.text',
        'editorial.back.privacy',
        'editorial.back.privacy.text',
        'editorial.back.known',
        'editorial.back.known.text',
        'editorial.back.place',
        'editorial.back.place.text',
        'editorial.back.ad',
        'editorial.back.ad.text',
        'editorial.category.title',
        'editorial.category.change',
        'editorial.language.de',
        'editorial.language.en',
        'editorial.translate.title',
        'editorial.translate.intro',
        'editorial.translate.step1',
        'editorial.translate.step2',
        'editorial.translate.step3',
        'editorial.translate.copy',
        'editorial.translate.copied',
        'editorial.translate.paste',
        'editorial.translate.write',
        'editorial.paste.empty',
        'editorial.paste.same',
        'editorial.paste.unsplit',
        'editorial.compare.title',
        'editorial.compare.intro',
        'editorial.wording.title',
        'editorial.wording.intro',
        'editorial.wording.source',
        'editorial.field.title',
        'editorial.field.body',
        'editorial.field.source',
        'editorial.field.sourceEmpty',
        'editorial.fits',
        'editorial.lastLook.title',
        'editorial.fix',
        'editorial.unfinished',
        'editorial.tooLong',
        'editorial.quality.title',
        'editorial.quality.1',
        'editorial.quality.2',
        'editorial.quality.3',
        'editorial.publish',
        'editorial.undo',
        'editorial.look',
        'editorial.held.approve',
        'editorial.held.back',
        'editorial.held.failed',
        'editorial.held.gone',
        'editorial.state.approve.held',
        'editorial.state.approve.sending',
        'editorial.state.approve.done',
        'editorial.state.back.held',
        'editorial.state.back.sending',
        'editorial.state.back.done',
        'editorial.failure.offline',
        'editorial.failure.unexpected',
        'editorial.failure.notAllowed',
        'editorial.failure.notAvailableYet',
        'editorial.failure.gone',
        'editorial.failure.tooFar',
        'editorial.failure.incomplete',
        'editorial.failure.refused',
        'editorial.sendAgain',
        'editorial.reopen',
        'editorial.photo.row',
        'editorial.photo.row.open',
        'editorial.photo.row.texts',
        'editorial.photo.row.take',
        'editorial.photo.row.refuse',
        'editorial.photo.row.later',
        'editorial.photo.unknown',
        'editorial.photo.title',
        'editorial.photo.intro',
        'editorial.photo.refuse',
        'editorial.photo.later',
        'editorial.photo.label',
        'editorial.photo.loading',
        'editorial.photo.failed',
        'editorial.photo.missing',
        'editorial.photo.gone.title',
        'editorial.photo.gone.body',
        'editorial.photo.unknownStory',
        'editorial.photo.texts.title',
        'editorial.photo.texts.intro',
        'editorial.photo.texts.same',
        'editorial.photo.text.de',
        'editorial.photo.text.en',
        'editorial.photo.show',
        'editorial.photo.why',
        'editorial.photo.why.intro',
        'editorial.photo.whyRemove',
        'editorial.photo.whyRemove.intro',
        'editorial.photo.reason.person',
        'editorial.photo.reason.plate',
        'editorial.photo.reason.wrongPlace',
        'editorial.photo.reason.notOwn',
        'editorial.photo.reason.blurry',
        'editorial.photo.reason.unsuitable',
        'editorial.photo.back.waits',
        'editorial.photo.back.refused',
        'editorial.photos.waiting.one',
        'editorial.photos.waiting.other',
        'editorial.photos.reported',
        'editorial.photos.off',
        'editorial.photos.title',
        'editorial.photos.intro',
        'editorial.photos.empty',
        'editorial.photos.hidden',
        'editorial.photos.stillShown',
        'editorial.photo.of',
        'editorial.photo.ofUnknown',
        'editorial.photo.report.hidden',
        'editorial.photo.report.published',
        'editorial.photo.report.label',
        'editorial.photo.report.before',
        'editorial.photo.report.depictsMe',
        'editorial.photo.report.myPhoto',
        'editorial.photo.restore',
        'editorial.photo.keep',
        'editorial.photo.remove',
        'editorial.photo.held.with',
        'editorial.photo.held.without',
        'editorial.photo.held.approve',
        'editorial.photo.held.reject',
        'editorial.photo.held.restore',
        'editorial.photo.held.remove',
        'editorial.photo.held.failed',
        'editorial.photo.held.gone',
        'editorial.photo.state.approve.held',
        'editorial.photo.state.approve.done',
        'editorial.photo.state.reject.held',
        'editorial.photo.state.reject.done',
        'editorial.photo.state.restore.held',
        'editorial.photo.state.restore.done',
        'editorial.photo.state.remove.held',
        'editorial.photo.state.remove.done',
        'editorial.photo.failure.gone',
        'editorial.photo.failure.refused',
        'editorial.photo.now.published',
        'editorial.photo.now.hidden',
        'editorial.photo.now.rejected',
        'editorial.photo.now.removed',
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
        'medal.tier.bronze': 'Bronze heißt auf Englisch Bronze (medals.jsx)',
        'medal.tier.gold': 'Gold heißt auf Englisch Gold (medals.jsx)',
        'fact.shareText':
            'Markenname, Mittelpunkt und Titel, sprachfrei wie '
            '"FACT · " in daily.shareText (P94)',
        'profil.version': 'Version heißt auf Englisch Version (P83)',
        'walk.wish.highlights': 'Highlights sagt man in beiden (P133)',
        'walk.stops.highlight': 'Highlight sagt man in beiden (P133)',
        'walk.overview.start': 'Start heißt auf Englisch Start (P133)',
        'walk.time.spoken': 'nur Platzhalter und Kommas (P133)',
        'rally.plan.row.title': 'Name heißt auf Englisch Name (R14)',
        'rally.plan.row.peopleTeams': 'nur Platzhalter und „in“ (R14)',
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
    // Englisch nur die Wörter aus der Wortliste ersetzt (P121, E-567).
    // `map.locPrime.bodyTrue` stand hier bis P83 mit Janeks Satz aus J13. Der
    // war falsch (E-238) und ist ersetzt, die Wache dafür steht in der
    // Gruppe „P83“ unten.
    const Map<String, (String, String)> decided = <String, (String, String)>{
      'tour.journal.body': (
        'Im Reisebuch findest du jede Geschichte wieder, die du gesammelt hast.',
        'Your travel book keeps every story you’ve collected.',
      ),
      'challenge.hero.descSolo': (
        'Entschlüssele Hinweise, löse Rätsel direkt vor Ort und sammle dabei Fakten.',
        'Crack the clues, solve puzzles on the spot and collect stories as you go.',
      ),
      'tour.hunt.title': ('Schnitzeljagd', 'Scavenger hunt'),
      'challenge.hotspot.noCityHere': (
        'Hier gibt es FACT noch nicht. Schieb die Karte in eine unserer Städte und starte dort.',
        'FACT isn’t here yet. Move the map to one of our cities and start there.',
      ),
    };

    for (final MapEntry<String, (String, String)> entry in decided.entries) {
      test(entry.key, () {
        expect(AppStrings.of(AppLanguage.de).text(entry.key), entry.value.$1);
        expect(AppStrings.of(AppLanguage.en).text(entry.key), entry.value.$2);
      });
    }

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
    const String key = 'fact.head.pictureLabel';

    test('liefert den Wortlaut in beiden Sprachen', () {
      expect(
        AppStrings.of(AppLanguage.de).text(key, params: {'what': 'Isar'}),
        'Bild: Isar',
      );
      expect(
        AppStrings.of(AppLanguage.en).text(key, params: {'what': 'Isar'}),
        'Picture: Isar',
      );
    });

    test('ein vergessener Platzhalter fällt im Debug-Lauf auf', () {
      // Dieselbe Zusicherung wie für erzeugte Texte: `_interpolate` prüft am
      // Ende, dass keine Klammer stehen geblieben ist.
      expect(
        () => AppStrings.of(AppLanguage.de).text(key),
        throwsA(isA<AssertionError>()),
      );
    });

    test('hasText kennt den Ergänzungs-Schlüssel', () {
      for (final language in AppLanguage.values) {
        expect(AppStrings.of(language).hasText(key), isTrue);
      }
    });

    test('textKeys bleibt die reine PWA-Fläche', () {
      // Die Ergänzung darf die Paritätszahlen nicht verschieben, sonst
      // verliert `app_strings_parity_test.dart` seine Aussage.
      expect(AppStrings.of(AppLanguage.de).textKeys.contains(key), isFalse);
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
    test('die Zeile zum Stadtbild nennt jede Stadt in der Sprache der App '
        '(J172)', () {
      const Map<String, String> city = <String, String>{'city': 'Rom'};
      final AppStrings de = AppStrings.of(AppLanguage.de);
      final AppStrings en = AppStrings.of(AppLanguage.en);
      expect(de.text('fact.head.viewOver', params: city), 'Blick über Rom');
      expect(en.text('fact.head.viewOver', params: city), 'View over Rom');
      expect(de.text('fact.head.photoOf', params: city), 'Foto aus Rom');
      expect(en.text('fact.head.photoOf', params: city), 'Photo of Rom');
    });

    test('die Platzhalterzeile ist je Sprache eine andere', () {
      // `screen-fact.jsx:474`, beide Wortlaute stehen dort. Gegenprobe zu
      // einer Abschrift, die beide Karten gleich füllt.
      // Aus der Quelle erzeugt: `translations.jsx:929` (DE) und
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

    test('die Platzhalterzeile kommt aus der PWA-Fläche', () {
      for (final language in AppLanguage.values) {
        expect(
          AppStrings.of(language).textKeys.contains('fact.sourceMissing'),
          isTrue,
        );
      }
    });
  });

  group('Der Schnitzeljagd-Assistent', () {
    test('die eigenen Schlüssel bleiben aus der PWA-Fläche heraus', () {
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
          ).text('map.locPrime.details').replaceAll('\n\n', ' ');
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

      test('der kurze Text und der Link, freigegeben am 23.12. (J173)', () {
        final AppStrings de = AppStrings.of(AppLanguage.de);
        final AppStrings en = AppStrings.of(AppLanguage.en);
        expect(
          de.text('map.locPrime.short'),
          'FACT zeigt dir Geschichten in deiner Nähe und prüft beim Sammeln, '
          'ob du vor Ort bist. Dafür braucht die App deinen Standort.',
        );
        expect(
          de.text('map.locPrime.detailsLink'),
          'Was mit deinem Standort passiert',
        );
        expect(
          en.text('map.locPrime.short'),
          'FACT shows you stories nearby and checks that you’re there when '
          'you collect one. For that, the app needs your location.',
        );
        expect(
          en.text('map.locPrime.detailsLink'),
          'What happens with your location',
        );
      });

      test('der lange Text aus J84 steht Wort für Wort dahinter', () {
        String details(AppLanguage language) => AppStrings.of(
          language,
        ).text('map.locPrime.details').replaceAll('\n\n', ' ');
        expect(
          details(AppLanguage.de),
          'Damit FACT dir zeigt, was um dich herum passiert ist, braucht die '
          'App deinen Standort. FACT bekommt ihn nur, wenn du etwas tust, das '
          'ihn braucht. Beim Sammeln prüfen wir damit, ob du vor Ort bist. '
          'Solange du dir mit „Weg zeigen“ einen Weg anzeigen lässt, geht er '
          'über unseren Server an den Dienst openrouteservice, der den Fußweg '
          'berechnet. Planst du einen Rundgang, geht auch dessen Startpunkt '
          'dorthin. Eine Geschichte, die du selbst einreichst, speichern wir '
          'mit ihrem Ort. Das ist dein Standort, wenn du keine andere Stelle '
          'auf der Karte wählst.',
        );
        expect(
          details(AppLanguage.en),
          'To show you what happened right where you are standing, FACT needs '
          'your location. FACT only receives it when you do something that '
          'needs it. When you collect a story, we use it to check that you are '
          'really there. While you have FACT show you the way to a story, it '
          'goes through our server to openrouteservice, a service that works '
          'out the walking route. When you plan a tour, its starting point '
          'goes there too. A story you submit yourself is saved with '
          'its place. That is your location unless you pick a different spot '
          'on the map.',
        );
      });
    },
  );

  test('Tipps kosten keine Coins, die Coin-Blase behauptet das auch nicht '
      '(P121, E-568)', () {
    final String de = AppStrings.of(
      AppLanguage.de,
    ).text('map.coinsWithAccount');
    final String en = AppStrings.of(
      AppLanguage.en,
    ).text('map.coinsWithAccount');
    expect(de, isNot(contains('Tipps')));
    expect(de, contains('gelöste Rätsel'));
    expect(en, isNot(contains('hint')));
    expect(en, contains('solving puzzles'));
  });
}
