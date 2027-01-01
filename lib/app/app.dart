import 'dart:async';

import 'package:flutter/material.dart';

import '../modules/auth/auth.dart';
import '../modules/billing/billing.dart';
import '../modules/customers/customers.dart';
import '../modules/notifications/notifications.dart';
import '../modules/orders/orders.dart';
import '../modules/photos/photos.dart';
import '../modules/scheduling/scheduling.dart';
import '../ui/auth/login_screen.dart';
import '../ui/backup/backup_screen.dart';
import '../ui/customers/customers_ui.dart';
import '../ui/measurements/measurements_ui.dart';
import '../ui/notifications/notifications_ui.dart';
import '../ui/orders/orders_ui.dart';
import '../ui/photos/photos_ui.dart';
import '../ui/scheduling/scheduling_ui.dart';
import '../ui/shared/shared.dart';
import 'theme.dart';

/// Root widget for EniRem.
class BoutiqueApp extends StatefulWidget {
  const BoutiqueApp({
    this.authRepository,
    this.customersRepository,
    this.measurementsRepository,
    this.ordersRepository,
    this.schedulingRepository,
    this.billingRepository,
    this.templatesRepository,
    this.remindersRepository,
    this.photosRepository,
    this.photoPicker,
    super.key,
  });

  /// Injectable for widget tests; defaults to [FirebaseAuthRepository].
  final AuthRepository? authRepository;

  /// Injectable for widget tests; defaults to [FirestoreCustomersRepository].
  final CustomersRepository? customersRepository;

  /// Injectable for widget tests; defaults to [FirestoreMeasurementsRepository].
  final MeasurementsRepository? measurementsRepository;

  /// Injectable for widget tests; defaults to [FirestoreOrdersRepository].
  final OrdersRepository? ordersRepository;

  /// Injectable for widget tests; defaults to [FirestoreSchedulingRepository].
  final SchedulingRepository? schedulingRepository;

  /// Injectable for widget tests; defaults to [FirestoreBillingRepository].
  final BillingRepository? billingRepository;

  /// Injectable for widget tests; defaults to [FirestoreMessageTemplatesRepository].
  final MessageTemplatesRepository? templatesRepository;

  /// Injectable for widget tests; defaults to [BoutiqueRemindersRepository].
  final RemindersRepository? remindersRepository;

  /// Injectable for widget tests; defaults to [createDevicePhotosRepository].
  final PhotosRepository? photosRepository;

  /// Injectable for widget tests; defaults to [ImagePickerPhotoPicker].
  final PhotoPicker? photoPicker;

  @override
  State<BoutiqueApp> createState() => _BoutiqueAppState();
}

class _BoutiqueAppState extends State<BoutiqueApp> {
  late final AuthRepository _authRepository =
      widget.authRepository ?? FirebaseAuthRepository();
  CustomersRepository? _customersRepository;
  MeasurementsRepository? _measurementsRepository;
  OrdersRepository? _ordersRepository;
  SchedulingRepository? _schedulingRepository;
  BillingRepository? _billingRepository;
  MessageTemplatesRepository? _templatesRepository;
  RemindersRepository? _remindersRepository;
  FlutterLocalNotificationScheduler? _deviceNotificationScheduler;
  PhotosRepository? _photosRepository;
  bool _loadingPhotosRepo = false;

  CustomersRepository get _resolvedCustomersRepository =>
      _customersRepository ??=
          widget.customersRepository ?? FirestoreCustomersRepository();

  MeasurementsRepository get _resolvedMeasurementsRepository =>
      _measurementsRepository ??=
          widget.measurementsRepository ?? FirestoreMeasurementsRepository();

  OrdersRepository get _resolvedOrdersRepository =>
      _ordersRepository ??=
          widget.ordersRepository ?? FirestoreOrdersRepository();

  SchedulingRepository get _resolvedSchedulingRepository =>
      _schedulingRepository ??=
          widget.schedulingRepository ??
          FirestoreSchedulingRepository(
            ordersRepository: _resolvedOrdersRepository,
          );

  BillingRepository get _resolvedBillingRepository =>
      _billingRepository ??=
          widget.billingRepository ??
          FirestoreBillingRepository(
            ordersRepository: _resolvedOrdersRepository,
          );

