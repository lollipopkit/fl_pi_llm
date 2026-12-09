import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm_ui/src/core/llm.dart';
import 'package:material_ui/material_ui.dart';

/// [child] once [Llm.runtime] has started: what reads the providers and
/// models waits for them rather than drawing an Agent with none set up.
final class LlmStarted extends StatefulWidget {
  const LlmStarted({super.key, required this.child});

  final Widget child;

  @override
  State<LlmStarted> createState() => _LlmStartedState();
}

final class _LlmStartedState extends State<LlmStarted> {
  Future<void>? _starting;

  @override
  Widget build(BuildContext context) {
    // Started elsewhere — another page's retry — after this one failed.
    return ValueListenableBuilder<bool>(
      valueListenable: Llm.running,
      builder: (context, running, _) => running ? widget.child : _buildStarting(context),
    );
  }

  Widget _buildStarting(BuildContext context) {
    final starting = _starting ??= Llm.runtime();
    return FutureBuilder<void>(
      future: starting,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 23),
                  child: Text('${snap.error}', textAlign: TextAlign.center),
                ),
                Btn.text(
                  text: libL10n.retry,
                  onTap: () => setState(() => _starting = Llm.runtime()),
                ),
              ],
            ),
          );
        }
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: SizedLoading.medium);
        }
        return widget.child;
      },
    );
  }
}
