import 'package:permission_handler/permission_handler.dart';

import 'microphone_permission.dart';

class PermissionHandlerPermission implements MicrophonePermission {
  @override
  Future<MicrophonePermissionStatus> check() async =>
      _convert(await Permission.microphone.status);

  @override
  Future<MicrophonePermissionStatus> request() async =>
      _convert(await Permission.microphone.request());

  @override
  Future<void> openSettings() => openAppSettings();

  static MicrophonePermissionStatus _convert(PermissionStatus status) =>
      switch (status) {
        PermissionStatus.granted ||
        PermissionStatus.limited ||
        PermissionStatus.provisional => MicrophonePermissionStatus.granted,
        PermissionStatus.denied => MicrophonePermissionStatus.denied,
        // The app cannot ask again in either case.
        PermissionStatus.permanentlyDenied || PermissionStatus.restricted =>
          MicrophonePermissionStatus.permanentlyDenied,
      };
}
