import 'package:flutter/widgets.dart';

// Layout decisions use the space a screen actually gets (LayoutBuilder constraints),
// not the window size, so they also hold inside the desktop frame.

/// Enough room for a side panel next to the main content.
bool isWide(BoxConstraints c) => c.maxWidth >= 720;

/// A phone on its side: wide but short.
bool isLandscape(BoxConstraints c) => c.maxWidth >= 600 && c.maxHeight < 500;

/// How many card columns fit in [width], each at least [minWidth] wide.
int columnsFor(double width, {double minWidth = 300, int max = 3}) =>
    (width / minWidth).floor().clamp(1, max);

/// Lays [children] out in rows of [columns] equal-width cells.
class CardColumns extends StatelessWidget {
  final int columns;
  final double spacing;
  final List<Widget> children;

  const CardColumns({
    super.key,
    required this.columns,
    required this.children,
    this.spacing = 12,
  });

  @override
  Widget build(BuildContext context) {
    if (columns <= 1) return Column(children: children);
    return Column(
      children: [
        for (var i = 0; i < children.length; i += columns)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var j = i; j < i + columns; j++) ...[
                if (j > i) SizedBox(width: spacing),
                Expanded(child: j < children.length ? children[j] : const SizedBox.shrink()),
              ],
            ],
          ),
      ],
    );
  }
}
