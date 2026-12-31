import 'package:flutter/material.dart';

import '../ui/preview/component_preview_screen.dart';
import '../ui/shared/shared.dart';
import 'theme.dart';

/// Root widget for EniRem.
class BoutiqueApp extends StatelessWidget {
  const BoutiqueApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EniRem',
      debugShowCheckedModeBanner: false,
      theme: buildEniRemTheme(),
      home: const _PreviewShell(),
    );
  }
}

class _PreviewShell extends StatefulWidget {
  const _PreviewShell();

  @override
  State<_PreviewShell> createState() => _PreviewShellState();
}

class _PreviewShellState extends State<_PreviewShell> {
  EniRemTab _selectedTab = EniRemTab.home;

  @override
  Widget build(BuildContext context) {
    final Widget body = switch (_selectedTab) {
      EniRemTab.home => const ComponentPreviewScreen(),
      EniRemTab.customers => const _PlaceholderTab(
          icon: Icons.people_outline_rounded,
          title: 'Customers',
          message: 'Customer directory and profiles arrive in T06.',
        ),
      EniRemTab.calendar => const _PlaceholderTab(
          icon: Icons.calendar_today_outlined,
          title: 'Calendar',
          message: 'Daily load, holidays, and reserved days arrive in T16.',
        ),
      EniRemTab.more => const _PlaceholderTab(
          icon: Icons.settings_outlined,
          title: 'More',
          message: 'To buy, history, and settings arrive in T12 to T20.',
        ),
    };

    return EniRemShell(
      selectedTab: _selectedTab,
      onTabSelected: (EniRemTab tab) => setState(() => _selectedTab = tab),
      onNewOrder: () => showEniRemToast(
        context,
        message: 'New order flow arrives in T13',
      ),
      body: body,
    );
  }
}

class _PlaceholderTab extends StatelessWidget {
  const _PlaceholderTab({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(EniRemSpacing.screenPadding),
      child: Center(
        child: EniRemEmptyState(
          icon: icon,
          title: title,
          message: message,
        ),
      ),
    );
  }
}
