import 'package:material_ui/material_ui.dart';

import 'tuner_style.dart';

/// Explains why the microphone is unavailable and offers one action.
class NoticePanel extends StatefulWidget {
  const NoticePanel({
    super.key,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
    required this.scale,
  });

  final String title;
  final String body;
  final String actionLabel;
  final Future<void> Function() onAction;
  final double scale;

  @override
  State<NoticePanel> createState() => _NoticePanelState();
}

class _NoticePanelState extends State<NoticePanel> {
  bool _busy = false;

  Future<void> _run() async {
    // Also blocks a second tap before the button is rebuilt as disabled.
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onAction();
    } catch (error, stackTrace) {
      debugPrint('Notice action failed: $error\n$stackTrace');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        26 * widget.scale,
        4,
        26 * widget.scale,
        20 * widget.scale,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: fredoka(26, bold: true)),
          const SizedBox(height: 4),
          Text(widget.body, style: fredoka(19)),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _run,
            style: FilledButton.styleFrom(
              backgroundColor: TunerColors.ink,
              foregroundColor: TunerColors.onInk,
              disabledBackgroundColor: TunerColors.ink.withValues(alpha: 0.6),
              disabledForegroundColor: TunerColors.onInk,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              widget.actionLabel,
              textAlign: TextAlign.center,
              style: fredoka(21, bold: true, color: TunerColors.onInk),
            ),
          ),
        ],
      ),
    );
  }
}
