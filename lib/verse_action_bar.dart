import 'package:flutter/material.dart';

/// One accessible action in the compact verse toolbar.
class VerseAction {
  const VerseAction(this.icon, this.label, this.tooltip, this.onPressed);

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback onPressed;
}

/// Keeps every action on a single row. Only exceptionally narrow windows
/// scroll horizontally rather than shrinking the touch targets below 48 dp.
class VerseActionBar extends StatelessWidget {
  const VerseActionBar({super.key, required this.actions});

  final List<VerseAction> actions;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final minWidth = actions.length * 48.0;
      final width = constraints.maxWidth < minWidth
          ? minWidth
          : constraints.maxWidth;
      final showLabels = constraints.maxWidth >= actions.length * 54.0 &&
          MediaQuery.textScalerOf(context).scale(11) <= 14;
      final row = SizedBox(
        width: width,
        child: Row(children: [
          for (final action in actions)
            Expanded(
              child: Tooltip(
                message: action.tooltip,
                child: TextButton(
                  key: ValueKey(action.tooltip),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    tapTargetSize: MaterialTapTargetSize.padded,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: action.onPressed,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(action.icon, size: 22),
                      if (showLabels) ...[
                        const SizedBox(height: 2),
                        Text(action.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ]),
      );
      return constraints.maxWidth < minWidth
          ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: row)
          : row;
    });
  }
}
