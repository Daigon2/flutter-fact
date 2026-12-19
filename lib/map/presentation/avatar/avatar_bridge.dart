/// Die JavaScript-Aufrufe, mit denen Flutter die Figur im WebView stellt.
///
/// ## Warum das Zeichenketten baut und nicht selbst aufruft
///
/// Weil hier die Fehler wohnen, die man einer laufenden App nicht ansieht. Ein
/// Aufruf an eine Funktion, die es nicht gibt, wirft im WebView eine Ausnahme,
/// die auf der Flutter-Seite **nirgends** ankommt: `runJavaScript` gibt kein
/// Ergebnis zurück und meldet keinen Fehler des Skripts. Die Figur bleibt dann
/// stehen, und niemand erfährt, warum.
///
/// Getrennt gebaut ist der Aufruf eine Zeichenkette, und eine Zeichenkette
/// kann ein Test lesen. Geprüft wird damit genau das, was sonst nur ein Gerät
/// beantwortet: heißt die Funktion so, wie `index.html` sie anlegt, steht die
/// Wache davor, und kommt der richtige Wert an.
///
/// ## Die Wache `window.FactAvatar &&` ist nicht Vorsicht, sondern Zeitpunkt
///
/// `onPageFinished` kommt, wenn das Dokument geladen ist. `FactAvatar` entsteht
/// aber im `load`-Ereignis der Seite, und `three.min.js` sind 670 Kilobyte, die
/// erst geparst werden müssen. Zwischen beiden liegt ein Fenster, in dem ein
/// Aufruf ins Leere geht. Die Wache macht daraus ein stilles Nichts statt einer
/// Ausnahme, und der nächste Aufruf trifft.
///
/// Dieselbe Bauform wie im eingefrorenen Port
/// (`08_Flutter/lib/widgets/tourist_3d.dart:53-58`), dort ohne Erklärung.
///
/// ## Kein Wert kommt von außen
///
/// Die Funktionen nehmen einen `enum`, ganze Zahlen (Drehung und
/// Aufnäher-Farben, P31), Kleidung aus Modell-`enum` und Farben (P44c) oder
/// gar nichts, keine Zeichenkette.
/// Damit kann nichts eingeschleust werden, und die Frage nach dem Maskieren
/// stellt sich nicht: es gibt keinen Aufrufer, der einen freien Text übergeben
/// könnte. Wer das ändert, muss hier maskieren, und dieser Satz ist der Grund,
/// aus dem er es merkt.
library;

import 'dart:math' as math;

import 'package:fact_app/map/presentation/avatar/avatar_motion.dart';
import 'package:fact_app/map/presentation/avatar/avatar_outfit.dart';
import 'package:flutter/foundation.dart';

/// Der Name der Schnittstelle, die `assets/avatar/index.html` anlegt.
///
/// Steht als Konstante hier, damit ein Umbenennen in der HTML-Datei diese
/// Datei bricht und nicht die Figur.
const String avatarBridgeName = 'FactAvatar';

/// Setzt die Animation auf [animation].
String avatarSetAnimationScript(AvatarAnimation animation) =>
    'window.$avatarBridgeName && '
    "$avatarBridgeName.setAnim('${animation.jsName}');";

/// Setzt die Figur auf [gender].
///
/// Das setzt die Szene neu auf, weil die Figur zwei getrennte Modelle hat.
/// Deshalb nicht je Bild aufrufen, sondern nur bei einer Änderung.
String avatarSetGenderScript(AvatarGender gender) =>
    'window.$avatarBridgeName && '
    "$avatarBridgeName.setGender('${gender.jsName}');";

/// Lässt die Figur einmal jubeln, `play('cheer')` (P30).
///
/// Kein Zustand, sondern ein Ereignis: jeder Aufruf startet den Jubel neu,
/// auch mitten in einem laufenden, wie `tourist-character.js:1611-1613` der
/// Quelle. Deshalb geht er nicht über [avatarSetAnimationScript], das nur
/// eine **geänderte** Animation schickt.
const String avatarCheerScript =
    'window.$avatarBridgeName && $avatarBridgeName.cheer();';

