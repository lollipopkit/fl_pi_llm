import 'package:fl_lib/fl_lib.dart';
import 'package:material_ui/material_ui.dart';

/// Controllers for one editable HTTP header row. Has object identity so rows
/// keep stable widget keys when an earlier row is removed.
final class HeaderField {
  HeaderField({String name = '', String value = '', VoidCallback? onChanged})
    : name = TextEditingController(text: name),
      value = TextEditingController(text: value) {
    if (onChanged != null) {
      this.name.addListener(onChanged);
      this.value.addListener(onChanged);
    }
  }

  final TextEditingController name;
  final TextEditingController value;

  bool get isNonEmpty => name.text.trim().isNotEmpty || value.text.trim().isNotEmpty;

  ({String name, String value}) get pair => (name: name.text, value: value.text);

  void dispose() {
    name.dispose();
    value.dispose();
  }

  /// Disposes after the current frame so fields still building in this frame
  /// do not read a disposed controller.
  void disposeNextFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) => dispose());
  }
}

/// Editable name/value rows for custom HTTP request headers (shared by
/// custom LLM providers and MCP servers).
final class HeaderRows extends StatelessWidget {
  const HeaderRows({
    super.key,
    required this.fields,
    required this.nameHint,
    required this.onRemove,
  });

  final List<HeaderField> fields;
  final String nameHint;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, h) in fields.indexed)
          Row(
            key: ValueKey(h),
            children: [
              Expanded(flex: 2, child: Input(controller: h.name, label: libL10n.name, hint: nameHint)),
              const SizedBox(width: 6),
              Expanded(flex: 3, child: Input(controller: h.value, label: libL10n.value, obscureText: true)),
              Btn.icon(
                icon: const Icon(Icons.remove_circle_outline, size: 19),
                text: libL10n.delete,
                onTap: () => onRemove(i),
              ),
            ],
          ),
      ],
    );
  }
}
