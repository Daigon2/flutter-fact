import 'package:fact_app/services/time_zone/platform_time_zone.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der Kanal zur Zone des Geräts (P64).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel channel = MethodChannel(PlatformTimeZone.channelName);

  void answer(Future<Object?>? Function(MethodCall call)? handler) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, handler);

  tearDown(() => answer(null));

  test('liefert den IANA-Namen der Plattform', () async {
    final List<String> calls = <String>[];
    answer((MethodCall call) async {
      calls.add(call.method);
      return 'America/New_York';
    });
    expect(await const PlatformTimeZone().read(), 'America/New_York');
    expect(calls, <String>[PlatformTimeZone.method]);
  });

  test('ohne Gegenstelle, mit Fehler oder ohne Text: null', () async {
    expect(await const PlatformTimeZone().read(), isNull);
    answer((MethodCall call) async => throw PlatformException(code: 'x'));
    expect(await const PlatformTimeZone().read(), isNull);
    answer((MethodCall call) async => 42);
    expect(await const PlatformTimeZone().read(), isNull);
    answer((MethodCall call) async => '');
    expect(await const PlatformTimeZone().read(), isNull);
  });
}
