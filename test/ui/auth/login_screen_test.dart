import 'dart:async';
import 'dart:typed_data';

import 'package:enirem/app/app.dart';
import 'package:enirem/modules/auth/auth.dart';
import 'package:enirem/modules/billing/billing.dart';
import 'package:enirem/modules/customers/customers.dart';
import 'package:enirem/modules/notifications/notifications.dart';
import 'package:enirem/modules/orders/orders.dart';
import 'package:enirem/modules/photos/photos.dart';
import 'package:enirem/modules/scheduling/scheduling.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.initialUser, AuthResult? nextResult})
      : _currentUser = initialUser,
        _nextResult = nextResult ?? const AuthCancelled();

  final AuthUser? initialUser;
  AuthUser? _currentUser;
  AuthResult _nextResult;
  final StreamController<AuthUser?> _controller =
      StreamController<AuthUser?>.broadcast();

  void setNextResult(AuthResult result) => _nextResult = result;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  @override
  Future<AuthResult> signIn() async {
    final AuthResult result = _nextResult;
    if (result case AuthSignedIn(:final AuthUser user)) {
      _currentUser = user;
      _controller.add(user);
    }
    return result;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }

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
  const AuthUser reema = AuthUser(
    uid: 'u1',
    email: 'enirem.reema@gmail.com',
    displayName: 'Reema',
  );
  const AuthUser uzair = AuthUser(
    uid: 'u2',
    email: 'enirem.uzair@gmail.com',
    displayName: 'Uzair',
  );

  testWidgets('both owners can sign in and sign out', (
    WidgetTester tester,
  ) async {
    for (final AuthUser owner in <AuthUser>[reema, uzair]) {
      final FakeAuthRepository repo = FakeAuthRepository(
        nextResult: AuthSignedIn(owner),
      );
      final InMemoryCustomersRepository customers =
          InMemoryCustomersRepository();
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
          key: ValueKey<String>(owner.uid),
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

      expect(find.text('EniRem'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);

      await tester.tap(find.text('Continue with Google'));
      await tester.pumpAndSettle();

      expect(find.text('New customer'), findsOneWidget);

      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();

      expect(find.text(owner.email), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);

      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();

      expect(find.text('Continue with Google'), findsOneWidget);
    }
  });

  testWidgets('unauthorized third account sees clear refusal and stays out', (
    WidgetTester tester,
  ) async {
    final FakeAuthRepository repo = FakeAuthRepository(
      nextResult: const AuthUnauthorized(email: 'stranger@gmail.com'),
    );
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

    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();

    expect(find.text('Account not allowed'), findsOneWidget);
    expect(find.textContaining('stranger@gmail.com'), findsOneWidget);
    expect(find.text('Try another Google account'), findsOneWidget);
    expect(find.text('EniRem Design Kit'), findsNothing);

    // Retrying with an allowed owner clears refusal and enters the app.
    repo.setNextResult(const AuthSignedIn(reema));
    await tester.tap(find.text('Try another Google account'));
    await tester.pumpAndSettle();

    expect(find.text('New customer'), findsOneWidget);
  });

  testWidgets('cancelled sign-in stays calm with no error banner', (
    WidgetTester tester,
  ) async {
    final FakeAuthRepository repo = FakeAuthRepository(
      nextResult: const AuthCancelled(),
    );
    final PhotoUploadService photos = _testPhotos();
    addTearDown(repo.dispose);
    addTearDown(photos.dispose);

    await tester.pumpWidget(
      BoutiqueApp(authRepository: repo, photosRepository: photos),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();

    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Account not allowed'), findsNothing);
    expect(find.text('Could not sign in'), findsNothing);
  });

  testWidgets('provider failure shows calm error banner', (
    WidgetTester tester,
  ) async {
    final FakeAuthRepository repo = FakeAuthRepository(
      nextResult: const AuthFailure('No internet connection.'),
    );
    final PhotoUploadService photos = _testPhotos();
    addTearDown(repo.dispose);
    addTearDown(photos.dispose);

    await tester.pumpWidget(
      BoutiqueApp(authRepository: repo, photosRepository: photos),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();

    expect(find.text('Could not sign in'), findsOneWidget);
    expect(find.text('No internet connection.'), findsOneWidget);
  });

  testWidgets('login screen renders cleanly at 2.0x text scale', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final FakeAuthRepository repo = FakeAuthRepository(
      nextResult: const AuthUnauthorized(email: 'other@example.com'),
    );
    final PhotoUploadService photos = _testPhotos();
    addTearDown(repo.dispose);
    addTearDown(photos.dispose);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: BoutiqueApp(authRepository: repo, photosRepository: photos),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Account not allowed'), findsOneWidget);
  });
}