  MessageTemplatesRepository get _resolvedTemplatesRepository =>
      _templatesRepository ??=
          widget.templatesRepository ?? FirestoreMessageTemplatesRepository();

  FlutterLocalNotificationScheduler get _resolvedNotificationScheduler =>
      _deviceNotificationScheduler ??= FlutterLocalNotificationScheduler();

  RemindersRepository get _resolvedRemindersRepository =>
      _remindersRepository ??=
          widget.remindersRepository ??
          BoutiqueRemindersRepository(
            ordersRepository: _resolvedOrdersRepository,
            schedulingRepository: _resolvedSchedulingRepository,
            scheduler: _resolvedNotificationScheduler,
          );

  @override
  void initState() {
    super.initState();
    _photosRepository = widget.photosRepository;
    if (_photosRepository == null) {
      _initDevicePhotosRepository();
    }
  }

  Future<void> _initDevicePhotosRepository() async {
    if (_loadingPhotosRepo) return;
    _loadingPhotosRepo = true;
    final PhotosRepository repo = await createDevicePhotosRepository(
      getAuthToken: _authRepository.getIdToken,
    );
    if (!mounted) return;
    setState(() => _photosRepository = repo);
  }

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
            customersRepository: _resolvedCustomersRepository,
            measurementsRepository: _resolvedMeasurementsRepository,
            ordersRepository: _resolvedOrdersRepository,
            schedulingRepository: _resolvedSchedulingRepository,
            billingRepository: _resolvedBillingRepository,
            templatesRepository: _resolvedTemplatesRepository,
            remindersRepository: _resolvedRemindersRepository,
            deviceNotificationScheduler: widget.remindersRepository == null
                ? _resolvedNotificationScheduler
                : null,
            photosRepository: _photosRepository,
            photoPicker: widget.photoPicker,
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
    required this.customersRepository,
    required this.measurementsRepository,
    required this.ordersRepository,
    required this.schedulingRepository,
    required this.billingRepository,
    required this.templatesRepository,
    required this.remindersRepository,
    required this.photosRepository,
    required this.onSignOut,
    this.deviceNotificationScheduler,
    this.photoPicker,
  });

  final AuthUser user;
  final CustomersRepository customersRepository;
  final MeasurementsRepository measurementsRepository;
  final OrdersRepository ordersRepository;
  final SchedulingRepository schedulingRepository;
  final BillingRepository billingRepository;
  final MessageTemplatesRepository templatesRepository;
  final RemindersRepository remindersRepository;
  final FlutterLocalNotificationScheduler? deviceNotificationScheduler;
  final PhotosRepository? photosRepository;
  final PhotoPicker? photoPicker;
  final Future<void> Function() onSignOut;

  @override
  State<_AuthenticatedShell> createState() => _AuthenticatedShellState();
}

