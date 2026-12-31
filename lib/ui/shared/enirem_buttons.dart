import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Primary amber pill button (minimum height 52, white text).
class EniRemPrimaryButton extends StatelessWidget {
  const EniRemPrimaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.isLoading = false,
    this.expand = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool isLoading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !isLoading;

    final Widget child = isLoading
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          )
        : Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 20, color: Colors.white),
                const SizedBox(width: EniRemSpacing.sm),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: EniRemTypography.bodyStrong.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
              if (trailingIcon != null) ...<Widget>[
                const SizedBox(width: EniRemSpacing.sm),
                Icon(trailingIcon, size: 20, color: Colors.white),
              ],
            ],
          );

    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: EniRemSpacing.buttonHeight,
        minWidth: expand ? double.infinity : EniRemSpacing.minTouchTarget,
      ),
      child: FilledButton(
        onPressed: enabled ? onPressed : null,
        style: FilledButton.styleFrom(
          backgroundColor: EniRemColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: EniRemColors.line,
          disabledForegroundColor: EniRemColors.inkMuted,
          padding: const EdgeInsets.symmetric(
            horizontal: EniRemSpacing.lg,
            vertical: 12,
          ),
          shape: RoundedRectangleBorder(borderRadius: EniRemRadii.pillBorder),
          elevation: 0,
        ),
        child: child,
      ),
    );
  }
}

/// Secondary surface pill button with `control` border (minimum height 52).
class EniRemSecondaryButton extends StatelessWidget {
  const EniRemSecondaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: EniRemSpacing.buttonHeight,
        minWidth: expand ? double.infinity : EniRemSpacing.minTouchTarget,
      ),
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: EniRemColors.surface,
          foregroundColor: EniRemColors.ink,
          disabledForegroundColor: EniRemColors.inkMuted,
          side: BorderSide(
            color: onPressed == null ? EniRemColors.line : EniRemColors.control,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: EniRemSpacing.lg,
            vertical: 12,
          ),
          shape: RoundedRectangleBorder(borderRadius: EniRemRadii.pillBorder),
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 20),
              const SizedBox(width: EniRemSpacing.sm),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: EniRemTypography.bodyStrong.copyWith(
                  color: onPressed == null
                      ? EniRemColors.inkMuted
                      : EniRemColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// High-contrast dark pill CTA inspired by reference 03.
class EniRemDarkPillButton extends StatelessWidget {
  const EniRemDarkPillButton({
    required this.label,
    required this.onPressed,
    this.trailingIcon,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: EniRemSpacing.minTouchTarget,
        minWidth: EniRemSpacing.minTouchTarget,
      ),
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: EniRemColors.ink,
          foregroundColor: EniRemColors.onDark,
          padding: const EdgeInsets.symmetric(
            horizontal: EniRemSpacing.lg,
            vertical: 12,
          ),
          shape: RoundedRectangleBorder(borderRadius: EniRemRadii.pillBorder),
          elevation: 0,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Flexible(
              child: Text(
                label,
                style: EniRemTypography.secondaryStrong.copyWith(
                  color: EniRemColors.onDark,
                ),
              ),
            ),
            if (trailingIcon != null) ...<Widget>[
              const SizedBox(width: EniRemSpacing.sm),
              Icon(trailingIcon, size: 18, color: EniRemColors.onDark),
            ],
          ],
        ),
      ),
    );
  }
}
