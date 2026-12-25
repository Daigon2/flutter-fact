import 'package:supabase_flutter/supabase_flutter.dart';

/// Der öffentliche Speicher für Bilder der Redaktion (P128).
const String _bucket = 'published-media';

final RegExp _path = RegExp(
  '^$_bucket/([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}_[0-9]+\\.jpg)\$',
);

/// Die Adresse zu einem Pfad, wie ihn `get_fact_media`,
/// `get_fact_picture_puzzles` und `public.facts.hint_media` nennen.
///
/// Der Server kennt seine eigene Adresse in SQL nicht, [client] schon. Alles,
/// was kein Pfad in diesem Speicher ist, ergibt `null`: Die App lädt Bilder nur
/// von dort, wo auch ihre Daten herkommen.
Uri? storedPictureAddress(SupabaseClient client, Object? path) {
  final String? file = path is String ? _path.firstMatch(path)?.group(1) : null;
  return file == null
      ? null
      : Uri.parse(client.storage.from(_bucket).getPublicUrl(file));
}