class _AuthenticatedShellState extends State<_AuthenticatedShell> {
  EniRemTab _selectedTab = EniRemTab.home;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    unawaited(widget.remindersRepository.refreshReminders());
  }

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
      EniRemTab.home => HomeScreen(
          ordersRepository: widget.ordersRepository,
          customersRepository: widget.customersRepository,
          measurementsRepository: widget.measurementsRepository,
          schedulingRepository: widget.schedulingRepository,
          billingRepository: widget.billingRepository,
          templatesRepository: widget.templatesRepository,
          photosRepository: widget.photosRepository,
          photoPicker: widget.photoPicker,
          actorId: widget.user.email,
        ),
      EniRemTab.customers => CustomersListScreen(
          repository: widget.customersRepository,
          measurementsRepository: widget.measurementsRepository,
          ordersRepository: widget.ordersRepository,
          billingRepository: widget.billingRepository,
          schedulingRepository: widget.schedulingRepository,
          photosRepository: widget.photosRepository,
          photoPicker: widget.photoPicker,
          actorId: widget.user.email,
        ),
      EniRemTab.calendar => CalendarScreen(
          schedulingRepository: widget.schedulingRepository,
          ordersRepository: widget.ordersRepository,
          customersRepository: widget.customersRepository,
          measurementsRepository: widget.measurementsRepository,
          billingRepository: widget.billingRepository,
          templatesRepository: widget.templatesRepository,
          photosRepository: widget.photosRepository,
          photoPicker: widget.photoPicker,
          actorId: widget.user.email,
        ),
      EniRemTab.more => _MoreTab(
          user: widget.user,
          customersRepository: widget.customersRepository,
          measurementsRepository: widget.measurementsRepository,
          ordersRepository: widget.ordersRepository,
          schedulingRepository: widget.schedulingRepository,
          billingRepository: widget.billingRepository,
          templatesRepository: widget.templatesRepository,
          remindersRepository: widget.remindersRepository,
          deviceNotificationScheduler: widget.deviceNotificationScheduler,
          photosRepository: widget.photosRepository,
          photoPicker: widget.photoPicker,
          signingOut: _signingOut,
          onSignOut: _handleSignOut,
        ),
    };

    return EniRemShell(
      selectedTab: _selectedTab,
      onTabSelected: (EniRemTab tab) => setState(() => _selectedTab = tab),
      onNewOrder: () async {
        final OrderAggregate? saved = await Navigator.of(context)
            .push<OrderAggregate>(
              MaterialPageRoute<OrderAggregate>(
                builder: (BuildContext context) => NewOrderScreen(
                  ordersRepository: widget.ordersRepository,
                  customersRepository: widget.customersRepository,
                  measurementsRepository: widget.measurementsRepository,
                  schedulingRepository: widget.schedulingRepository,
                  photosRepository: widget.photosRepository,
                  photoPicker: widget.photoPicker,
                  actorId: widget.user.email,
                ),
              ),
            );
        if (!context.mounted || saved == null) return;
        showEniRemToast(
          context,
          message: 'Order saved',
          subtitle: '${saved.order.number} with ${saved.items.length} item(s).',
        );
      },
      body: body,
    );
  }
}

class _MoreTab extends StatelessWidget {
  const _MoreTab({
    required this.user,
    required this.customersRepository,
    required this.measurementsRepository,
    required this.ordersRepository,
    required this.schedulingRepository,
    required this.billingRepository,
    required this.templatesRepository,
    required this.remindersRepository,
    required this.photosRepository,
    required this.signingOut,
    required this.onSignOut,
    this.deviceNotificationScheduler,
    this.photoPicker,
  });

