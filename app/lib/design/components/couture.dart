import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// A row of words to choose from (occasions, filters): the chosen one gets a
/// brass underline. Replaces chip rows; scrolls sideways on small screens.
class WordTabs<T> extends StatelessWidget {
  const WordTabs({super.key, required this.options, required this.selected, required this.onSelected, this.padding = Space.screen});
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: padding,
    child: Row(
      children: [
        for (final (key, label) in options)
          Semantics(
            selected: key == selected,
            inMutuallyExclusiveGroup: true,
            button: true,
            child: InkWell(
              onTap: () => onSelected(key),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: minTouch, minWidth: minTouch),
                child: Padding(
                  padding: const EdgeInsets.only(right: Space.lg),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: ui(16, weight: key == selected ? FontWeight.w700 : FontWeight.w500,
                            color: key == selected ? AppColors.ink : AppColors.inkMuted),
                      ),
                      const SizedBox(height: 6),
                      AnimatedContainer(
                        duration: Motion.of(context, Motion.fast),
                        height: 1.5,
                        width: key == selected ? 24 : 0,
                        color: Couture.brass,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The day of the month as a large Bodoni numeral, for the cutting table.
/// Decorative: the date is also given in text elsewhere on the screen.
class DateNumeral extends StatelessWidget {
  const DateNumeral(this.date, {super.key, required this.month, this.alignment = const Alignment(-1.25, 0.15)});
  final DateTime date;
  final String month;
  final Alignment alignment;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, c) => Align(
        alignment: alignment,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${date.day}', style: display(c.maxWidth * 0.62, color: Couture.bone.withValues(alpha: 0.9), height: 0.82, highContrast: true)),
            Padding(
              padding: EdgeInsets.only(left: c.maxWidth * 0.12),
              child: Text(month, style: display(c.maxWidth * 0.09, italic: true, color: Couture.brass, highContrast: true)),
            ),
          ],
        ),
      ),
    ),
  );
}
