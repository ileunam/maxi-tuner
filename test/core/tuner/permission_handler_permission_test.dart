import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/core/tuner/microphone_permission.dart';
import 'package:maxi_tuner/core/tuner/permission_handler_permission.dart';

void main() {
  // Channel and values used by permission_handler_platform_interface 4.4.1.
  const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
  const microphone = 7;
  final messenger = TestWidgetsFlutterBinding.ensureInitialized()
      .defaultBinaryMessenger;

  final calls = <MethodCall>[];
  var status = 0;

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'checkPermissionStatus' => status,
        'requestPermissions' => {microphone: status},
        'openAppSettings' => true,
        _ => throw MissingPluginException(call.method),
      };
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  const expected = {
    0: MicrophonePermissionStatus.denied,
    1: MicrophonePermissionStatus.granted,
    2: MicrophonePermissionStatus.permanentlyDenied, // Restricted.
    3: MicrophonePermissionStatus.granted, // Limited.
    4: MicrophonePermissionStatus.permanentlyDenied,
    5: MicrophonePermissionStatus.granted, // Provisional.
  };
  for (final MapEntry(key: value, value: result) in expected.entries) {
    test('maps status $value to ${result.name}', () async {
      status = value;
      final permission = PermissionHandlerPermission();

      expect(await permission.check(), result);
      expect(calls.single.method, 'checkPermissionStatus');
      expect(calls.single.arguments, microphone);

      expect(await permission.request(), result);
      expect(calls.last.method, 'requestPermissions');
      expect(calls.last.arguments, [microphone]);
    });
  }

  test('opens the app settings', () async {
    await PermissionHandlerPermission().openSettings();
    expect(calls.single.method, 'openAppSettings');
  });
}
