/// [PhotoFiles] im privaten Ordner der App (P127, F7).
library;

import 'dart:io';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/services/photos/photo_files.dart';
import 'package:fact_app/services/photos/photo_source.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Nimmt einen Ordner aus der Cloud-Sicherung des Handys.
typedef ExcludeFromBackup = Future<void> Function(String path);

/// Auf iOS liegt der private Ordner in der iCloud-Sicherung, solange niemand
/// widerspricht. Dafür gibt es keinen Weg aus Dart; die Gegenseite steht in
/// `ios/Runner/AppDelegate.swift`. Auf Android schließen `allowBackup` und
/// `data_extraction_rules.xml` alles aus.
Future<void> excludeFromICloud(String path) async {
  if (Platform.isIOS) {
    await const MethodChannel(
      'fact/photo_backup',
    ).invokeMethod<void>('exclude', path);
  }
}

/// Erfüllt [PhotoFiles]. Der Ordner heißt `story_photos`, darin hat jedes Konto
/// seinen eigenen, und in [_incoming] liegt, was gerade zugeschnitten wird.
class DevicePhotoFiles implements PhotoFiles {
  /// Erzeugt die Ablage. Tests nennen eigene Ordner.
  DevicePhotoFiles({
    this._support = getApplicationSupportDirectory,
    this._exclude = excludeFromICloud,
  });

  static const String _incoming = 'incoming';
  static const String _accounts = 'accounts';
  static final RegExp _uuid = RegExp(r'^[0-9a-f-]{36}$');
  static final RegExp _name = RegExp(r'^[0-9a-f-]{36}\.jpg$');

  final Future<Directory> Function() _support;
  final ExcludeFromBackup _exclude;

  Future<Directory> _root() async =>
      Directory('${(await _support()).path}/story_photos');

  /// Ein Ordner darin, angelegt und von der Sicherung ausgenommen. Klappt das
  /// Ausnehmen nicht, gibt es ihn nicht: lieber kein Foto als eines in der
  /// Cloud.
  Future<Directory> _open(String path) async {
    final Directory root = await _root();
    final Directory folder = Directory('${root.path}/$path');
    await folder.create(recursive: true);
    await _exclude(root.path);
    return folder;
  }

  /// Mit Vorsilbe: ein Konto namens `..` führte sonst hinaus.
  static String _folderOf(String account) =>
      '$_accounts/a_${Uri.encodeComponent(account)}';

  static String? _accountOf(String folder) {
    if (!folder.startsWith('a_')) {
      return null;
    }
    try {
      return Uri.decodeComponent(folder.substring(2));
    } on ArgumentError {
      return null;
    }
  }

  static String _last(FileSystemEntity entity) =>
      entity.path.split(RegExp(r'[/\\]')).last;

  Future<File?> _file(String account, String file) async => _name.hasMatch(file)
      ? File('${(await _root()).path}/${_folderOf(account)}/$file')
      : null;

  @override
  Future<String> keep(String account, Uint8List jpeg) async {
    File? part;
    try {
      final Directory folder = await _open(_folderOf(account));
      final String name = '${newOperationId()}.jpg';
      // Erst unter anderem Namen: bricht das Schreiben ab, gibt es keine halbe
      // Datei, die wie ein Foto aussieht.
      part = File('${folder.path}/$name.part');
      await part.writeAsBytes(jpeg, flush: true);
      await part.rename('${folder.path}/$name');
      return name;
    } on Exception {
      await _drop(part);
      throw const PhotoFailure(PhotoTrouble.notSaved);
    }
  }

  @override
  Future<Uint8List?> read(String account, String file) async {
    try {
      return await (await _file(account, file))?.readAsBytes();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<void> delete(String account, String file) async =>
      _drop(await _file(account, file));

  @override
  Future<void> deleteAll(String account) async =>
      _drop(Directory('${(await _root()).path}/${_folderOf(account)}'));

  @override
  Future<void> sweep(String? Function(String account) inUse) async {
    final Directory root = await _root();
    await _drop(Directory('${root.path}/$_incoming'));
    for (final FileSystemEntity folder in await _list(
      Directory('${root.path}/$_accounts'),
    )) {
      final String? account = _accountOf(_last(folder));
      for (final FileSystemEntity file in await _list(Directory(folder.path))) {
        // Erst jetzt gefragt: seit dem Auflisten kann ein Entwurf dazugekommen
        // sein.
        if (account == null || _last(file) != inUse(account)) {
          await _drop(file);
        }
      }
    }
  }

  /// Zieht ein gewähltes Foto aus dem Zwischenspeicher der Kamera hierher. Dort
  /// löscht es niemand, und es trägt noch den Aufnahmeort.
  Future<PickedPhoto> adopt(String path) async {
    final File picked = File(path);
    try {
      final Directory folder = await _open(_incoming);
      final String target = '${folder.path}/${newOperationId()}';
      try {
        await picked.rename(target);
      } on FileSystemException {
        // Anderer Datenträger: dann kopieren.
        await picked.copy(target);
      }
      return PickedPhoto(target);
    } on Exception {
      throw const PhotoFailure(PhotoTrouble.notSaved);
    } finally {
      await _drop(picked);
      // Android legt je Auswahl einen Ordner mit einer UUID als Namen an. Nur
      // den, nie den Zwischenspeicher selbst.
      if (_uuid.hasMatch(_last(picked.parent))) {
        await _drop(picked.parent, recursive: false);
      }
    }
  }

  /// Löscht ein mit [adopt] geholtes Foto.
  Future<void> release(PickedPhoto photo) => _drop(File(photo.path));

  static Future<List<FileSystemEntity>> _list(Directory folder) async {
    try {
      return await folder.list(followLinks: false).toList();
    } on FileSystemException {
      return const <FileSystemEntity>[];
    }
  }

  static Future<void> _drop(
    FileSystemEntity? entity, {
    bool recursive = true,
  }) async {
    try {
      await entity?.delete(recursive: recursive);
    } on FileSystemException {
      // Schon weg. Bleibt doch etwas, nimmt es der nächste Start.
    }
  }
}
