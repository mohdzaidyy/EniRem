import 'dart:math' as math;

import 'package:enirem/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _channelLuminance(double component) {
  return component <= 0.03928
      ? component / 12.92
      : math.pow((component + 0.055) / 1.055, 2.4).toDouble();
}

double _relativeLuminance(Color color) {
  final double r = _channelLuminance(color.r);
  final double g = _channelLuminance(color.g);
  final double b = _channelLuminance(color.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrastRatio(Color a, Color b) {
  final double l1 = _relativeLuminance(a);
  final double l2 = _relativeLuminance(b);
  final double lighter = math.max(l1, l2);
  final double darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('EniRem color contrast (WCAG AA >= 4.5:1)', () {
    final List<(String, Color, Color)> pairs = <(String, Color, Color)>[
      ('ink on bg', EniRemColors.ink, EniRemColors.bg),
      ('ink on surface', EniRemColors.ink, EniRemColors.surface),
      ('inkMuted on bg', EniRemColors.inkMuted, EniRemColors.bg),
      ('inkMuted on surface', EniRemColors.inkMuted, EniRemColors.surface),
      ('white on primary', Colors.white, EniRemColors.primary),
      ('primary on surface', EniRemColors.primary, EniRemColors.surface),
      ('primary on bg', EniRemColors.primary, EniRemColors.bg),
      ('primary on primarySoft', EniRemColors.primary, EniRemColors.primarySoft),
      ('success on surface', EniRemColors.success, EniRemColors.surface),
      ('success on successBg', EniRemColors.success, EniRemColors.successBg),
      ('warning on surface', EniRemColors.warning, EniRemColors.surface),
      ('warning on warningBg', EniRemColors.warning, EniRemColors.warningBg),
      ('danger on surface', EniRemColors.danger, EniRemColors.surface),
      ('danger on dangerBg', EniRemColors.danger, EniRemColors.dangerBg),
      ('onDark on ink', EniRemColors.onDark, EniRemColors.ink),
      ('onDarkMuted on ink', EniRemColors.onDarkMuted, EniRemColors.ink),
      ('ink on apricot', EniRemColors.ink, EniRemColors.apricot),
    ];

    for (final (String name, Color fg, Color bg) in pairs) {
      test('$name meets 4.5:1', () {
        final double ratio = _contrastRatio(fg, bg);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '$name contrast was ${ratio.toStringAsFixed(2)}:1',
        );
      });
    }
  });

  group('EniRem typography rules', () {
    test('no type token is smaller than 14 and font is Inter', () {
      const List<TextStyle> styles = <TextStyle>[
        EniRemTypography.screenTitle,
        EniRemTypography.sectionTitle,
        EniRemTypography.body,
        EniRemTypography.bodyStrong,
        EniRemTypography.secondary,
        EniRemTypography.secondaryStrong,
        EniRemTypography.label,
        EniRemTypography.chip,
        EniRemTypography.money,
        EniRemTypography.measurement,
      ];

      for (final TextStyle style in styles) {
        expect(style.fontFamily, 'Inter');
        expect(style.fontSize, greaterThanOrEqualTo(14));
      }
    });

    test('money and measurement styles use tabular figures', () {
      expect(
        EniRemTypography.money.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      expect(
        EniRemTypography.measurement.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    });
  });

  test('theme is light-only with EniRem background', () {
    final ThemeData theme = buildEniRemTheme();
    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, EniRemColors.bg);
    expect(theme.colorScheme.primary, EniRemColors.primary);
  });

  testWidgets('motion respects reduced motion setting', (
    WidgetTester tester,
  ) async {
    late Duration resolved;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Builder(
          builder: (BuildContext context) {
            resolved = EniRemMotion.resolve(context, EniRemMotion.normal);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(resolved, Duration.zero);
  });
}
