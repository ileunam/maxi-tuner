import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads Cabin so that the UI tests measure the real text.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final loader = FontLoader('Cabin')
    ..addFont(rootBundle.load('assets/fonts/Cabin-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Cabin-Bold.ttf'));
  await loader.load();
  await testMain();
}
