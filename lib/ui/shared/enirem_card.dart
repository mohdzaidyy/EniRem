import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'enirem_chip.dart';

/// Standard rounded surface card with `line` border and a single soft shadow.
class EniRemCard extends StatelessWidget {
  const EniRemCard({
    required this.child,
    this.padding = const EdgeInsets.all(EniRemSpacing.md),
    this.onTap,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget content = Padding(padding: padding, child: child);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: EniRemColors.surface,
        borderRadius: EniRemRadii.cardBorder,
        border: Border.all(color: EniRemColors.line),
        boxShadow: kEniRemCardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: EniRemRadii.cardBorder,
        clipBehavior: Clip.antiAlias,
        child: onTap != null
            ? InkWell(
                onTap: onTap,
                borderRadius: EniRemRadii.cardBorder,
                child: content,
              )
            : content,
      ),
    );
  }
}

/// High-contrast dark ink highlight card inspired by reference 03.
class EniRemDarkCard extends StatelessWidget {
  const EniRemDarkCard({
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
    super.key,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Widget content = Padding(
      padding: const EdgeInsets.all(EniRemSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: EniRemTypography.sectionTitle.copyWith(
                    color: EniRemColors.onDark,
                  ),
                ),
                const SizedBox(height: EniRemSpacing.xs),
                Text(
                  subtitle,
                  style: EniRemTypography.secondary.copyWith(
                    color: EniRemColors.onDarkMuted,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: EniRemSpacing.md),
            trailing!,
          ],
        ],
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: EniRemColors.ink,
        borderRadius: EniRemRadii.cardBorder,
        boxShadow: kEniRemCardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: EniRemRadii.cardBorder,
        clipBehavior: Clip.antiAlias,
        child: onTap != null
            ? InkWell(
                onTap: onTap,
                borderRadius: EniRemRadii.cardBorder,
                child: content,
              )
            : content,
      ),
    );
  }
}

/// Order summary card showing customer name, garment, date, status chip, and balance.
class EniRemOrderCard extends StatelessWidget {
  const EniRemOrderCard({
    required this.customerName,
    required this.garmentSummary,
    required this.dueDateLabel,
    required this.statusLabel,
    required this.statusTone,
    required this.balanceLabel,
    this.balanceCaption = 'Balance',
    this.isBalanceOverdue = false,
    this.onTap,
    super.key,
  });

  final String customerName;
  final String garmentSummary;
  final String dueDateLabel;
  final String statusLabel;
  final EniRemStatusTone statusTone;
  final String balanceLabel;
  final String balanceCaption;
  final bool isBalanceOverdue;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return EniRemCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(customerName, style: EniRemTypography.bodyStrong),
                    const SizedBox(height: EniRemSpacing.xs),
                    Text(garmentSummary, style: EniRemTypography.secondary),
                  ],
                ),
              ),
              const SizedBox(width: EniRemSpacing.sm),
              Flexible(
                child: EniRemStatusChip(label: statusLabel, tone: statusTone),
              ),
            ],
          ),
          const SizedBox(height: EniRemSpacing.md),
          const Divider(),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final Widget dateWidget = Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.event_outlined,
                    size: 18,
                    color: EniRemColors.inkMuted,
                  ),
                  const SizedBox(width: 6),
                  Text(dueDateLabel, style: EniRemTypography.secondaryStrong),
                ],
              );
              final Widget balanceWidget = Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  Text('$balanceCaption ', style: EniRemTypography.secondary),
                  Text(
                    balanceLabel,
                    style: EniRemTypography.money.copyWith(
                      color: isBalanceOverdue
                          ? EniRemColors.danger
                          : EniRemColors.ink,
                    ),
                  ),
                ],
              );
              final double scale = MediaQuery.textScalerOf(context).scale(1);
              if (scale > 1.35 || constraints.maxWidth < 260) {
                return Wrap(
                  spacing: EniRemSpacing.md,
                  runSpacing: EniRemSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[dateWidget, balanceWidget],
                );
              }
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[dateWidget, balanceWidget],
              );
            },
          ),
        ],
      ),
    );
  }
}
