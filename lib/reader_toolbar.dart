import 'package:flutter/material.dart';
import 'verse_action_bar.dart';

/// Labelled reading controls, with horizontal scrolling only on narrow screens.
class ReaderToolbar extends StatelessWidget {
  const ReaderToolbar({super.key, required this.actions, this.active = const {}});
  final List<VerseAction> actions;
  final Set<String> active;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final minCell = MediaQuery.textScalerOf(context).scale(10) > 12 ? 80.0 : 50.0;
    return Material(
      color: colors.surface,
      child: LayoutBuilder(builder: (context, constraints) {
        final minimum = actions.length * minCell;
        final width = constraints.maxWidth < minimum ? minimum : constraints.maxWidth;
        final row = SizedBox(width: width, child: Row(children: [
          for (final action in actions)
            Expanded(child: Tooltip(message: action.tooltip, child: TextButton(
              key: ValueKey(action.tooltip),
              style: TextButton.styleFrom(
                foregroundColor: active.contains(action.label) ? colors.onSecondaryContainer : colors.onSurfaceVariant,
                backgroundColor: active.contains(action.label) ? colors.secondaryContainer : Colors.transparent,
                minimumSize: const Size(48, 52),
                padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: action.onPressed,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(action.icon, size: 22),
                const SizedBox(height: 3),
                Text(action.label, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500)),
              ]),
            ))),
        ]));
        return width > constraints.maxWidth
          ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: row)
          : row;
      }),
    );
  }
}