/// Dreht die Figur um [yawDegrees] ganze Grad (P31b), siehe
/// `avatarFigureYawDegrees`.
///
/// Die Figur rechnet in Bogenmaß (`setYaw(v)`, `tourist-character.js`),
/// umgerechnet wird hier, damit die Dart-Seite in ganzen Grad vergleichen
/// kann. Fünf Nachkommastellen sind weit genauer als ein Grad
/// (`π/180 ≈ 0.01745`) und halten die Zeichenkette kurz. Ein `int` kann
/// nichts einschleusen.
String avatarSetYawScript(int yawDegrees) =>
    'window.$avatarBridgeName && '
    '$avatarBridgeName.setYaw(${(yawDegrees * math.pi / 180).toStringAsFixed(5)});';

/// Setzt die Stadt-Aufnäher auf dem Rucksack (P31), siehe
/// `avatarPatchColorsOf`.
///
/// Die Farben gehen als Hexzahlen `0xRRGGBB` hinaus, also als JavaScript-
/// Zahlenliterale und nicht als Zeichenketten: nichts davon kann etwas
/// einschleusen. Was außerhalb von `0` bis `0xFFFFFF` liegt, fällt hier
/// heraus, und `index.html` prüft dasselbe noch einmal; mehr als
/// [avatarPatchSlots] schneidet die Seite ab.
String avatarSetPatchesScript(List<int> colors) {
  final String list = colors
      .where((int color) => color >= 0 && color <= 0xFFFFFF)
      .take(avatarPatchSlots)
      .map((int color) => '0x${color.toRadixString(16).padLeft(6, '0')}')
      .join(', ');
  return 'window.$avatarBridgeName && $avatarBridgeName.setPatches([$list]);';
}

/// Zieht der Figur [outfit] an (P44c), siehe `avatar_outfit.dart`.
String avatarSetOutfitScript(AvatarOutfit outfit) =>
    'window.$avatarBridgeName && '
    '$avatarBridgeName.setOutfit(${avatarOutfitLiteral(outfit)});';

/// Wie viele Aufnäher-Plätze die Figur hat (`patchSlots`).
const int avatarPatchSlots = 4;

/// Hält die Bildschleife der Figur an oder lässt sie weiterlaufen (P36).
///
/// `screen-map.jsx:4214-4230`: „Akku: Coin-RAF + 3D-Avatar pausieren,
/// solange die Karte unsichtbar ist“. Die Quelle baut die Figur bei einem
/// anderen Reiter aus und verlässt sich im Hintergrund auf den Browser. Hier
/// hält eine Pause beides an; ein Ausbau hieße beim Zurückkommen eine neue
/// WebGL-Szene.
String avatarSetPausedScript({required bool paused}) =>
    'window.$avatarBridgeName && $avatarBridgeName.setPaused($paused);';

/// Fragt, ob die Szene steht.
///
/// Gibt `false` zurück, solange es die Schnittstelle noch nicht gibt, und
/// nicht `undefined`: der Aufrufer soll eine Antwort bekommen und keine
/// Fallunterscheidung über JavaScript-Typen führen.
const String avatarIsReadyScript =
    'window.$avatarBridgeName ? '
    '$avatarBridgeName.isReady() : false';

