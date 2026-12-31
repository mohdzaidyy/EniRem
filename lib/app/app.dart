import 'package:flutter/material.dart';

import '../modules/auth/auth.dart';
import '../ui/auth/login_screen.dart';
import '../ui/preview/component_preview_screen.dart';
import '../ui/shared/shared.dart';
import 'theme.dart';

/// Root widget for EniRem.
class BoutiqueApp extends StatefulWidget {
  const BoutiqueApp({this.authRepository, super.key});

  /// Injectable for widget tests; defaults to [FirebaseAuthRepository].
  final AuthRepository? authRepository;

  @override
  State<BoutiqueApp> createState() => _BoutiqueAppState();
}

class _BoutiqueAppState extends State<BoutiqueApp> {
  late final AuthRepository _authRepository =
      widget.authRepository ?? FirebaseAuthRepository();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EniRem',
      debugShowCheckedModeBanner: false,
      theme: buildEniRemTheme(),
      home: StreamBuilder<AuthUser?>(
        stream: _authRepository.authStateChanges,
        initialData: _authRepository.currentUser,
        builder: (BuildContext context, AsyncSnapshot<AuthUser?> snapshot) {
          final AuthUser? user = snapshot.data;
          if (user == null) {
            return LoginScreen(authRepository: _authRepository);
          }
          return _AuthenticatedShell(
            user: user,
            onSignOut: _authRepository.signOut,
          );
        },
      ),
    );
  }
}

class _AuthenticatedShell extends StatefulWidget {
  const _AuthenticatedShell({
    required this.user,
    required this.onSignOut,
  });

  final AuthUser user;
  final Future<void> Function() onSignOut;

  @override
  State<_AuthenticatedShell> createState() => _AuthenticatedShellState();
}

class _AuthenticatedShellState extends State<_AuthenticatedShell> {
  EniRemTab _selectedTab = EniRemTab.home;
  bool _signingOut = false;

  Future<void> _handleSignOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    await widget.onSignOut();
    if (mounted) {
      setState(() => _signingOut = false);
    }
  }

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
      EniRemTab.more => _MoreTab(
          user: widget.user,
          signingOut: _signingOut,
          onSignOut: _handleSignOut,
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

class _MoreTab extends StatelessWidget {
  const _MoreTab({
    required this.user,
    required this.signingOut,
    required this.onSignOut,
  });

  final AuthUser user;
  final bool signingOut;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(EniRemSpacing.screenPadding),
      children: <Widget>[
        const Text('More', style: EniRemTypography.screenTitle),
        const SizedBox(height: EniRemSpacing.md),
        EniRemCard(
          padding: const EdgeInsets.all(EniRemSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const EniRemStatusChip(
                label: 'Signed in',
                tone: EniRemStatusTone.success,
              ),
              const SizedBox(height: EniRemSpacing.md),
              Text(
                user.displayName?.trim().isNotEmpty == true
                    ? user.displayName!
                    : 'EniRem Owner',
                style: EniRemTypography.sectionTitle,
              ),
              const SizedBox(height: EniRemSpacing.xs),
              Text(user.email, style: EniRemTypography.secondary),
              const SizedBox(height: EniRemSpacing.lg),
              EniRemSecondaryButton(
                label: signingOut ? 'Signing out...' : 'Sign out',
                icon: Icons.logout_rounded,
                onPressed: signingOut ? null : onSignOut,
              ),
            ],
          ),
        ),
        const SizedBox(height: EniRemSpacing.md),
        const EniRemEmptyState(
          icon: Icons.settings_outlined,
          title: 'Settings & tools',
          message: 'To buy, history, garments, and reminders arrive in T12 to T20.',
        ),
      ],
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
