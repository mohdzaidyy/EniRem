import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Main navigation tabs per 05-ui-design.md.
enum EniRemTab { home, customers, calendar, more }

/// Centers content up to 640dp on tablet screens while staying full-width on phones.
class EniRemContentWidth extends StatelessWidget {
  const EniRemContentWidth({
    required this.child,
    this.shrinkHeight = false,
    super.key,
  });

  final Widget child;
  final bool shrinkHeight;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      heightFactor: shrinkHeight ? 1 : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: EniRemSpacing.maxContentWidth,
        ),
        child: child,
      ),
    );
  }
}

/// App navigation shell with Home, Customers, Calendar, More bottom nav
/// and a floating "New order" button shown on Home.
class EniRemShell extends StatelessWidget {
  const EniRemShell({
    required this.selectedTab,
    required this.onTabSelected,
    required this.body,
    this.onNewOrder,
    super.key,
  });

  final EniRemTab selectedTab;
  final ValueChanged<EniRemTab> onTabSelected;
  final Widget body;
  final VoidCallback? onNewOrder;

  static const List<(EniRemTab tab, String label, IconData icon, IconData activeIcon)>
      _destinations =
      <(EniRemTab, String, IconData, IconData)>[
    (EniRemTab.home, 'Home', Icons.home_outlined, Icons.home_rounded),
    (
      EniRemTab.customers,
      'Customers',
      Icons.people_outline_rounded,
      Icons.people_rounded,
    ),
    (
      EniRemTab.calendar,
      'Calendar',
      Icons.calendar_today_outlined,
      Icons.calendar_today_rounded,
    ),
    (EniRemTab.more, 'More', Icons.more_horiz_rounded, Icons.more_horiz_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final Duration duration = EniRemMotion.resolve(context, EniRemMotion.fast);

    return Scaffold(
      backgroundColor: EniRemColors.bg,
      body: SafeArea(
        bottom: false,
        child: EniRemContentWidth(child: body),
      ),
      floatingActionButton: selectedTab == EniRemTab.home && onNewOrder != null
          ? FloatingActionButton.extended(
              onPressed: onNewOrder,
              backgroundColor: EniRemColors.primary,
              foregroundColor: Colors.white,
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: EniRemRadii.pillBorder,
              ),
              icon: const Icon(Icons.add_rounded, size: 22),
              label: Text(
                'New order',
                style: EniRemTypography.secondaryStrong.copyWith(
                  color: Colors.white,
                ),
              ),
            )
          : null,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: EniRemColors.surface,
          border: Border(top: BorderSide(color: EniRemColors.line)),
        ),
        child: SafeArea(
          top: false,
          child: EniRemContentWidth(
            shrinkHeight: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: EniRemSpacing.sm,
                vertical: 6,
              ),
              child: Row(
                children: _destinations.map(
                  ((EniRemTab tab, String label, IconData icon, IconData activeIcon) item) {
                    final bool active = item.$1 == selectedTab;
                    return Expanded(
                      child: Semantics(
                        selected: active,
                        button: true,
                        label: item.$2,
                        child: InkWell(
                          onTap: () => onTabSelected(item.$1),
                          borderRadius: EniRemRadii.pillBorder,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: EniRemSpacing.minTouchTarget,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                AnimatedContainer(
                                  duration: duration,
                                  curve: EniRemMotion.curve,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? EniRemColors.primarySoft
                                        : Colors.transparent,
                                    borderRadius: EniRemRadii.pillBorder,
                                  ),
                                  child: Icon(
                                    active ? item.$4 : item.$3,
                                    size: 22,
                                    color: active
                                        ? EniRemColors.primary
                                        : EniRemColors.inkMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.$2,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: EniRemTypography.chip.copyWith(
                                    fontWeight: active
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: active
                                        ? EniRemColors.primary
                                        : EniRemColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ).toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