/// Welche Aufrufe hinausgehen müssen, damit die Figur [animation] und [gender]
/// zeigt.
///
/// [sentAnimation] und [sentGender] sind, was zuletzt geschickt wurde, `null`,
/// wenn noch nichts. [isReady] ist `false`, solange die Seite nicht geladen
/// ist.
///
/// ## Warum das eine Funktion ist und keine drei `if` im Widget
///
/// Weil hier der teure Fehler wohnt. `setGender` **setzt die Szene neu auf**:
/// die Figur hat zwei getrennte Modelle, und ein Wechsel wirft das alte weg
/// und baut das neue. Ein Widget, das den Aufruf je Bildaufbau schickt, baut
/// die Figur sechzigmal je Sekunde neu. Das sieht man als Flackern, es kostet
/// Akku, und es fällt in keinem Test auf, der nur prüft, dass die Figur da
/// ist.
///
/// Als Funktion über zwei Paare von Werten ist es eine Zusicherung: **nur was
/// sich geändert hat, geht hinaus.**
///
/// ## Die Reihenfolge: erst die Fassung, dann die Animation
///
/// Sie ist heute ohne Wirkung und steht trotzdem fest. `setGender` in
/// `index.html` baut mit der gemerkten Animation neu auf, die Animation
/// überlebt den Wechsel also. Wer die HTML-Datei einmal anders schreibt, hätte
/// bei umgekehrter Reihenfolge eine Figur, die nach dem Fassungswechsel steht,
/// obwohl sie laufen soll. Eine festgelegte Reihenfolge kostet nichts und
/// nimmt diesen Fall vorweg.
///
/// ## Nichts geht hinaus, solange die Seite nicht geladen ist
///
/// Und zwar **gar nichts**, nicht einmal mit der Wache davor. Der Grund ist
/// nicht Sicherheit, sondern Buchführung: würde hier gesendet, müsste der
/// Aufrufer den Wert als „geschickt" merken, obwohl er nirgends angekommen
/// ist, und der erste echte Aufruf nach dem Laden fiele als „unverändert"
/// heraus. Die Figur bliebe stehen.
///
/// ## Der Jubel zählt und vergleicht nicht
///
/// [cheers] ist ein Zähler, den der Kartenbildschirm bei jedem Sammeln und
/// jedem Tipp auf die Figur hochsetzt (P30); [sentCheers] ist der Stand, den
/// die Figur schon kennt. Ein höherer Stand schickt **einen** Jubel, auch wenn
/// zwei dazwischen lagen: ein zweiter Aufruf startete denselben Jubel nur neu.
///
/// **Vor dem ersten Abgleich jubelt nichts**, also solange [sentCheers]
/// `null` ist. Das ist der Fall nach dem Laden und nach einem Neuaufsetzen der
/// Seite, und in beiden Fällen wäre ein Jubel die Wiederholung eines
/// Ereignisses, das längst vorbei ist.
///
/// Der Jubel steht hinter der Animation: die Figur merkt sich eine neue
/// Animation während des Jubels und spielt sie danach
/// (`tourist-character.js`, `play`).
///
/// ## Pause (P36)
///
/// [paused] gegen [sentPaused]; `null` heißt „die Seite läuft“, so wie sie
/// startet. Beim ersten Abgleich geht also nur eine Pause hinaus.
///
/// ## Drehung und Aufnäher (P31, P31b)
///
/// Beide sind Zustand wie die Animation und gehen nur bei Änderung hinaus:
/// [yawDegrees] gegen [sentYawDegrees] in ganzen Grad, [patchColors] gegen
/// [sentPatchColors] **nach Inhalt** und nicht nach Identität. Der Provider
/// der Aufnäher baut bei jedem Sammeln eine neue Liste, und meist steht
/// dieselbe Farbe darin; ein Vergleich über `!=` schickte sie trotzdem.
///
/// Beim ersten Abgleich gehen beide hinaus, auch leere Aufnäher und die
/// Drehung 0: `index.html` merkt sich die Werte, und ein ausdrückliches
/// „keine“ ist billiger als eine Annahme über den Anfangszustand der Seite.
///
/// ## Kleidung (P44c)
///
/// [outfit] gegen [sentOutfit] nach Wert. Beim ersten Abgleich geht sie
/// hinaus, auch leer, aus demselben Grund wie die Aufnäher. Sie steht nach
/// der Fassung: `setGender` baut die Figur neu, und `index.html` zieht die
/// gemerkte Kleidung beim Neuaufbau selbst wieder an.
List<String> avatarScriptsToSend({
  required bool isReady,
  required AvatarAnimation animation,
  required AvatarGender gender,
  int cheers = 0,
  int yawDegrees = 0,
  List<int> patchColors = const <int>[],
  AvatarAnimation? sentAnimation,
  AvatarGender? sentGender,
  int? sentCheers,
  int? sentYawDegrees,
  List<int>? sentPatchColors,
  AvatarOutfit outfit = AvatarOutfit.none,
  AvatarOutfit? sentOutfit,
  bool paused = false,
  bool? sentPaused,
}) {
  if (!isReady) {
    return const <String>[];
  }
  // P36: eine laufende Figur ist der Anfangszustand der Seite; „läuft“ muss
  // deshalb nur nach einer Pause hinaus. Zuerst, damit ein Weiterlaufen vor
  // allem steht, was danach zu sehen sein soll.
  final bool pauseChanged = paused != (sentPaused ?? false);
  return <String>[
    if (pauseChanged) avatarSetPausedScript(paused: paused),
    if (gender != sentGender) avatarSetGenderScript(gender),
    if (animation != sentAnimation) avatarSetAnimationScript(animation),
    if (yawDegrees != sentYawDegrees) avatarSetYawScript(yawDegrees),
    if (sentPatchColors == null || !listEquals(patchColors, sentPatchColors))
      avatarSetPatchesScript(patchColors),
    if (outfit != (sentOutfit ?? AvatarOutfit.none))
      avatarSetOutfitScript(outfit),
    if (sentCheers != null && cheers > sentCheers) avatarCheerScript,
  ];
}
