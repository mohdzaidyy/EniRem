import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Visual tone for status chips. Always paired with dot + text label.
enum EniRemStatusTone { neutral, primary, success, warning, danger }

/// Status chip displaying a colored dot and a word (color never carries meaning alone).
class EniRemStatusChip extends StatelessWidget {
  const EniRemStatusChip({
    required this.label,
    required this.tone,
    super.key,
  });

  final String label;
  final EniRemStatusTone tone;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, Color dot) = switch (tone) {
      EniRemStatusTone.neutral => (
          EniRemColors.neutralBg,
          EniRemColors.ink,
          EniRemColors.inkMuted,
        ),
      EniRemStatusTone.primary => (
          EniRemColors.primarySoft,
          EniRemColors.primary,
          EniRemColors.primary,
        ),
      EniRemStatusTone.success => (
          EniRemColors.successBg,
          EniRemColors.success,
          EniRemColors.success,
        ),
      EniRemStatusTone.warning => (
          EniRemColors.warningBg,
          EniRemColors.warning,
          EniRemColors.warning,
        ),
      EniRemStatusTone.danger => (
          EniRemColors.dangerBg,
          EniRemColors.danger,
          EniRemColors.danger,
        ),
    };

    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: EniRemRadii.pillBorder,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: EniRemTypography.chip.copyWith(color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rounded filter pill chip with a 48dp minimum touch target.
class EniRemFilterChip extends StatelessWidget {
  const EniRemFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Duration duration = EniRemMotion.resolve(context, EniRemMotion.fast);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: EniRemRadii.pillBorder,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: EniRemSpacing.minTouchTarget,
            minWidth: EniRemSpacing.minTouchTarget,
          ),
          child: Center(
            widthFactor: 1,
            child: AnimatedContainer(
              duration: duration,
              curve: EniRemMotion.curve,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: selected ? EniRemColors.primary : EniRemColors.surface,
                borderRadius: EniRemRadii.pillBorder,
                border: Border.all(
                  color: selected
                      ? EniRemColors.primary
                      : EniRemColors.control,
                ),
              ),
              child: Text(
                label,
                style: EniRemTypography.secondaryStrong.copyWith(
                  color: selected ? Colors.white : EniRemColors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
