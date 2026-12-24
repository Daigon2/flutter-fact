/// Das eigene Foto an einem Entwurf (P127, F7).
library;

/// Welche Fassung des Satzes jemand bestätigt hat. Der Server bewahrt sie auf.
/// Ändert sich `creator.photo.mine` im Sinn, braucht es hier einen neuen Wert,
/// höchstens 40 Zeichen lang.
const String storyPhotoRightsVersion = 'foto-2026-12-24';

/// So lange darf ein angefangenes Hochladen weitergehen. Der Server hebt den
/// Platz 24 Stunden auf; die Stunde Abstand ist für den Weg dorthin.
const Duration storyPhotoSendingWindow = Duration(hours: 23);

/// So lange gilt ein angekommenes Foto. An einer nie eingereichten Geschichte
/// räumt der Server es nach 30 Tagen weg (`due_photo_files`); ohne diese Grenze
/// ginge sie danach still ohne Foto hinaus.
const Duration storyPhotoKeptWindow = Duration(days: 28);

/// Ein Foto, das unterwegs ist oder schon ankam.
final class StoryPhotoSending {
  /// Erzeugt es.
  const StoryPhotoSending({
    required this.operation,
    required this.submissionId,
    required this.startedAt,
    this.isDone = false,
  });

  /// Kennung für das Reservieren. Dieselbe Kennung bekommt denselben Platz,
  /// darum entsteht nach einer verlorenen Antwort kein zweites Foto.
  final String operation;

  /// Zu welcher Einreichung.
  final String submissionId;

  /// Wann es losging, nach der Uhr dieses Handys. Verglichen wird es nur mit
  /// ihr, eine falsch gestellte stört deshalb nicht.
  final DateTime startedAt;

  /// Ob der Server die Datei geprüft und angenommen hat.
  final bool isDone;

  /// Ob ein Versuch zu [submissionId] um [now] hier weitermachen kann.
  bool isUsableFor(String submissionId, DateTime now) {
    final Duration age = now.difference(startedAt);
    return this.submissionId == submissionId &&
        !age.isNegative &&
        age < (isDone ? storyPhotoKeptWindow : storyPhotoSendingWindow);
  }

  @override
  bool operator ==(Object other) =>
      other is StoryPhotoSending &&
      other.operation == operation &&
      other.submissionId == submissionId &&
      other.startedAt == startedAt &&
      other.isDone == isDone;

  @override
  int get hashCode => Object.hash(operation, submissionId, startedAt, isDone);
}

/// Ein fertiges, bestätigtes Foto am Gerät.
///
/// Ein Foto ohne Haken gibt es hier nicht: es kommt erst mit der Bestätigung an
/// den Entwurf, und die gilt für genau dieses Bild.
final class StoryPhoto {
  /// Erzeugt es.
  const StoryPhoto({
    required this.file,
    required this.sha256,
    required this.rightsVersion,
    this.sending,
  });

  /// Name der Datei in der Ablage der Fotos.
  final String file;

  /// Prüfsumme der Datei.
  final String sha256;

  /// Welcher Satz bestätigt wurde.
  final String rightsVersion;

  /// Wie weit das Hochladen ist, `null` vor dem ersten Versuch.
  final StoryPhotoSending? sending;

  /// Dasselbe Foto mit neuem Stand des Hochladens.
  StoryPhoto withSending(StoryPhotoSending sending) => StoryPhoto(
    file: file,
    sha256: sha256,
    rightsVersion: rightsVersion,
    sending: sending,
  );

  /// Für den Gerätespeicher.
  Map<String, Object?> toJson() => <String, Object?>{
    'file': file,
    'sha256': sha256,
    'rights_version': rightsVersion,
    'sending': switch (sending) {
      final StoryPhotoSending sending => <String, Object?>{
        'operation': sending.operation,
        'submission_id': sending.submissionId,
        'started_at': sending.startedAt.toUtc().toIso8601String(),
        'done': sending.isDone,
      },
      null => null,
    },
  };

  /// Aus dem Gerätespeicher, `null` bei unlesbarem Inhalt.
  static StoryPhoto? fromJson(Object? raw) => switch (raw) {
    {
      'file': final String file,
      'sha256': final String sha256,
      'rights_version': final String rightsVersion,
    } =>
      StoryPhoto(
        file: file,
        sha256: sha256,
        rightsVersion: rightsVersion,
        sending: _sendingOf(raw['sending']),
      ),
    _ => null,
  };

  static StoryPhotoSending? _sendingOf(Object? raw) {
    if (raw case {
      'operation': final String operation,
      'submission_id': final String submissionId,
      'started_at': final String started,
    }) {
      final DateTime? startedAt = DateTime.tryParse(started);
      return startedAt == null
          ? null
          : StoryPhotoSending(
              operation: operation,
              submissionId: submissionId,
              startedAt: startedAt,
              isDone: raw['done'] == true,
            );
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is StoryPhoto &&
      other.file == file &&
      other.sha256 == sha256 &&
      other.rightsVersion == rightsVersion &&
      other.sending == sending;

  @override
  int get hashCode => Object.hash(file, sha256, rightsVersion, sending);
}
