import 'dart:io';

import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/profile/domain/imprint_details.dart';
import 'package:fact_app/services/links/legal_links.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Mailvorlagen unter `supabase/templates/` (P117, J111).
///
/// Sie gehen nicht mit der App hinaus, sondern werden im Supabase-Projekt
/// eingetragen. Dieser Test hält fest, was dabei niemand sehen würde: der
/// falsche Link, ein nachgeladenes Bild, ein altes Impressum.
void main() {
  final String config = File('supabase/config.toml').readAsStringSync();

  for (final String name in <String>['confirmation', 'recovery']) {
    group(name, () {
      final String mail = File(
        'supabase/templates/$name.html',
      ).readAsStringSync();

      test('benutzt nur den Link, den die App einlösen kann', () {
        // Die App tauscht einen `code` ein (PKCE). Den hängt nur der Weg über
        // `ConfirmationURL` an die Adresse; mit `TokenHash` oder `Token` käme
        // sie nicht zurecht.
        final Set<String> variables = RegExp(
          r'\{\{\s*([^}]*?)\s*\}\}',
        ).allMatches(mail).map((Match m) => m.group(1)!).toSet();
        expect(variables, <String>{'.ConfirmationURL'});
      });

      test('lädt nichts nach und verlinkt sonst nur die Hilfe', () {
        expect(
          mail,
          isNot(
            matches(
              RegExp(
                '<img|<script|<link|<style|url\\(|https?:',
                multiLine: true,
              ),
            ),
          ),
        );
        final Set<String> links = RegExp(
          'href="([^"]*)"',
        ).allMatches(mail).map((Match m) => m.group(1)!).toSet();
        expect(links, <String>{
          '{{ .ConfirmationURL }}',
          'mailto:$supportEmailAddress',
        });
      });

      test('steht deutsch und englisch in einer Mail', () {
        final int german = mail.indexOf('<td lang="de"');
        final int english = mail.indexOf('<td lang="en"');
        expect(german, greaterThan(0));
        expect(english, greaterThan(german));
        expect(
          '{{ .ConfirmationURL }}'.allMatches(mail.substring(english)),
          hasLength(1),
        );
      });

      test('nennt den Anbieter wie das Impressum der App', () {
        expect(
          mail,
          contains(
            '$imprintOperatorName, '
            '${imprintPostalAddress.replaceAll('\n', ', ')}',
          ),
        );
      });

      test('nimmt nur Farben der hellen App', () {
        const FactColors colors = FactColors.light;
        final Set<String> allowed = <Color>[
          colors.bg,
          colors.surface,
          colors.surfaceEdge,
          colors.ink,
          colors.ink2,
          colors.redText,
          colors.redFill,
          const Color(0xFFFFFFFF),
        ].map(_hex).toSet();
        final Set<String> used = RegExp(
          '#[0-9A-Fa-f]{6}',
        ).allMatches(mail).map((Match m) => m.group(0)!.toUpperCase()).toSet();
        expect(used.difference(allowed), isEmpty);
      });

      test('ist lokal eingetragen', () {
        expect(
          config,
          contains(
            RegExp(
              '\\[auth\\.email\\.template\\.$name\\]\\s+subject = "[^"]+"\\s+'
              'content_path = "\\./supabase/templates/$name\\.html"',
            ),
          ),
        );
      });
    });
  }
}

String _hex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
