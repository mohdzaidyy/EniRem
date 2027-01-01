import 'dart:async';
import 'dart:typed_data';

import 'package:enirem/app/app.dart';
import 'package:enirem/app/theme.dart';
import 'package:enirem/modules/auth/auth.dart';
import 'package:enirem/modules/billing/billing.dart';
import 'package:enirem/modules/customers/customers.dart';
import 'package:enirem/modules/notifications/notifications.dart';
import 'package:enirem/modules/orders/orders.dart';
import 'package:enirem/modules/photos/photos.dart';
import 'package:enirem/modules/scheduling/scheduling.dart';
import 'package:enirem/ui/orders/orders_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _SignedInAuthRepository implements AuthRepository {
  _SignedInAuthRepository();

  static const AuthUser _owner = AuthUser(
    uid: 'owner-1',
    email: 'enirem.reema@gmail.com',
    displayName: 'Reema',
  );

  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();

  @override
  AuthUser? get currentUser => _owner;

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  @override
  Future<AuthResult> signIn() async => const AuthSignedIn(_owner);

  @override
  Future<void> signOut() async => _controller.add(null);

  @override
  Future<String?> getIdToken() async => 'test-token';

  Future<void> dispose() => _controller.close();
}

class _NoopObjectStore implements PhotoObjectStore {
  @override
  String? remoteUrlForKey(String key) => null;

  @override
  Future<String> upload({
    required String key,
    required Uint8List bytes,
    required String contentType,
  }) =>
      Future<String>.error(const PhotoUploadException('offline'));
}

PhotoUploadService _testPhotos() => PhotoUploadService(
  fileStorage: InMemoryPhotoFileStorage(),
  queueStore: InMemoryPhotoQueueStore(),
  objectStore: _NoopObjectStore(),
  autoFlushOnAdd: false,
);

void main() {
  testWidgets('BoutiqueApp renders EniRem preview and navigation tabs', (
    WidgetTester tester,
  ) async {
    final _SignedInAuthRepository repo = _SignedInAuthRepository();
    final InMemoryCustomersRepository customers = InMemoryCustomersRepository();
    final InMemoryMeasurementsRepository measurements =
        InMemoryMeasurementsRepository();
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository();
    final InMemorySchedulingRepository scheduling =
        InMemorySchedulingRepository(ordersRepository: orders);
    final InMemoryBillingRepository billing = InMemoryBillingRepository(
      ordersRepository: orders,
    );
    final InMemoryMessageTemplatesRepository templates =
        InMemoryMessageTemplatesRepository();
    final BoutiqueRemindersRepository reminders = BoutiqueRemindersRepository(
      ordersRepository: orders,
      schedulingRepository: scheduling,
    );
    final PhotoUploadService photos = _testPhotos();
    addTearDown(repo.dispose);
    addTearDown(customers.dispose);
    addTearDown(measurements.dispose);
    addTearDown(orders.dispose);
    addTearDown(scheduling.dispose);
    addTearDown(billing.dispose);
    addTearDown(templates.dispose);
    addTearDown(reminders.dispose);
    addTearDown(photos.dispose);

    await tester.pumpWidget(
      BoutiqueApp(
        authRepository: repo,
        customersRepository: customers,
        measurementsRepository: measurements,
        ordersRepository: orders,
        schedulingRepository: scheduling,
        billingRepository: billing,
        templatesRepository: templates,
        remindersRepository: reminders,
        photosRepository: photos,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('New customer'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Customers'), findsOneWidget);
    expect(find.text('Calendar'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);
    expect(find.text('New order'), findsWidgets);

    // Floating New order button hides outside Home.
    await tester.tap(find.text('Customers'));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('No customers yet'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('renders cleanly at 2.0x text scale without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final _SignedInAuthRepository repo = _SignedInAuthRepository();
    final InMemoryCustomersRepository customers = InMemoryCustomersRepository();
    final InMemoryMeasurementsRepository measurements =
        InMemoryMeasurementsRepository();
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository();
    final InMemorySchedulingRepository scheduling =
        InMemorySchedulingRepository(ordersRepository: orders);
    final InMemoryBillingRepository billing = InMemoryBillingRepository(
      ordersRepository: orders,
    );
    final InMemoryMessageTemplatesRepository templates =
        InMemoryMessageTemplatesRepository();
    final BoutiqueRemindersRepository reminders = BoutiqueRemindersRepository(
      ordersRepository: orders,
      schedulingRepository: scheduling,
    );
    final PhotoUploadService photos = _testPhotos();
    addTearDown(repo.dispose);
    addTearDown(customers.dispose);
    addTearDown(measurements.dispose);
    addTearDown(orders.dispose);
    addTearDown(scheduling.dispose);
    addTearDown(billing.dispose);
    addTearDown(templates.dispose);
    addTearDown(reminders.dispose);
    addTearDown(photos.dispose);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: BoutiqueApp(
          authRepository: repo,
          customersRepository: customers,
          measurementsRepository: measurements,
          ordersRepository: orders,
          schedulingRepository: scheduling,
          billingRepository: billing,
          templatesRepository: templates,
          remindersRepository: reminders,
          photosRepository: photos,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('New customer'), findsOneWidget);
  });

  testWidgets('centers content to max 640 on tablet width', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final _SignedInAuthRepository repo = _SignedInAuthRepository();
    final InMemoryCustomersRepository customers = InMemoryCustomersRepository();
    final InMemoryMeasurementsRepository measurements =
        InMemoryMeasurementsRepository();
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository();
    final InMemorySchedulingRepository scheduling =
        InMemorySchedulingRepository(ordersRepository: orders);
    final InMemoryBillingRepository billing = InMemoryBillingRepository(
      ordersRepository: orders,
    );
    final InMemoryMessageTemplatesRepository templates =
        InMemoryMessageTemplatesRepository();
    final BoutiqueRemindersRepository reminders = BoutiqueRemindersRepository(
      ordersRepository: orders,
      schedulingRepository: scheduling,
    );
    final PhotoUploadService photos = _testPhotos();
    addTearDown(repo.dispose);
    addTearDown(customers.dispose);
    addTearDown(measurements.dispose);
    addTearDown(orders.dispose);
    addTearDown(scheduling.dispose);
    addTearDown(billing.dispose);
    addTearDown(templates.dispose);
    addTearDown(reminders.dispose);
    addTearDown(photos.dispose);

    await tester.pumpWidget(
      BoutiqueApp(
        authRepository: repo,
        customersRepository: customers,
        measurementsRepository: measurements,
        ordersRepository: orders,
        schedulingRepository: scheduling,
        billingRepository: billing,
        templatesRepository: templates,
        remindersRepository: reminders,
        photosRepository: photos,
      ),
    );
    await tester.pumpAndSettle();

    final RenderBox bodyBox = tester.renderObject<RenderBox>(
      find.byType(HomeScreen),
    );
    expect(bodyBox.size.width, lessThanOrEqualTo(EniRemSpacing.maxContentWidth));
  });
}
