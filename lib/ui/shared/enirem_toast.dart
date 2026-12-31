import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Inline or floating toast card showing a check circle and message (ref 01).
class EniRemToastBanner extends StatelessWidget {
  const EniRemToastBanner({
    required this.message,
    this.subtitle,
    this.isError = false,
    this.onDismiss,
    super.key,
  });

  final String message;
  final String? subtitle;
  final bool isError;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final Color iconBg =
        isError ? EniRemColors.dangerBg : EniRemColors.successBg;
    final Color iconFg = isError ? EniRemColors.danger : EniRemColors.success;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: EniRemSpacing.md,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: EniRemColors.surface,
        borderRadius: EniRemRadii.cardBorder,
        border: Border.all(
          color: isError ? EniRemColors.danger : EniRemColors.line,
        ),
        boxShadow: kEniRemCardShadow,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(
              isError ? Icons.error_outline_rounded : Icons.check_rounded,
              color: iconFg,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(message, style: EniRemTypography.bodyStrong),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: EniRemTypography.secondary),
                ],
              ],
            ),
          ),
          if (onDismiss != null)
            IconButton(
              tooltip: 'Dismiss',
              onPressed: onDismiss,
              icon: const Icon(
                Icons.close_rounded,
                color: EniRemColors.inkMuted,
              ),
            ),
        ],
      ),
    );
  }
}

/// Shows an EniRem toast notification via ScaffoldMessenger.
void showEniRemToast(
  BuildContext context, {
  required String message,
  String? subtitle,
  bool isError = false,
  Duration duration = const Duration(seconds: 3),
}) {
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      duration: duration,
      elevation: 0,
      backgroundColor: Colors.transparent,
      padding: EdgeInsets.zero,
      margin: const EdgeInsets.all(EniRemSpacing.md),
      content: EniRemToastBanner(
        message: message,
        subtitle: subtitle,
        isError: isError,
        onDismiss: messenger.hideCurrentSnackBar,
      ),
    ),
  );
}
