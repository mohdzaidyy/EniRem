import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Pill segmented control inspired by reference 02.
class EniRemSegmentedControl<T> extends StatelessWidget {
  const EniRemSegmentedControl({
    required this.segments,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final List<(T value, String label)> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final Duration duration = EniRemMotion.resolve(context, EniRemMotion.normal);

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: EniRemColors.neutralBg,
        borderRadius: EniRemRadii.pillBorder,
        border: Border.all(color: EniRemColors.line),
      ),
      child: Row(
        children: segments.map(((T value, String label) item) {
          final bool isSelected = item.$1 == selected;
          return Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onChanged(item.$1),
                borderRadius: EniRemRadii.pillBorder,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: EniRemSpacing.minTouchTarget - 8,
                  ),
                  child: AnimatedContainer(
                    duration: duration,
                    curve: EniRemMotion.curve,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                      horizontal: EniRemSpacing.sm,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? EniRemColors.surface
                          : Colors.transparent,
                      borderRadius: EniRemRadii.pillBorder,
                      boxShadow: isSelected ? kEniRemCardShadow : null,
                    ),
                    child: Text(
                      item.$2,
                      textAlign: TextAlign.center,
                      style: EniRemTypography.secondaryStrong.copyWith(
                        color: isSelected
                            ? EniRemColors.primary
                            : EniRemColors.inkMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Underline tab strip inspired by reference 01.
class EniRemUnderlineTabs extends StatelessWidget {
  const EniRemUnderlineTabs({
    required this.tabs,
    required this.selectedIndex,
    required this.onChanged,
    super.key,
  });

  final List<String> tabs;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final Duration duration = EniRemMotion.resolve(context, EniRemMotion.normal);

    return Container(
      decoration: BoxDecoration(
        color: EniRemColors.surface,
        borderRadius: EniRemRadii.cardBorder,
        border: Border.all(color: EniRemColors.line),
        boxShadow: kEniRemCardShadow,
      ),
      padding: const EdgeInsets.symmetric(horizontal: EniRemSpacing.sm),
      child: Row(
        children: List<Widget>.generate(tabs.length, (int index) {
          final bool active = index == selectedIndex;
          return Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onChanged(index),
                borderRadius: BorderRadius.circular(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: EniRemSpacing.minTouchTarget,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 12,
                        ),
                        child: Text(
                          tabs[index],
                          textAlign: TextAlign.center,
                          style: EniRemTypography.secondaryStrong.copyWith(
                            color: active
                                ? EniRemColors.primary
                                : EniRemColors.inkMuted,
                          ),
                        ),
                      ),
                      AnimatedContainer(
                        duration: duration,
                        curve: EniRemMotion.curve,
                        height: 3,
                        width: active ? 44 : 0,
                        decoration: BoxDecoration(
                          color: EniRemColors.primary,
                          borderRadius: EniRemRadii.pillBorder,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Toggle row styled in warm amber / muted neutral inspired by reference 01.
class EniRemToggleRow extends StatelessWidget {
  const EniRemToggleRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    super.key,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: EniRemRadii.inputBorder,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: EniRemSpacing.minTouchTarget,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: EniRemTypography.bodyStrong),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: EniRemTypography.secondary),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: EniRemSpacing.md),
              Switch(
                value: value,
                onChanged: onChanged,
                activeThumbColor: Colors.white,
                activeTrackColor: EniRemColors.primary,
                inactiveThumbColor: EniRemColors.surface,
                inactiveTrackColor: EniRemColors.line,
                trackOutlineColor: WidgetStateProperty.resolveWith<Color>(
                  (Set<WidgetState> states) =>
                      states.contains(WidgetState.selected)
                          ? EniRemColors.primary
                          : EniRemColors.control,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
