import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'enirem_buttons.dart';

/// Empty state with soft apricot decorative circle (never behind small text).
class EniRemEmptyState extends StatelessWidget {
  const EniRemEmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: EniRemSpacing.lg,
        vertical: EniRemSpacing.xl,
      ),
      decoration: BoxDecoration(
        color: EniRemColors.surface,
        borderRadius: EniRemRadii.cardBorder,
        border: Border.all(color: EniRemColors.line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: <Color>[
                  EniRemColors.apricot,
                  EniRemColors.apricotSoft,
                ],
              ),
            ),
            child: Icon(icon, size: 34, color: EniRemColors.ink),
          ),
          const SizedBox(height: EniRemSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: EniRemTypography.sectionTitle,
          ),
          const SizedBox(height: EniRemSpacing.sm),
          Text(
            message,
            textAlign: TextAlign.center,
            style: EniRemTypography.secondary,
          ),
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(height: EniRemSpacing.lg),
            EniRemPrimaryButton(
              label: actionLabel!,
              onPressed: onAction,
              expand: false,
            ),
          ],
        ],
      ),
    );
  }
}
