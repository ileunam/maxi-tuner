import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'core/tuner/tuner_contract.dart';

/// Owns the controller and tells it when the app goes to or from the
/// background.
class MaxiTunerApp extends StatefulWidget {
  const MaxiTunerApp({
    super.key,
    required this.createController,
    required this.buildHome,
  });

  /// Called once. The app starts and disposes the controller.
  final TunerController Function() createController;

  final Widget Function(TunerController controller) buildHome;

  @override
  State<MaxiTunerApp> createState() => _MaxiTunerAppState();
}

class _MaxiTunerAppState extends State<MaxiTunerApp>
    with WidgetsBindingObserver {
  late final TunerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.createController();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_controller.start());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        unawaited(_controller.pause());
      case AppLifecycleState.resumed:
        unawaited(_controller.resume());
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        // The permission dialog also makes the app inactive.
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Maxi Tuner',
    debugShowCheckedModeBanner: false,
    home: widget.buildHome(_controller),
  );
}
