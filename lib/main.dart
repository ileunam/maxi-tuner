import 'package:flutter/widgets.dart';

import 'app.dart';
import 'core/audio/record_audio_source.dart';
import 'core/tuner/permission_handler_permission.dart';
import 'core/tuner/tuner_engine.dart';
import 'ui/tuner_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaxiTunerApp(
      createController: () => TunerEngine(
        source: RecordAudioSource(),
        permission: PermissionHandlerPermission(),
      ),
      buildHome: (controller) => TunerScreen(controller: controller),
    ),
  );
}
