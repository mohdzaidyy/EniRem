import 'dart:typed_data';

import 'package:enirem/app/theme.dart';
import 'package:enirem/modules/billing/billing.dart';
import 'package:enirem/modules/customers/customers.dart';
import 'package:enirem/modules/notifications/notifications.dart';
import 'package:enirem/modules/orders/orders.dart';
import 'package:enirem/modules/photos/photos.dart';
import 'package:enirem/modules/scheduling/scheduling.dart';
import 'package:enirem/ui/backup/backup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _OfflineStore implements PhotoObjectStore {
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

void main() {
  final DateTime now = DateTime(2027, 1, 10);
  const String actor = 'enirem.reema@gmail.com';

  testWidgets('BackupScreen exports and restores customers, orders, and photos', (
    WidgetTester tester,
  ) async {
    final InMemoryCustomersRepository customers = InMemoryCustomersRepository();
    final InMemoryMeasurementsRepository measurements =
        InMemoryMeasurementsRepository();
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository(
      clock: () => now,
    );
    final InMemoryBillingRepository billing = InMemoryBillingRepository(
      ordersRepository: orders,
      clock: () => now,
    );
    final InMemorySchedulingRepository scheduling =
        InMemorySchedulingRepository(
          ordersRepository: orders,
          clock: () => now,
        );
    final InMemoryMessageTemplatesRepository templates =
        InMemoryMessageTemplatesRepository(clock: () => now);
    final PhotoUploadService photos = PhotoUploadService(
      fileStorage: InMemoryPhotoFileStorage(),
      queueStore: InMemoryPhotoQueueStore(),
      objectStore: _OfflineStore(),
      autoFlushOnAdd: false,
    );
    String? savedJson;
    addTearDown(() async {
      await customers.dispose();
      await measurements.dispose();
      await orders.dispose();
      billing.dispose();
      await scheduling.dispose();
      templates.dispose();
      await photos.dispose();
    });

    await customers.saveCustomer(
      input: const CustomerSaveInput(name: 'Asha', phone: '9876543210'),
      actorId: actor,
    );
    await photos.add(
      ownerId: 'item-1',
      type: PhotoType.fabric,
      bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
      actorId: actor,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: BackupScreen(
          customersRepository: customers,
          measurementsRepository: measurements,
          ordersRepository: orders,
          billingRepository: billing,
          schedulingRepository: scheduling,
          templatesRepository: templates,
          photosRepository: photos,
          actorId: actor,
          saveBackupFile: (String json) async {
            savedJson = json;
            return 'memory://enirem_latest_backup.json';
          },
          loadBackupFile: () async => savedJson,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Export backup now'));
    await tester.pumpAndSettle();

    expect(
      find.text('1 customers · 0 orders · 0 payments · 1 photos'),
      findsWidgets,
    );

    // Restore into the same screen and verify toast + photo restored.
    // Let the export toast dismiss before tapping Restore at the bottom.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    final Finder restoreBtn = find.byIcon(Icons.restore_outlined);
    await tester.ensureVisible(restoreBtn);
    await tester.pumpAndSettle();
    await tester.tap(restoreBtn);
    await tester.pumpAndSettle();

    expect(find.text('Backup restored'), findsOneWidget);
    expect((await photos.listFor('item-1')).length, 2);
  });
}
