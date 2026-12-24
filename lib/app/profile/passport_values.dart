/// Werte aus `progression` für das Profil. `profile` darf `progression` nicht
/// importieren (Regel 8), zusammengesetzt wird deshalb hier.
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_passport.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/level_symbol.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/level.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:fact_app/features/progression/presentation/kiosk_look.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Farbe und Name des getragenen Shirts, `null` ohne gekauftes (P123).
({Color color, String name})? wornShirt(WidgetRef ref) {
  final String? key = ref.watch(equippedItemKeysProvider)['shirt'];
  final Color? color = key == null ? null : kioskLookOf(key)?.color;
  return key == null || color == null
      ? null
      : (color: color, name: kioskItemName(ref.watch(appStringsProvider), key));
}

/// Level und XP für den Pass (P123), `null`, solange der Stand unbekannt ist.
///
/// Die Coins der nächsten Stufe nennt der Server (E-44); ein Gast bekommt
/// keine (Runde 2).
ProfileLevelFacts? passportLevel(WidgetRef ref) {
  final int? xp = ref.watch(knownProgressProvider)?.xp;
  if (xp == null) return null;
  final bool isGerman = ref.watch(appLanguageProvider) == AppLanguage.de;
  String nameOf(LevelTier tier) => isGerman ? tier.nameDe : tier.nameEn;
  final LevelInfo info = levelForXp(xp);
  final LevelTier tier = levelTierFor(info.level);
  final LevelTier? next = info.level == levelTiers.length
      ? null
      : levelTierFor(info.level + 1);
  final String? account = ref.watch(progressionAccountProvider);
  final LevelRewards? rewards = account == null
      ? null
      : ref.watch(levelRewardsProvider(account)).valueIfCurrent;
  return ProfileLevelFacts(
    icon: levelSymbolFor(tier.level),
    name: nameOf(tier),
    number: tier.level,
    xp: xp,
    percent: info.percent,
    nextXp: next?.xp,
    nextName: next == null ? null : nameOf(next),
    nextCoins: next == null ? null : rewards?.coinsFor(next.level),
  );
}
