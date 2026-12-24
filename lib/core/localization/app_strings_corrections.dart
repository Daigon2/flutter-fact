import 'package:fact_app/core/localization/app_language.dart';

/// Texte des Prototyps, die in dieser App anders lauten (P121, E-567).
///
/// `generated/` kommt aus dem Prototyp und wird bei jedem Lauf von
/// `tool/generate_i18n.dart` überschrieben, `app_strings_supplement.dart` darf
/// nur Schlüssel tragen, die dort fehlen. Diese Datei ist der Weg für einen
/// Text, den es dort gibt und der hier besser sein soll. Sie gilt vor der
/// erzeugten Tabelle.
///
/// `was` ist der Text, der ersetzt wird. Ändert ihn der Prototyp, wird
/// `app_strings_corrections_test.dart` rot, und jemand entscheidet neu. So
/// überstimmt hier nichts unbemerkt.
///
/// Englisch: ein Wort je Sache (story, puzzle, hint, stop, shop, avatar,
/// leaderboard, email) und was übersetzt klang. Deutsch: nur, was nicht stimmt.
const Map<AppLanguage, Map<String, ({String was, String now})>>
correctedTextsByLanguage = <AppLanguage, Map<String, ({String was, String now})>>{
  AppLanguage.de: <String, ({String was, String now})>{
    // P121, E-639: die Sticker sind noch Entwürfe und nicht zu kaufen. Wohin
    // einer klebt, steht an ihm selbst (`kiosk.stickerOn`).
    'kiosk.catBookSub': (
      was:
          'Ein Einband gilt für alle Bände. Sticker kleben auf dem Band ihrer Stadt.',
      now: 'Ein Einband gilt für alle Bände.',
    ),
    'profil.kioskTileSub': (
      was: 'Kleidung für deinen Avatar, Rahmen, Sticker und Extras',
      now: 'Kleidung für deinen Avatar, Rahmen und Extras',
    ),
    // P144 (J129, J184): ein Name je Sache, auch auf Deutsch.
    'cat.fun': (was: 'Fun-Fact', now: 'Kurioses'),
    'cat.geo': (was: 'Geografie', now: 'Geografie & Natur'),
    'challenge.easy': (was: 'Besucher', now: 'Leicht'),
    'challenge.medium': (was: 'Entdecker', now: 'Mittel'),
    'challenge.hard': (was: 'Urgestein', now: 'Schwer'),
    // P140: das Zeichen steht gezeichnet daneben, nicht im Text.
    'challenge.pills.photo': (
      was: '🧩 Von Fakt zu Fakt',
      now: 'Von Fakt zu Fakt',
    ),
    'challenge.pills.routes': (
      was: '🕵️ Versteckte Spuren',
      now: 'Versteckte Spuren',
    ),
    'challenge.pills.stops': (was: '🔐 Rätsel vor Ort', now: 'Rätsel vor Ort'),
    'fact.gpsRequired': (
      was: '📍 Sammeln geht nur vor Ort (Standort ist aus)',
      now: 'Sammeln geht nur vor Ort (Standort ist aus)',
    ),
    // P133: kürzer, und so spricht auch jemand.
    'tour.genre.people.label': (was: 'Persönlichkeit', now: 'Menschen'),
    // P134: aus dem Ballon neben der Figur ist ein Kreis mit festem Platz
    // geworden.
    'daily.settingSub': (
      was: 'Goldener Ballon neben deiner Figur',
      now: 'Goldener Kreis auf der Karte',
    ),
    // P140: Das Zeichen steht als `SymbolIcon` neben dem Text.
    'audio.dialog.title': (
      was: '🎧 Audio-Guide aktivieren',
      now: 'Audio-Guide aktivieren',
    ),
    'wallet.savedEmpty': (
      was:
          'Noch nichts gemerkt. Tippe in einer Geschichte auf 🔖, dann findest du sie hier wieder.',
      now:
          'Noch nichts gemerkt. Tippe in einer Geschichte auf das Lesezeichen, dann findest du sie hier wieder.',
    ),
    'tour.start.here': (was: '📍 Mein Standort', now: 'Mein Standort'),
    'tour.start.other': (was: '🚩 Anderer Ort', now: 'Anderer Ort'),
    // E-841: Haken und Pfeil stehen gezeichnet neben dem Text.
    'cityintro.cta': (was: "Los geht's →", now: "Los geht's"),
    'daily.collected': (
      was: 'Hast du schon vor Ort gesammelt ✓',
      now: 'Hast du schon vor Ort gesammelt',
    ),
    'daily.intro.saved': (
      was: 'Auf deiner Reiseliste ✓',
      now: 'Auf deiner Reiseliste',
    ),
    'fact.collect': (
      was: '✓ Fakt sammeln · +{coins} Coins · +{xp} XP',
      now: 'Fakt sammeln · +{coins} Coins · +{xp} XP',
    ),
    'onboarding.loginBtn': (was: 'Anmelden →', now: 'Anmelden'),
    'profil.signInOrCreate': (
      was: 'Anmelden / Konto erstellen →',
      now: 'Anmelden / Konto erstellen',
    ),
    'puzzle.seeResults': (
      was: 'Ergebnisse ansehen →',
      now: 'Ergebnisse ansehen',
    ),
    'puzzle.solved': (was: '✓ Gelöst!', now: 'Gelöst!'),
    'puzzle.toNextStation': (
      was: 'Zur nächsten Station →',
      now: 'Zur nächsten Station',
    ),
    'splash.createAccountCta': (
      was: 'Jetzt registrieren →',
      now: 'Jetzt registrieren',
    ),
  },
  AppLanguage.en: <String, ({String was, String now})>{
    'audio.dialog.activate': (was: 'Activate', now: 'Turn on'),
    'audio.dialog.title': (
      was: '🎧 Activate Audio Guide',
      now: 'Turn on the audio guide',
    ),
    'wallet.savedEmpty': (
      was: "Nothing saved yet. Tap 🔖 in any story and you'll find it here.",
      now:
          "Nothing saved yet. Tap the bookmark in any story and you'll find it here.",
    ),
    'audio.listenAria': (
      was: 'Read this fact aloud',
      now: 'Read this story aloud',
    ),
    'audio.settings.section': (was: 'Audio Guide', now: 'Audio guide'),
    'audio.splash.button': (was: 'Audio Guide', now: 'Audio guide'),
    'audio.teaserRest': (
      was: 'You will hear the rest once you are there.',
      now: 'You’ll hear the rest once you’re there.',
    ),
    'auth.defaultName': (was: 'Traveler', now: 'Traveller'),
    'auth.error.invalidEmail': (
      was: "That e-mail address doesn't look valid.",
      now: 'That email address doesn’t look valid.',
    ),
    'auth.newPw.body': (
      was:
          'You opened the link from the e-mail. Now choose a new password for your account.',
      now:
          'You’ve opened the link from our email. Now choose a new password for your account.',
    ),
    'cat.chr': (was: 'Church & Faith', now: 'Church & faith'),
    'cat.dark': (was: 'Dark & Criminal', now: 'Crime & dark history'),
    'cat.geo': (was: 'Geography', now: 'Geography & nature'),
    'cat.fun': (was: 'Fun Fact', now: 'Curiosities'),
    'cat.heute': (was: 'City Today', now: 'The city today'),
    'cat.hist': (was: 'Historical', now: 'History'),
    'cat.kirche': (was: 'Church & Faith', now: 'Church & faith'),
    'cat.kul': (was: 'Culinary', now: 'Food & drink'),
    'cat.kult': (was: 'Art & Culture', now: 'Arts & culture'),
    'cat.mod': (was: 'Modern', now: 'Modern times'),
    'cat.myth': (was: 'Myth', now: 'Myths'),
    'challenge.activeHunt': (was: 'Active Hunt', now: 'Hunt in progress'),
    'challenge.easy': (was: 'Visitor', now: 'Easy'),
    'challenge.medium': (was: 'Explorer', now: 'Medium'),
    'challenge.hard': (was: 'Local', now: 'Hard'),
    'challenge.genre.filtered.one': (
      was: '1 topic selected, so fewer facts are available.',
      now: '1 topic selected, so there are fewer stories.',
    ),
    'challenge.genre.filtered.other': (
      was: '{n} topics selected, so fewer facts are available.',
      now: '{n} topics selected, so there are fewer stories.',
    ),
    'challenge.hero.cityAny': (
      was: 'Scavenger hunt on location',
      now: 'Scavenger hunt where you are',
    ),
    'challenge.pills.photo': (was: '🧩 Fact by Fact', now: 'Story by story'),
    'challenge.pills.routes': (was: '🕵️ Hidden Trails', now: 'Hidden corners'),
    'challenge.pills.stops': (
      was: '🔐 On-Site Puzzles',
      now: 'Puzzles on the spot',
    ),
    'challenge.route.zufall.desc': (
      was: 'Random route: the city decides',
      now: 'A random route: let the city decide',
    ),
    'challenge.solo.hardLong': (
      was:
          'Just the riddle, no navigation. You can reveal hints at every stop.',
      now:
          'Just the puzzle, no navigation. You can reveal hints at every stop.',
    ),
    'challenge.solo.mediumLong': (
      was:
          'Distance only, no arrow. For curious people who like to look around.',
      now: 'Distance only, no arrow. For anyone who likes to look around.',
    ),
    'challenge.title': (was: 'Scavenger Hunt', now: 'Scavenger hunt'),
    'cityintro.tapHint': (
      was: 'Tap right/left · Swipe to flip',
      now: 'Tap left or right · Swipe to turn the page',
    ),
    'common.coPlayer': (was: 'Co-player', now: 'Player'),
    'creator.locationSearching': (
      was: 'Determining location…',
      now: 'Finding your location…',
    ),
    'creator.submitting': (was: 'Sending …', now: 'Sending…'),
    'daily.collected': (
      was: 'You already collected this one on site ✓',
      now: 'You’ve already collected this one in person',
    ),
    'daily.fmt.truefalse': (was: 'True or not?', now: 'True or false?'),
    'daily.intro.save': (
      was: 'Save city for my trip',
      now: 'Save this city for a trip',
    ),
    'daily.readList.sub': (
      was: 'From the story of the day. Collecting happens on site.',
      now: 'From the story of the day. To collect them, you have to go there.',
    ),
    'daily.res.estimate': (
      was: 'You: {you} · Actually: {real}',
      now: 'You: {you} · Answer: {real}',
    ),
    'daily.save': (
      was: 'Save city for my trip',
      now: 'Save this city for a trip',
    ),
    'daily.settingSub': (
      was: 'Golden balloon next to your character',
      now: 'Gold circle on the map',
    ),
    'fact.collect': (
      was: '✓ Collect fact · +{coins} coins · +{xp} XP',
      now: 'Collect story · +{coins} coins · +{xp} XP',
    ),
    'fact.discovered': (was: 'Fact collected!', now: 'Story collected!'),
    'fact.gpsRequired': (
      was: '📍 Collect on site only (location is off)',
      now: 'You can only collect once you’re there (location is off)',
    ),
    'fact.inTravelBook': (
      was: "It's in your Travel Book now.",
      now: 'It’s in your travel book now.',
    ),
    'fact.notFound': (was: 'Fact not found.', now: 'Story not found.'),
    'fact.removedFromBookmarks': (
      was: 'Removed from Saved.',
      now: 'Removed from “Saved”.',
    ),
    'fact.saveAria': (was: 'Save this fact', now: 'Save this story'),
    'fact.savedToBookmarks': (
      was: "Saved. You'll find it in your Travel Book under Saved.",
      now: 'Saved. You’ll find it in your travel book under “Saved”.',
    ),
    'fact.shareAria': (was: 'Share this fact', now: 'Share this story'),
    'fact.teaserCollect': (
      was: 'You can collect this fact on site.',
      now: 'You can collect this story once you’re there.',
    ),
    'fact.teaserDist': (was: 'Still {dist} away.', now: '{dist} to go.'),
    'fact.teaserRest': (
      was: 'You can read the rest on site.',
      now: 'You can read the rest once you’re there.',
    ),
    'fact.unsaveAria': (was: 'Remove from Saved', now: 'Remove from “Saved”'),
    'hunt.abort.confirm': (
      was:
          'End the scavenger hunt now? You keep every fact and coin you collected.',
      now:
          'End the scavenger hunt now? You keep every story and coin you’ve collected.',
    ),
    'hunt.density.generic': (was: 'Facts nearby', now: 'Stories nearby'),
    'hunt.density.high': (was: 'Lots of facts', now: 'Lots of stories'),
    'hunt.density.localHigh': (
      was: 'Lots of facts nearby',
      now: 'Lots of stories nearby',
    ),
    'hunt.density.localLow': (
      was: 'Few facts here. Another starting point usually has more.',
      now: 'Few stories here. Other starting points usually have more.',
    ),
    'hunt.density.localMid': (
      was: 'Some facts nearby',
      now: 'Some stories nearby',
    ),
    'hunt.density.mid': (was: 'Some facts', now: 'Some stories'),
    'hunt.density.veryHigh': (
      was: 'A great many facts',
      now: 'Loads of stories',
    ),
    'hunt.gen.fewer': (
      was: 'Only {n} stops available nearby, so this hunt is shorter.',
      now: 'There are only {n} stops nearby, so this hunt is shorter.',
    ),
    'hunt.gen.fewer.one': (
      was: 'Only 1 stop available nearby, so this hunt is shorter.',
      now: 'There’s only 1 stop nearby, so this hunt is shorter.',
    ),
    'hunt.gen.fewer.other': (
      was: 'Only {n} stops available nearby, so this hunt is shorter.',
      now: 'There are only {n} stops nearby, so this hunt is shorter.',
    ),
    'hunt.gen.noFacts': (
      was: 'There are no riddles for a scavenger hunt in this city yet.',
      now: 'This city doesn’t have any puzzles for a scavenger hunt yet.',
    ),
    'hunt.pill.fallbackHint': (
      was: 'Take a careful look around you.',
      now: 'Take a careful look around.',
    ),
    'hunt.result.missed': (
      was: '{n} missed (fact still collected)',
      now: '{n} missed (story still collected)',
    ),
    'hunt.result.missed.one': (
      was: '1 missed (fact still collected)',
      now: '1 missed (story still collected)',
    ),
    'hunt.result.missed.other': (
      was: '{n} missed (facts still collected)',
      now: '{n} missed (stories still collected)',
    ),
    'hunt.result.solved': (
      was: '{n} of {total} riddles solved',
      now: '{n} of {total} puzzles solved',
    ),
    'hunt.result.solved.one': (
      was: '{solved} of 1 riddle solved',
      now: '{solved} of 1 puzzle solved',
    ),
    'hunt.result.solved.other': (
      was: '{solved} of {n} riddles solved',
      now: '{solved} of {n} puzzles solved',
    ),
    'hunt.spot.locatingTitle': (
      was: 'Finding your location …',
      now: 'Finding your location…',
    ),
    'hunt.spot.sub': (
      was: 'The first riddles are close to your starting point.',
      now: 'The first puzzles are close to your starting point.',
    ),
    'hunt.stop.missed': (
      was: 'Riddle missed, fact collected',
      now: 'Puzzle missed, story collected',
    ),
    'kiosk.catAvatarSub': (
      was:
          'Whatever you buy here, your avatar wears on the map with every step.',
      now:
          'Your avatar wears whatever you buy here, everywhere you go on the map.',
    ),
    'kiosk.catBook': (was: 'Travel Book', now: 'Travel book'),
    'kiosk.catBookSub': (
      was:
          'A cover applies to every volume. Stickers go on the volume of their city.',
      now: 'A cover applies to every volume.',
    ),
    'kiosk.slot.shirt': (was: 'Shirt', now: 'T-shirt'),
    'login.errEmailNotConfirmed': (
      was: 'Please confirm your e-mail first.',
      now: 'Please confirm your email address first.',
    ),
    'login.errResetNoEmail': (
      was: 'Please enter your e-mail first.',
      now: 'Please enter your email first.',
    ),
    'login.heroBody': (
      was: 'Continue where you left off.',
      now: 'Pick up where you left off.',
    ),
    'login.resetSent': (
      was: 'Password reset link sent to {email}.',
      now: 'We’ve sent a password reset link to {email}.',
    ),
    'map.avatarTapAria': (
      was: 'Make your figure cheer',
      now: 'Make your avatar cheer',
    ),
    'map.cities.sub': (
      was: 'Tap a city and the map flies there.',
      now: 'Tap a city and the map takes you there.',
    ),
    'map.compass.toHeading': (
      was: 'Rotate the map with your heading',
      now: 'Turn the map as you turn',
    ),
    'map.gps.searching': (
      was: 'Finding your location …',
      now: 'Finding your location…',
    ),
    'map.nfb.expand': (
      was: 'Show nearest fact, {d} away',
      now: 'Show nearest story, {d} away',
    ),
    'map.nfb.openFact': (was: 'OPEN FACT', now: 'OPEN STORY'),
    'map.teaser.fallback': (
      was: "What happened here, you'll only find out on the spot.",
      now: 'You’ll only find out what happened here once you’re there.',
    ),
    'map.tooFast': (
      was: "You're moving too fast right now. Collecting only works on foot.",
      now: 'You’re moving too fast right now. You can only collect on foot.',
    ),
    'map.tourMin': (was: 'Min', now: 'min'),
    'medal.cityExpert': (was: '{city} Expert', now: '{city} expert'),
    'medal.cityNext': (was: 'next level at {pct}%', now: 'next tier at {pct}%'),
    'medal.intro': (
      was: 'You earn medals out on the street. Nobody can buy them.',
      now: 'You earn medals out and about. Nobody can buy them.',
    ),
    'medal.open': (was: 'Still open', now: 'Not earned yet'),
    'onboarding.email': (was: 'E-mail', now: 'Email'),
    'onboarding.errAlreadyRegistered': (
      was: 'This e-mail is already registered.',
      now: 'This email address is already registered.',
    ),
    'onboarding.errInvalidLogin': (
      was: 'Wrong e-mail or password.',
      now: 'Wrong email or password.',
    ),
    'onboarding.errRequired': (
      was: 'E-mail and password required.',
      now: 'Please enter your email and password.',
    ),
    'onboarding.passwordHint': (
      was: 'Min. 6 characters',
      now: 'At least 6 characters',
    ),
    'profil.deleteConfirmBody': (
      was:
          "Your account, username and ranking position will be deleted. This can't be undone.",
      now:
          'Your account, username and place on the leaderboard will be deleted. This can’t be undone.',
    ),
    'profil.facts': (was: 'Facts', now: 'Stories'),
    'profil.guestSigninTitle': (
      was: 'An account unlocks more',
      now: 'Get more with an account',
    ),
    'profil.kioskTileSub': (
      was: 'Outfits for your avatar, frames, stickers and extras',
      now: 'Outfits for your avatar, frames and extras',
    ),
    'profil.myProfile': (was: 'My Profile', now: 'My profile'),
    'profil.signOutConfirmBody': (
      was: 'Your collected facts and coins will remain saved.',
      now: 'The stories and coins you’ve collected stay saved.',
    ),
    'profil.theme': (was: 'Design', now: 'Appearance'),
    'profil.usernameSigninReq': (
      was: 'Sign in required',
      now: 'Sign-in required',
    ),
    'puzzle.close': (was: 'Close riddle', now: 'Close puzzle'),
    'puzzle.factCollected': (was: 'Fact collected', now: 'Story collected'),
    'puzzle.riddleN': (was: 'Riddle {n}', now: 'Puzzle {n}'),
    'puzzle.tapUndo': (
      was: '−1 (Mis-tap? Undo)',
      now: '−1 (Tapped by mistake? Undo)',
    ),
    'puzzle.tip': (was: 'Tip', now: 'Hint'),
    'puzzle.toNextStation': (was: 'Next station →', now: 'Next stop'),
    'puzzle.type.detail': (was: 'Hidden Detail', now: 'Hidden detail'),
    'puzzle.type.detektiv': (was: 'Counting Sleuth', now: 'Detective count'),
    'puzzle.type.foto': (was: 'Photo Proof', now: 'Photo proof'),
    'puzzle.type.inschrift': (
      was: 'Inscription Decoder',
      now: 'Decode the inscription',
    ),
    'puzzle.type.kombi': (was: 'Combination Puzzle', now: 'Combination puzzle'),
    'puzzle.type.local': (was: 'Ask a Local', now: 'Ask a local'),
    'puzzle.type.sinnes': (was: 'Sense Check', now: 'Use your senses'),
    'puzzle.type.tap': (was: 'Tap Counter', now: 'Tap to count'),
    'puzzle.type.vorort': (
      was: 'On-site question',
      now: 'Question on the spot',
    ),
    'puzzle.type.zeitreise': (was: 'Time Travel', now: 'Time travel'),
    'rally.app.next.running': (
      was: 'Your rally is running',
      now: 'Your round is running',
    ),
    'rally.org.editor.saving': (was: 'Saving …', now: 'Saving…'),
    'rally.play.end.kicker': (was: 'Rally over', now: 'Round over'),
    'rally.play.end.rank': (was: 'Place {rank}', now: 'Rank {rank}'),
    'rally.play.join.late': (
      was:
          'The rally has already started. You jump straight in and join the smallest team.',
      now:
          'The round has already started. You’ll go straight in and join the smallest team.',
    ),
    'rally.play.join.searching': (was: 'Searching …', now: 'Searching…'),
    'rally.play.kicker': (was: 'Rally', now: 'Round'),
    'rally.play.leave.title': (
      was: 'Leave the rally?',
      now: 'Leave the round?',
    ),
    'rally.play.noTeam.body': (
      was: 'Let the game host know. They’ll put you in one.',
      now: 'Let the host know. They’ll put you in one.',
    ),
    'rally.play.q.hint': (was: 'Show hint (−25 %)', now: 'Show hint (−25%)'),
    'rally.play.q.sending': (was: 'Sending …', now: 'Sending…'),
    'rally.play.removed.body': (
      was: 'The game host took you out of the rally.',
      now: 'The host took you out of the round.',
    ),
    'rally.quick.lobby.modeTwo': (
      was: 'Two teams, drawn at random when the rally starts.',
      now: 'Two teams, drawn at random when the round starts.',
    ),
    'rally.quick.lobby.start': (was: 'Start the rally', now: 'Start the round'),
    'rally.quick.lobby.starting': (was: 'Starting …', now: 'Starting…'),
    'rally.quick.start.waiting': (
      was: 'Finding your location …',
      now: 'Finding your location…',
    ),
    'rally.ui.loading': (was: 'Loading …', now: 'Loading…'),
    'ranking.allTime': (was: 'All-time', now: 'All time'),
    'ranking.cardMeHint': (
      was:
          'This is your player card. Set your showcase under Medals and your title in the shop.',
      now:
          'This is your player card. You can change your showcase under “Medals” and your title in the shop.',
    ),
    'ranking.weekly': (was: 'Week', now: 'This week'),
    'signup.alreadyMember': (
      was: 'Already a member?',
      now: 'Already have an account?',
    ),
    'signup.citySearchPlaceholder': (
      was: 'Search city…',
      now: 'Search for a city…',
    ),
    'signup.confirmEmailHint': (
      was:
          'Almost done. We sent you an e-mail with a link. Confirm your address, then sign in.',
      now:
          'Almost done. We’ve sent you an email with a link. Confirm your address, then sign in.',
    ),
    'signup.heroBody': (
      was:
          'With an account your facts are on every device. Anything you collected as a guest comes along.',
      now:
          'With an account, your stories are on every device. Anything you collected as a guest moves over with you.',
    ),
    'splash.exploreWithoutAccount': (
      was: 'Explore without account',
      now: 'Explore without an account',
    ),
    'splash.quoteAuthor': (was: 'after Goethe', now: 'adapted from Goethe'),
    'splash.statsFacts': (was: 'Facts', now: 'Stories'),
    'tab.facts': (was: 'Travel Book', now: 'Travel book'),
    'tour.genre.arts.label': (was: 'Arts & Culture', now: 'Arts & culture'),
    'tour.hint.collectCta': (was: 'Collect fact', now: 'Collect story'),
    'tour.hint.walkCloser': (
      was: 'Get within 50 m to collect this fact here.',
      now: 'Get within 50 m to collect this story here.',
    ),
    'tour.start.here': (was: '📍 Where I am', now: 'Where I am'),
    'tour.start.other': (was: '🚩 Somewhere else', now: 'Somewhere else'),
    'tour.themeLabel': (
      was: 'What fits today?',
      now: 'What are you in the mood for?',
    ),
    'tour.v3.you.body': (
      was:
          'The figure marks where you are right now. Start walking and it walks with you.',
      now:
          'Your avatar shows where you are right now. Start walking and it walks with you.',
    ),
    'wallet.chaptersToc': (was: 'Table of Contents', now: 'Contents'),
    'wallet.libraryKicker': (was: 'My Travel Book', now: 'My travel book'),
    'wallet.rankAria': (
      was: 'Your rank: number {n}. Go to the ranking in your profile',
      now: 'Your rank: number {n}. Go to the leaderboard in your profile',
    ),
    'wallet.shelfEmpty': (was: 'Next city …', now: 'Next city…'),
    // E-841: Haken und Pfeil stehen gezeichnet neben dem Text.
    'cityintro.cta': (was: "Let's go →", now: "Let's go"),
    'daily.intro.saved': (was: 'On your trip list ✓', now: 'On your trip list'),
    'onboarding.loginBtn': (was: 'Sign in →', now: 'Sign in'),
    'profil.signInOrCreate': (
      was: 'Sign in / Create account →',
      now: 'Sign in / Create account',
    ),
    'puzzle.seeResults': (was: 'See results →', now: 'See results'),
    'puzzle.solved': (was: '✓ Solved!', now: 'Solved!'),
    'splash.createAccountCta': (was: 'Create account →', now: 'Create account'),
  },
};
