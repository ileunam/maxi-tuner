import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads Fredoka so that the UI tests measure the real text.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final loader = FontLoader('Fredoka')
    ..addFont(rootBundle.load('assets/fonts/Fredoka-Variable.ttf'));
  await loader.load();
  await testMain();
}
