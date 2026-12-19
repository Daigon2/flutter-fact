import 'dart:io';

import 'package:fact_app/map/presentation/avatar/avatar_bridge.dart';
import 'package:fact_app/map/presentation/avatar/avatar_motion.dart';
import 'package:fact_app/map/presentation/avatar/avatar_outfit.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die JavaScript-Aufrufe an die Figur, und der Vertrag zur HTML-Datei.
///
/// **Der zweite Teil ist der wertvollere.** `runJavaScript` meldet keinen
/// Fehler des Skripts: wer die Funktion in `index.html` umbenennt, bekommt
/// eine stehende Figur und keine Meldung. Diese Datei liest deshalb das Asset
/// und prüft, dass es hält, was die Dart-Seite aufruft.
void main() {
  group('Aufrufe', () {
    test('setAnim bekommt den JS-Namen der Animation', () {
      expect(
        avatarSetAnimationScript(AvatarAnimation.walk),
        "window.FactAvatar && FactAvatar.setAnim('walk');",
      );
    });

    test('idle und wave genauso', () {
      expect(
        avatarSetAnimationScript(AvatarAnimation.idle),
        "window.FactAvatar && FactAvatar.setAnim('idle');",
      );
      expect(
        avatarSetAnimationScript(AvatarAnimation.wave),
        "window.FactAvatar && FactAvatar.setAnim('wave');",
      );
    });

    test('setGender bekommt den JS-Namen der Fassung', () {
      expect(
        avatarSetGenderScript(AvatarGender.female),
        "window.FactAvatar && FactAvatar.setGender('female');",
      );
    });

    test('jeder Aufruf trägt die Wache davor', () {
      // Ohne sie wirft ein Aufruf im Fenster zwischen `onPageFinished` und
      // dem `load`-Ereignis der Seite, und die Ausnahme kommt auf der
      // Flutter-Seite nirgends an.
      for (final String script in <String>[
        avatarSetAnimationScript(AvatarAnimation.idle),
        avatarSetGenderScript(AvatarGender.male),
        avatarIsReadyScript,
      ]) {
        expect(script, startsWith('window.FactAvatar'), reason: script);
      }
    });

    test('die Frage nach der Bereitschaft ist ein Ausdruck ohne Semikolon', () {
      // `runJavaScriptReturningResult` wertet einen Ausdruck aus. Mit einem
      // Semikolon wäre es eine Anweisung, und die gibt `null` zurück.
      expect(avatarIsReadyScript, isNot(endsWith(';')));
      expect(avatarIsReadyScript, contains('isReady()'));
    });
  });

  group('avatarScriptsToSend', () {
    test('vor dem Laden geht nichts hinaus', () {
      // Und zwar gar nichts. Würde hier gesendet, müsste der Aufrufer den
      // Wert als „geschickt" merken, obwohl er nirgends ankam, und der erste
      // echte Aufruf nach dem Laden fiele als „unverändert" heraus.
      expect(
        avatarScriptsToSend(
          isReady: false,
          animation: AvatarAnimation.walk,
          gender: AvatarGender.male,
        ),
        isEmpty,
      );
    });

    test('das erste Mal geht alles hinaus, Fassung zuerst', () {
      // Auch Drehung und Aufnäher, beide ausdrücklich: die Seite
      // merkt sich die Werte, und „keine“ ist billiger als eine Annahme.
      expect(
        avatarScriptsToSend(
          isReady: true,
          animation: AvatarAnimation.idle,
          gender: AvatarGender.male,
        ),
        <String>[
          "window.FactAvatar && FactAvatar.setGender('male');",
          "window.FactAvatar && FactAvatar.setAnim('idle');",
          'window.FactAvatar && FactAvatar.setYaw(0.00000);',
          'window.FactAvatar && FactAvatar.setPatches([]);',
        ],
      );
    });

    test('eine geänderte Animation schickt nur die Animation', () {
      // **Der Kern dieser Datei.** `setGender` setzt die Szene neu auf; wer es
      // mitschickt, baut die Figur bei jedem Schritt neu.
      expect(
        avatarScriptsToSend(
          isReady: true,
          animation: AvatarAnimation.walk,
          gender: AvatarGender.male,
          sentAnimation: AvatarAnimation.idle,
          sentGender: AvatarGender.male,
          sentYawDegrees: 0,
          sentPatchColors: const <int>[],
        ),
        <String>["window.FactAvatar && FactAvatar.setAnim('walk');"],
      );
    });

    test('eine geänderte Fassung schickt nur die Fassung', () {
      expect(
        avatarScriptsToSend(
          isReady: true,
          animation: AvatarAnimation.walk,
          gender: AvatarGender.female,
          sentAnimation: AvatarAnimation.walk,
          sentGender: AvatarGender.male,
          sentYawDegrees: 0,
          sentPatchColors: const <int>[],
        ),
        <String>["window.FactAvatar && FactAvatar.setGender('female');"],
      );
    });

    test('unverändert geht nichts hinaus', () {
      expect(
        avatarScriptsToSend(
          isReady: true,
          animation: AvatarAnimation.walk,
          gender: AvatarGender.male,
          sentAnimation: AvatarAnimation.walk,
          sentGender: AvatarGender.male,
          sentYawDegrees: 0,
          sentPatchColors: const <int>[],
        ),
        isEmpty,
      );
    });

    test('beides geändert schickt beides, und die Fassung steht vorn', () {
      // Die Reihenfolge ist heute ohne Wirkung und trotzdem festgenagelt: wer
      // `index.html` einmal anders schreibt, hätte sonst eine Figur, die nach
      // dem Fassungswechsel steht, obwohl sie laufen soll.
      final List<String> scripts = avatarScriptsToSend(
        isReady: true,
        animation: AvatarAnimation.walk,
        gender: AvatarGender.female,
        sentAnimation: AvatarAnimation.idle,
        sentGender: AvatarGender.male,
        sentYawDegrees: 0,
        sentPatchColors: const <int>[],
      );

      expect(scripts, hasLength(2));
      expect(scripts.first, contains('setGender'));
      expect(scripts.last, contains('setAnim'));
    });
  });

  group('Jubel (P30)', () {
    test('der Aufruf trägt die Wache und keinen Wert', () {
      expect(avatarCheerScript, 'window.FactAvatar && FactAvatar.cheer();');
    });

    test('ein höherer Zähler schickt genau einen Jubel', () {
      expect(
        avatarScriptsToSend(
          isReady: true,
          animation: AvatarAnimation.idle,
          gender: AvatarGender.male,
          cheers: 3,
          sentAnimation: AvatarAnimation.idle,
          sentGender: AvatarGender.male,
          sentYawDegrees: 0,
          sentPatchColors: const <int>[],
          sentCheers: 1,
        ),
        <String>[avatarCheerScript],
        reason:
            'Zwei Jubel dazwischen sind einer: der zweite startete '
            'denselben nur neu.',
      );
    });

    test('derselbe Zähler schickt keinen', () {
      expect(
        avatarScriptsToSend(
          isReady: true,
          animation: AvatarAnimation.idle,
          gender: AvatarGender.male,
          cheers: 2,
          sentAnimation: AvatarAnimation.idle,
          sentGender: AvatarGender.male,
          sentYawDegrees: 0,
          sentPatchColors: const <int>[],
          sentCheers: 2,
        ),
        isEmpty,
      );
    });

    test('nach dem Laden wird kein alter Jubel nachgespielt', () {
      // `sentCheers` ist nach `onPageFinished` `null`. Ein Jubel jetzt wäre
      // die Wiederholung eines Sammelns, das längst vorbei ist.
      final List<String> scripts = avatarScriptsToSend(
        isReady: true,
        animation: AvatarAnimation.idle,
        gender: AvatarGender.male,
        cheers: 5,
      );
      expect(scripts, isNot(contains(avatarCheerScript)));
    });

    test('vor dem Laden geht auch kein Jubel hinaus', () {
      expect(
        avatarScriptsToSend(
          isReady: false,
          animation: AvatarAnimation.idle,
          gender: AvatarGender.male,
          cheers: 2,
          sentCheers: 1,
        ),
        isEmpty,
      );
    });

    test('Jubel und neue Animation: die Animation zuerst', () {
      // Der Wirt merkt sich die Animation während des Jubels und spielt sie
      // danach; käme sie nach dem Jubel an, bräche sie ihn ab.
      final List<String> scripts = avatarScriptsToSend(
        isReady: true,
        animation: AvatarAnimation.walk,
        gender: AvatarGender.male,
        cheers: 1,
        sentAnimation: AvatarAnimation.idle,
        sentGender: AvatarGender.male,
        sentYawDegrees: 0,
        sentPatchColors: const <int>[],
        sentCheers: 0,
      );
      expect(scripts, <String>[
        avatarSetAnimationScript(AvatarAnimation.walk),
        avatarCheerScript,
      ]);
    });
  });

  group('Drehung (P31b)', () {
    test('ganze Grad gehen als Bogenmaß hinaus, mit Wache', () {
      expect(
        avatarSetYawScript(90),
        'window.FactAvatar && FactAvatar.setYaw(1.57080);',
      );
      expect(
        avatarSetYawScript(-60),
        'window.FactAvatar && FactAvatar.setYaw(-1.04720);',
      );
      expect(
        avatarSetYawScript(180),
        'window.FactAvatar && FactAvatar.setYaw(3.14159);',
      );
    });

    test('eine geänderte Drehung schickt nur die Drehung', () {
      expect(
        avatarScriptsToSend(
          isReady: true,
          animation: AvatarAnimation.idle,
          gender: AvatarGender.male,
          yawDegrees: -61,
          sentAnimation: AvatarAnimation.idle,
          sentGender: AvatarGender.male,
          sentYawDegrees: -60,
          sentPatchColors: const <int>[],
        ),
        <String>[avatarSetYawScript(-61)],
      );
    });

    test('dieselbe Drehung schickt nichts', () {
      // Das ist die Totzone: der Kompass liefert bis zu 60 Werte je
      // Sekunde, über den Kanal geht nur ein neuer ganzer Grad.
      expect(
        avatarScriptsToSend(
          isReady: true,
          animation: AvatarAnimation.idle,
          gender: AvatarGender.male,
          yawDegrees: -60,
          sentAnimation: AvatarAnimation.idle,
          sentGender: AvatarGender.male,
          sentYawDegrees: -60,
          sentPatchColors: const <int>[],
        ),
        isEmpty,
      );
    });

    test('vor dem Laden geht keine Drehung hinaus', () {
      expect(
        avatarScriptsToSend(
          isReady: false,
          animation: AvatarAnimation.idle,
          gender: AvatarGender.male,
          yawDegrees: 45,
        ),
        isEmpty,
      );
    });
  });

  group('Aufnäher (P31)', () {
    test('Farben gehen als Hexzahlen hinaus, nicht als Text', () {
      expect(
        avatarSetPatchesScript(const <int>[0x1E5FAD, 0x0000FF]),
        'window.FactAvatar && FactAvatar.setPatches([0x1e5fad, 0x0000ff]);',
      );
    });

    test('mehr als vier und Werte außerhalb von 24 Bit fallen heraus', () {
      expect(
        avatarSetPatchesScript(const <int>[-1, 1, 2, 0x1000000, 3, 4, 5]),
        'window.FactAvatar && FactAvatar.setPatches('
        '[0x000001, 0x000002, 0x000003, 0x000004]);',
      );
    });

    test('dieselben Farben in einer neuen Liste schicken nichts', () {
      // Der Provider baut bei jedem Sammeln eine neue Liste. Verglichen wird
      // der Inhalt, nicht die Identität.
      expect(
        avatarScriptsToSend(
          isReady: true,
          animation: AvatarAnimation.idle,
          gender: AvatarGender.male,
          patchColors: <int>[0x1E5FAD],
          sentAnimation: AvatarAnimation.idle,
          sentGender: AvatarGender.male,
          sentYawDegrees: 0,
          sentPatchColors: <int>[0x1E5FAD],
        ),
        isEmpty,
      );
    });

    test('ein neuer Aufnäher schickt die ganze Liste', () {
      expect(
        avatarScriptsToSend(
          isReady: true,
          animation: AvatarAnimation.idle,
          gender: AvatarGender.male,
          patchColors: const <int>[0x1E5FAD, 0xB03018],
          sentAnimation: AvatarAnimation.idle,
          sentGender: AvatarGender.male,
          sentYawDegrees: 0,
          sentPatchColors: const <int>[0x1E5FAD],
        ),
        <String>[
          avatarSetPatchesScript(const <int>[0x1E5FAD, 0xB03018]),
        ],
      );
    });

    test('Jubel bleibt der letzte Aufruf', () {
      final List<String> scripts = avatarScriptsToSend(
        isReady: true,
        animation: AvatarAnimation.idle,
        gender: AvatarGender.male,
        cheers: 1,
        yawDegrees: 10,
        patchColors: const <int>[0x1E5FAD],
        sentAnimation: AvatarAnimation.idle,
        sentGender: AvatarGender.male,
        sentCheers: 0,
        sentYawDegrees: 0,
        sentPatchColors: const <int>[],
      );
      expect(scripts.last, avatarCheerScript);
      expect(scripts, hasLength(3));
    });
  });

  group('Pause (P36)', () {
    test('der Aufruf trägt die Wache und den Wert', () {
      expect(
        avatarSetPausedScript(paused: true),
        'window.FactAvatar && FactAvatar.setPaused(true);',
      );
      expect(
        avatarSetPausedScript(paused: false),
        'window.FactAvatar && FactAvatar.setPaused(false);',
      );
    });

    test('nach dem Laden läuft die Figur, ohne dass etwas hinausgeht', () {
      final List<String> scripts = avatarScriptsToSend(
        isReady: true,
        animation: AvatarAnimation.idle,
        gender: AvatarGender.male,
      );
      expect(scripts.where((String s) => s.contains('setPaused')), isEmpty);
    });

    test('eine Pause geht hinaus, und zwar zuerst', () {
      final List<String> scripts = avatarScriptsToSend(
        isReady: true,
        animation: AvatarAnimation.walk,
        gender: AvatarGender.male,
        paused: true,
      );
      expect(scripts.first, avatarSetPausedScript(paused: true));
    });

    test('dieselbe Pause geht nicht zweimal hinaus', () {
      final List<String> scripts = avatarScriptsToSend(
        isReady: true,
        animation: AvatarAnimation.idle,
        gender: AvatarGender.male,
        sentAnimation: AvatarAnimation.idle,
        sentGender: AvatarGender.male,
        sentYawDegrees: 0,
        sentPatchColors: const <int>[],
        sentCheers: 0,
        paused: true,
        sentPaused: true,
      );
      expect(scripts, isEmpty);
    });

    test('nach der Pause läuft sie wieder', () {
      final List<String> scripts = avatarScriptsToSend(
        isReady: true,
        animation: AvatarAnimation.idle,
        gender: AvatarGender.male,
        sentAnimation: AvatarAnimation.idle,
        sentGender: AvatarGender.male,
        sentYawDegrees: 0,
        sentPatchColors: const <int>[],
        sentCheers: 0,
        sentPaused: true,
      );
      expect(scripts, <String>[avatarSetPausedScript(paused: false)]);
    });

    test('die Seite und die Figur kennen die Pause', () {
      final String html = File('assets/avatar/index.html').readAsStringSync();
      final String figure = File(
        'assets/avatar/tourist-character.js',
      ).readAsStringSync();
      expect(html, contains('setPaused: function'));
      expect(html, contains('instanz.setPaused('));
      expect(figure, contains('setPaused(v)'));
      expect(figure, contains('cancelAnimationFrame(raf)'));
    });
  });

  group('Vertrag zur HTML-Datei', () {
    // Gelesen und nicht nachgebaut: der Test soll fallen, wenn das Asset sich
    // ändert, nicht wenn eine Kopie davon sich ändert.
    final String html = File('assets/avatar/index.html').readAsStringSync();

    test('die Datei legt genau die Schnittstelle an, die Dart aufruft', () {
      expect(html, contains('window.$avatarBridgeName = {'));
    });

    test('sie hat die sechs Funktionen, die Dart benutzt', () {
      expect(html, contains('setAnim: function'));
      expect(html, contains('setGender: function'));
      expect(html, contains('cheer: function'));
      expect(html, contains('isReady: function'));
      expect(html, contains('setYaw: function'));
      expect(html, contains('setPatches: function'));
    });

    test('Drehung und Aufnäher kommen in der Figur an (P31)', () {
      // Ohne diese Stellen riefe `index.html` ins Leere, und niemand merkte
      // es: `runJavaScript` meldet keinen Fehler des Skripts.
      final String figure = File(
        'assets/avatar/tourist-character.js',
      ).readAsStringSync();
      expect(html, contains('instanz.setYaw('));
      expect(html, contains('instanz.setPatches('));
      expect(
        figure,
        contains('setYaw(v) { opts.autoRotate = false; opts.yaw = v; },'),
      );
      expect(
        figure,
        contains('else if (opts.yaw != null) tourist.rotation.y = opts.yaw;'),
      );
      expect(figure, contains('function setPatches(colors)'));
      expect(figure, contains('patchSlots'));
    });

    test('die Figur ist der Großkopf-Entdecker (P31)', () {
      final String figure = File(
        'assets/avatar/tourist-character.js',
      ).readAsStringSync();
      expect(
        figure,
        contains(
          "const tourist = buildExplorer(THREE, opts.gender === 'female');",
        ),
      );
      expect(figure, isNot(contains('function buildCharacter(')));
      expect(figure, contains('hipsY: HY'));
    });

    test('wave hebt den rechten Arm nach außen (`3c92372`)', () {
      // Vorher -2.0: der Arm drehte nach innen hinter den großen Kopf.
      final String figure = File(
        'assets/avatar/tourist-character.js',
      ).readAsStringSync();
      expect(figure, contains('armR.rotation.z =  2.2;'));
      expect(figure, contains('armL.rotation.z = -0.08;'));
      expect(figure, isNot(contains('armR.rotation.z = -2.0;')));
    });

    test('die Figur kennt die Animation, die der Jubel abspielt', () {
      // Ohne `cheer` in `ANIMATIONS` fiele `play('cheer')` stumm auf `idle`
      // zurück (`ANIMATIONS[name] ? name : 'idle'`), und niemand merkte es.
      final String figure = File(
        'assets/avatar/tourist-character.js',
      ).readAsStringSync();
      expect(figure, contains('cheer(joints, t) {'));
      expect(html, contains("play('cheer')"));
    });

    test('sie kennt dieselben Animationsnamen wie der Wertebereich', () {
      for (final AvatarAnimation animation in AvatarAnimation.values) {
        expect(
          html,
          contains("'${animation.jsName}'"),
          reason: animation.jsName,
        );
      }
    });

    test('sie lädt die beiden Skripte aus demselben Verzeichnis', () {
      // Relative Pfade, weil `loadFlutterAsset` das Verzeichnis als
      // Wurzel setzt. Ein absoluter Pfad ginge auf dem Gerät ins Leere.
      expect(html, contains('src="three.min.js"'));
      expect(html, contains('src="tourist-character.js"'));
      expect(html, isNot(contains('src="/')));
      expect(html, isNot(contains('http://')));
      expect(
        html,
        isNot(contains('https://')),
        reason:
            'Die Figur lädt nichts aus dem Netz. Ein WebView, der das täte, '
            'wäre ein Weg nach draußen, den niemand bemerkt.',
      );
    });

    test('nichts in der Seite nimmt Gesten an', () {
      // Der WebView ist ein eigener Empfänger. `IgnorePointer` auf der
      // Flutter-Seite allein genügt nicht.
      expect(html, contains('pointer-events: none'));
    });

    test('der Hintergrund ist durchsichtig', () {
      // Ein weißer Kasten über der Karte wäre der auffälligste Fehler dieses
      // Schritts.
      expect(html, contains('background: transparent'));
      expect(html, contains("background: 'transparent'"));
    });
  });

  group('Die Assets liegen da und sind die der Quelle', () {
    /// Die Länge von [path] in Zeichen, mit CRLF auf LF gebracht.
    ///
    /// ## Warum normalisiert und nicht die Byte-Größe der Datei
    ///
    /// **Weil eine Byte-Größe bei einer Textdatei eine Aussage über die
    /// Zeilenenden ist und nicht über den Inhalt.** Im CI gemessen:
    /// `tourist-character.js` hat lokal 30.893 Bytes und auf dem Linux-Läufer
    /// 29.962. Die Differenz ist genau 931, und die Datei hat genau 931 Zeilen
    /// mit CRLF; Git normalisiert sie beim Einchecken auf LF, die
    /// Windows-Arbeitskopie holt sie beim Auschecken zurück.
    ///
    /// Eine Byte-Größe wäre damit grün auf dem einen Rechner und rot auf dem
    /// anderen. Normalisiert ist die Zahl auf jeder Plattform dieselbe.
    ///
    /// **Kein Hash, und das ist kein Verzicht auf Strenge.** Ein SHA-256 wäre
    /// schärfer und bräuchte `package:crypto`, das hier nur als indirekte
    /// Abhängigkeit vorliegt. Eine indirekte Abhängigkeit direkt zu benutzen
    /// ist genau die Bauform, die die Paket-Regeln verbieten: sie kann mit
    /// jedem `pub upgrade` verschwinden. Länge plus die Kennzeichen unten
    /// fangen jeden Tausch, der in der Praxis vorkommt.
    int normalizedLength(String path) =>
        File(path).readAsStringSync().replaceAll('\r\n', '\n').length;

    test('index.html liegt da', () {
      expect(File('assets/avatar/index.html').existsSync(), isTrue);
    });

    test('three.min.js ist unverändert die der Quelle', () {
      // three.js r160, UMD, aus `08_Flutter/assets/tourist/`. 670 KB, und
      // damit der Grund, aus dem `REBUILD_STATUS.md` mit „270 KB" falsch lag:
      // gemessen sind es 704 KB für alle drei Dateien.
      expect(normalizedLength('assets/avatar/three.min.js'), 669884);
      final String head = File(
        'assets/avatar/three.min.js',
      ).readAsStringSync().substring(0, 400);
      expect(head, contains('Copyright 2010-2023 Three.js Authors'));
      expect(
        head,
        contains('deprecated with r150+'),
        reason: 'Die Datei warnt selbst, dass sie die letzte UMD-Fassung ist.',
      );
    });

    test(
      'tourist-character.js ist das Modell der Quelle plus P30, P31, P36 und P44c',
      () {
        // Die Datei des eingefrorenen Ports, ergänzt um markierte Stellen:
        // „FACT P30“ (`cheer`, `CHEER_SECONDS`, das Vormerken in `play`),
        // „FACT P31“ (Großkopf-Entdecker der PWA aus `8631979`, Drehung,
        // Aufnäher, Winke-Fix; die alten, unerreichbaren Bauten sind heraus)
        // und „FACT P36“ (`setPaused`, die Bildschleife hält an). Gezählt
        // werden **Zeichen**, nicht Bytes: `readAsStringSync` liest UTF-8, und
        // die Datei trägt Mehrfachbyte-Zeichen. Jede Änderung zieht die Zahl
        // bewusst mit.
        expect(normalizedLength('assets/avatar/tourist-character.js'), 41600);
        final String marked = File(
          'assets/avatar/tourist-character.js',
        ).readAsStringSync();
        expect(
          marked.split('FACT P30').length - 1,
          4,
          reason: 'Jede Änderung aus P30 trägt die Marke.',
        );
        expect(
          marked.split('FACT P31').length - 1,
          9,
          reason: 'Jede Änderung aus P31 trägt die Marke.',
        );
        expect(
          marked.split('FACT P36').length - 1,
          2,
          reason: 'Jede Änderung aus P36 trägt die Marke.',
        );
        // P44c: die Kiosk-Kleidung der PWA (Kopf, Brille, Mantel, Hemd,
        // Umfärben von Rucksack und Schal), samt Abweichungen.
        expect(
          marked.split('FACT P44c').length - 1,
          4,
          reason: 'Jede Änderung aus P44c trägt die Marke.',
        );
        final String content = File(
          'assets/avatar/tourist-character.js',
        ).readAsStringSync();
        expect(content, contains('FACT — 3D Tourist Character'));
        expect(
          content,
          contains('FactTourist'),
          reason: 'Der Name, den index.html aufruft.',
        );
      },
    );

    test('die Lizenz liegt daneben', () {
      // Dieselbe Ablage wie bei den Schriften: die Lizenz liegt neben dem
      // Gegenstand, den sie deckt.
      final File license = File('assets/avatar/LICENSE-three.js.txt');
      expect(license.existsSync(), isTrue);
      expect(license.readAsStringSync(), contains('MIT'));
    });
  });

  group('Kleidung (P44c)', () {
    const AvatarOutfit outfit = AvatarOutfit(
      shirt: 0x23395d,
      pieces: <AvatarOutfitSlot, AvatarOutfitPiece>{
        AvatarOutfitSlot.head: AvatarOutfitPiece(
          AvatarOutfitModel.cap,
          0x2b5fa8,
        ),
        AvatarOutfitSlot.neck: AvatarOutfitPiece(
          AvatarOutfitModel.scarf,
          0x2e6fc0,
          color2: 0xffffff,
        ),
      },
    );

    test('setOutfit bekommt jeden Platz, leere als null', () {
      expect(
        avatarSetOutfitScript(outfit),
        'window.FactAvatar && FactAvatar.setOutfit({shirt: 0x23395d, '
        "head: {model: 'cap', color: 0x2b5fa8, color2: null}, eyes: null, "
        "back: null, neck: {model: 'scarf', color: 0x2e6fc0, color2: 0xffffff}, "
        'coat: null});',
      );
    });

    test('nichts angezogen legt alles ab', () {
      expect(
        avatarSetOutfitScript(AvatarOutfit.none),
        'window.FactAvatar && FactAvatar.setOutfit({shirt: null, head: null, '
        'eyes: null, back: null, neck: null, coat: null});',
      );
    });

    test(
      'ein Teil auf dem falschen Platz oder mit kaputter Farbe fällt heraus',
      () {
        const AvatarOutfit wrong = AvatarOutfit(
          shirt: 0x1000000,
          pieces: <AvatarOutfitSlot, AvatarOutfitPiece>{
            AvatarOutfitSlot.eyes: AvatarOutfitPiece(AvatarOutfitModel.cap, 1),
            AvatarOutfitSlot.coat: AvatarOutfitPiece(
              AvatarOutfitModel.coat,
              -1,
            ),
          },
        );
        expect(
          avatarSetOutfitScript(wrong),
          'window.FactAvatar && FactAvatar.setOutfit({shirt: null, head: null, '
          'eyes: null, back: null, neck: null, coat: null});',
        );
      },
    );

    test('der erste Abgleich schickt keine leere Kleidung', () {
      // Die Seite startet ohne Kleidung; ein leeres setOutfit wäre ein
      // Aufruf ohne Wirkung.
      final List<String> scripts = avatarScriptsToSend(
        isReady: true,
        animation: AvatarAnimation.idle,
        gender: AvatarGender.male,
      );
      expect(
        scripts,
        isNot(contains(avatarSetOutfitScript(AvatarOutfit.none))),
      );
    });

    test('der erste Abgleich schickt die Kleidung des Kontos', () {
      final List<String> scripts = avatarScriptsToSend(
        isReady: true,
        animation: AvatarAnimation.idle,
        gender: AvatarGender.male,
        outfit: outfit,
      );
      expect(scripts, contains(avatarSetOutfitScript(outfit)));
    });

    test('unveränderte Kleidung geht nicht noch einmal hinaus', () {
      final List<String> scripts = avatarScriptsToSend(
        isReady: true,
        animation: AvatarAnimation.idle,
        gender: AvatarGender.male,
        outfit: outfit,
        sentAnimation: AvatarAnimation.idle,
        sentGender: AvatarGender.male,
        sentYawDegrees: 0,
        sentPatchColors: const <int>[],
        // Gleich nach Wert, nicht dieselbe Instanz: der Provider baut sie
        // bei jeder Auswertung neu.
        sentOutfit: AvatarOutfit(
          shirt: outfit.shirt,
          pieces: {...outfit.pieces},
        ),
      );
      expect(scripts, isEmpty);
    });

    test('eine geänderte Kleidung geht hinaus, nach der Fassung', () {
      final List<String> scripts = avatarScriptsToSend(
        isReady: true,
        animation: AvatarAnimation.idle,
        gender: AvatarGender.female,
        outfit: outfit,
        sentAnimation: AvatarAnimation.idle,
        sentGender: AvatarGender.male,
        sentYawDegrees: 0,
        sentPatchColors: const <int>[],
        sentOutfit: AvatarOutfit.none,
      );
      expect(scripts, <String>[
        avatarSetGenderScript(AvatarGender.female),
        avatarSetOutfitScript(outfit),
      ]);
    });

    test('vor dem Laden geht keine Kleidung hinaus', () {
      expect(
        avatarScriptsToSend(
          isReady: false,
          animation: AvatarAnimation.idle,
          gender: AvatarGender.male,
          outfit: outfit,
        ),
        isEmpty,
      );
    });

    test('Seite und Figur kennen setOutfit und jedes Modell', () {
      // `runJavaScript` meldet keinen Fehler des Skripts: ein Modell, das
      // Dart schickt und die Seite verwirft, wäre ein Teil, das niemand sieht.
      final String html = File('assets/avatar/index.html').readAsStringSync();
      final String figure = File(
        'assets/avatar/tourist-character.js',
      ).readAsStringSync();
      expect(html, contains('setOutfit: function'));
      expect(html, contains('instanz.setOutfit(kleidung)'));
      expect(html, contains('outfit: kleidung,'));
      expect(figure, contains('function setOutfit(outfit)'));
      expect(figure, contains('if (opts.outfit) setOutfit(opts.outfit);'));
      expect(figure, contains('      setOutfit,'));
      for (final AvatarOutfitModel model in AvatarOutfitModel.values) {
        expect(html, contains("'${model.jsName}'"), reason: model.jsName);
        final bool built = switch (model.slot) {
          AvatarOutfitSlot.head => figure.contains("case '${model.jsName}':"),
          AvatarOutfitSlot.eyes || AvatarOutfitSlot.coat =>
            figure.contains("model !== '${model.jsName}'") ||
                figure.contains("model === '${model.jsName}'"),
          // Rucksack und Schal färben die Teile der Figur um, ohne Modell.
          AvatarOutfitSlot.back || AvatarOutfitSlot.neck => figure.contains(
            "if (slot === 'back' || slot === 'neck') { tintExplorer(slot, it);",
          ),
        };
        expect(built, isTrue, reason: model.jsName);
      }
    });
  });
}
