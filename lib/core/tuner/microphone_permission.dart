enum MicrophonePermissionStatus { granted, denied, permanentlyDenied }

abstract interface class MicrophonePermission {
  /// Never shows a dialog.
  ///
  /// On Android, this cannot detect a permanent denial. Only [request] can.
  Future<MicrophonePermissionStatus> check();

  Future<MicrophonePermissionStatus> request();

  Future<void> openSettings();
}