  final AuthUser user;
  final CustomersRepository customersRepository;
  final MeasurementsRepository measurementsRepository;
  final OrdersRepository ordersRepository;
  final SchedulingRepository schedulingRepository;
  final BillingRepository billingRepository;
  final MessageTemplatesRepository templatesRepository;
  final RemindersRepository remindersRepository;
  final FlutterLocalNotificationScheduler? deviceNotificationScheduler;
  final PhotosRepository? photosRepository;
  final PhotoPicker? photoPicker;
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
        EniRemCard(
          onTap: () {
            Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => ToBuyScreen(
                  ordersRepository: ordersRepository,
                  customersRepository: customersRepository,
                  actorId: user.email,
                ),
              ),
            );
          },
          child: const Row(
            children: <Widget>[
              Icon(Icons.shopping_bag_outlined, color: EniRemColors.primary),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('To buy', style: EniRemTypography.bodyStrong),
                    Text(
                      'Lace, lining, and trims for open orders',
                      style: EniRemTypography.secondary,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: EniRemColors.inkMuted),
            ],
          ),
        ),
        const SizedBox(height: EniRemSpacing.md),
        EniRemCard(
          onTap: () {
            Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => HistoryScreen(
                  ordersRepository: ordersRepository,
                  customersRepository: customersRepository,
                  measurementsRepository: measurementsRepository,
                  billingRepository: billingRepository,
                  templatesRepository: templatesRepository,
                  photosRepository: photosRepository,
                  photoPicker: photoPicker,
                  actorId: user.email,
                ),
              ),
            );
          },
          child: const Row(
            children: <Widget>[
              Icon(Icons.history_rounded, color: EniRemColors.primary),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('History', style: EniRemTypography.bodyStrong),
                    Text(
                      'Delivered and cancelled orders',
                      style: EniRemTypography.secondary,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: EniRemColors.inkMuted),
            ],
          ),
        ),
        const SizedBox(height: EniRemSpacing.md),
        EniRemCard(
          onTap: () {
            Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => GarmentsSettingsScreen(
                  ordersRepository: ordersRepository,
                  measurementsRepository: measurementsRepository,
                  actorId: user.email,
                ),
              ),
            );
          },
          child: const Row(
            children: <Widget>[
              Icon(Icons.checkroom_rounded, color: EniRemColors.primary),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Garments & prices',
                      style: EniRemTypography.bodyStrong,
                    ),
                    Text(
                      'Add, edit, or deactivate default prices',
                      style: EniRemTypography.secondary,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: EniRemColors.inkMuted),
            ],
          ),
        ),
        const SizedBox(height: EniRemSpacing.md),
        EniRemCard(
          onTap: () {
            Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => MeasurementTemplatesScreen(
                  repository: measurementsRepository,
                  actorId: user.email,
                ),
              ),
            );
          },
          child: const Row(
            children: <Widget>[
              Icon(Icons.straighten_rounded, color: EniRemColors.primary),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Measurement templates',
                      style: EniRemTypography.bodyStrong,
                    ),
                    Text(
                      'Edit Kameez, Bottom, or add Blouse & Lehenga',
                      style: EniRemTypography.secondary,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: EniRemColors.inkMuted),
            ],
          ),
        ),
        const SizedBox(height: EniRemSpacing.md),
        StreamBuilder<SchedulingSettings>(
          stream: schedulingRepository.watchSettings(),
          builder: (
            BuildContext context,
            AsyncSnapshot<SchedulingSettings> settingsSnap,
          ) {
            final SchedulingSettings settings =
                settingsSnap.data ?? SchedulingSettings.defaults();
            return EniRemCard(
              onTap: () async {
                final int? updated = await showDailySuitLimitDialog(
                  context,
                  schedulingRepository: schedulingRepository,
                  currentSettings: settings,
                  actorId: user.email,
                );
                if (!context.mounted || updated == null) return;
                showEniRemToast(
                  context,
                  message: 'Suit limit updated',
                  subtitle: 'Daily limit set to $updated suits.',
                );
              },
              child: Row(
                children: <Widget>[
                  const Icon(Icons.tune_rounded, color: EniRemColors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Daily suit limit',
                          style: EniRemTypography.bodyStrong,
                        ),
                        Text(
                          'Warn after ${settings.dailySuitLimit} suits per day',
                          style: EniRemTypography.secondary,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: EniRemColors.inkMuted,
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: EniRemSpacing.md),
        EniRemCard(
          onTap: () {
            Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => RemindersAndTemplatesScreen(
                  schedulingRepository: schedulingRepository,
                  remindersRepository: remindersRepository,
                  templatesRepository: templatesRepository,
                  actorId: user.email,
                  requestNotificationPermission:
                      deviceNotificationScheduler?.requestPermission,
                  checkNotificationsEnabled:
                      deviceNotificationScheduler?.areNotificationsEnabled,
                  scheduleTestNotification:
                      deviceNotificationScheduler?.scheduleTestNotification,
                ),
              ),
            );
          },
          child: const Row(
            children: <Widget>[
              Icon(
                Icons.notifications_none_rounded,
                color: EniRemColors.primary,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Reminders & messages',
                      style: EniRemTypography.bodyStrong,
                    ),
                    Text(
                      'Reminder time and WhatsApp templates',
                      style: EniRemTypography.secondary,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: EniRemColors.inkMuted),
            ],
          ),
        ),
        const SizedBox(height: EniRemSpacing.md),
        EniRemCard(
          onTap: () {
            Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => BackupScreen(
                  customersRepository: customersRepository,
                  measurementsRepository: measurementsRepository,
                  ordersRepository: ordersRepository,
                  billingRepository: billingRepository,
                  schedulingRepository: schedulingRepository,
                  templatesRepository: templatesRepository,
                  photosRepository: photosRepository,
                  actorId: user.email,
                ),
              ),
            );
          },
          child: const Row(
            children: <Widget>[
              Icon(Icons.backup_outlined, color: EniRemColors.primary),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Backup & restore',
                      style: EniRemTypography.bodyStrong,
                    ),
                    Text(
                      'Export or restore data and photos',
                      style: EniRemTypography.secondary,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: EniRemColors.inkMuted),
            ],
          ),
        ),
      ],
    );
  }
}
