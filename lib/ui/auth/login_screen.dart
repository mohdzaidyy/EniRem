import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/auth/auth.dart';
import '../shared/shared.dart';

/// Spacious Google Sign-In screen inspired by references 03 and 04.
/// Consumes [AuthRepository] only; never touches Firebase directly.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    required this.authRepository,
    this.onSignedIn,
    this.initialErrorMessage,
    this.initialRefusedEmail,
    super.key,
  });

  final AuthRepository authRepository;
  final ValueChanged<AuthUser>? onSignedIn;
  final String? initialErrorMessage;
  final String? initialRefusedEmail;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isSigningIn = false;
  String? _refusedEmail;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _refusedEmail = widget.initialRefusedEmail;
    _errorMessage = widget.initialErrorMessage;
  }

  Future<void> _handleSignIn() async {
    if (_isSigningIn) return;
    setState(() {
      _isSigningIn = true;
      _refusedEmail = null;
      _errorMessage = null;
    });

    final AuthResult result = await widget.authRepository.signIn();
    if (!mounted) return;

    switch (result) {
      case AuthSignedIn(:final AuthUser user):
        setState(() => _isSigningIn = false);
        widget.onSignedIn?.call(user);
      case AuthCancelled():
        setState(() => _isSigningIn = false);
      case AuthUnauthorized(:final String email):
        setState(() {
          _isSigningIn = false;
          _refusedEmail = email;
        });
      case AuthFailure(:final String message):
        setState(() {
          _isSigningIn = false;
          _errorMessage = message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasRefusal = _refusedEmail != null;
    final bool hasError = _errorMessage != null;

    return Scaffold(
      backgroundColor: EniRemColors.bg,
      body: Stack(
        children: <Widget>[
          // Soft decorative apricot glow positioned behind status/nav edges, away from small text.
          Positioned(
            top: -80,
            right: -70,
            child: IgnorePointer(
              child: Container(
                width: 260,
                height: 260,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      EniRemColors.apricot,
                      Color(0x00F6B275),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            left: -80,
            child: IgnorePointer(
              child: Container(
                width: 240,
                height: 240,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      EniRemColors.apricotSoft,
                      Color(0x00FCE6D0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: EniRemContentWidth(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: EniRemSpacing.lg,
                      vertical: EniRemSpacing.lg,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight - EniRemSpacing.lg * 2,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                color: EniRemColors.ink,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: kEniRemCardShadow,
                              ),
                              child: const Icon(
                                Icons.content_cut_rounded,
                                color: EniRemColors.apricot,
                                size: 32,
                              ),
                            ),
                          ),
                          const SizedBox(height: EniRemSpacing.lg),
                          Text(
                            'EniRem',
                            style: EniRemTypography.screenTitle.copyWith(
                              fontSize: 32,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: EniRemSpacing.sm),
                          const Text(
                            'Sign in to manage orders, measurements, and deliveries.',
                            style: EniRemTypography.body,
                          ),
                          const SizedBox(height: EniRemSpacing.xl),
                          if (hasRefusal) ...<Widget>[
                            _RefusalCard(email: _refusedEmail!),
                            const SizedBox(height: EniRemSpacing.md),
                          ] else if (hasError) ...<Widget>[
                            EniRemToastBanner(
                              message: 'Could not sign in',
                              subtitle: _errorMessage,
                              isError: true,
                              onDismiss: () =>
                                  setState(() => _errorMessage = null),
                            ),
                            const SizedBox(height: EniRemSpacing.md),
                          ],
                          EniRemCard(
                            padding: const EdgeInsets.all(EniRemSpacing.lg),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                const Text(
                                  'Owner access only',
                                  style: EniRemTypography.sectionTitle,
                                ),
                                const SizedBox(height: EniRemSpacing.xs),
                                const Text(
                                  'Use one of the two approved Google accounts for EniRem. You will stay signed in on this phone.',
                                  style: EniRemTypography.secondary,
                                ),
                                const SizedBox(height: EniRemSpacing.lg),
                                EniRemPrimaryButton(
                                  label: hasRefusal
                                      ? 'Try another Google account'
                                      : 'Continue with Google',
                                  icon: Icons.login_rounded,
                                  isLoading: _isSigningIn,
                                  onPressed: _handleSignIn,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: EniRemSpacing.md),
                          const Text(
                            'Works offline once signed in and syncs automatically when back online.',
                            textAlign: TextAlign.center,
                            style: EniRemTypography.secondary,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RefusalCard extends StatelessWidget {
  const _RefusalCard({required this.email});

  final String email;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(EniRemSpacing.md),
        decoration: BoxDecoration(
          color: EniRemColors.dangerBg,
          borderRadius: EniRemRadii.cardBorder,
          border: Border.all(color: EniRemColors.danger, width: 1.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: EniRemColors.danger,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.block_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Account not allowed',
                    style: EniRemTypography.bodyStrong.copyWith(
                      color: EniRemColors.danger,
                    ),
                  ),
                  const SizedBox(height: EniRemSpacing.xs),
                  Text(
                    '$email does not have access to EniRem. Please sign in with one of the two owner Google accounts.',
                    style: EniRemTypography.secondary.copyWith(
                      color: EniRemColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
