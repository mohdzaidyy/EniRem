import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../app/theme.dart';
import '../../modules/backup/backup.dart';
import '../../modules/billing/billing.dart';
import '../../modules/customers/customers.dart';
import '../../modules/notifications/notifications.dart';
import '../../modules/orders/orders.dart';
import '../../modules/photos/photos.dart';
import '../../modules/scheduling/scheduling.dart';
import '../shared/shared.dart';

/// Backup and restore screen under More (`T21`), covering all boutique data and photos.
class BackupScreen extends StatefulWidget {
  const BackupScreen({
    required this.customersRepository,
    required this.measurementsRepository,
    required this.ordersRepository,
    required this.billingRepository,
    required this.schedulingRepository,
    required this.templatesRepository,
    required this.actorId,
    this.photosRepository,
    this.saveBackupFile,
    this.loadBackupFile,
    super.key,
  });

  final CustomersRepository customersRepository;
  final MeasurementsRepository measurementsRepository;
  final OrdersRepository ordersRepository;
  final BillingRepository billingRepository;
  final SchedulingRepository schedulingRepository;
  final MessageTemplatesRepository templatesRepository;
  final PhotosRepository? photosRepository;
  final String actorId;
  final Future<String> Function(String json)? saveBackupFile;
  final Future<String?> Function()? loadBackupFile;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  final TextEditingController _jsonController = TextEditingController();
  bool _busy = false;
  String? _lastExportSummary;
  String? _lastSavedPath;

  late final BoutiqueBackupService _service = BoutiqueBackupService(
    customersRepository: widget.customersRepository,
    measurementsRepository: widget.measurementsRepository,
    ordersRepository: widget.ordersRepository,
    billingRepository: widget.billingRepository,
    schedulingRepository: widget.schedulingRepository,
    templatesRepository: widget.templatesRepository,
    photosRepository: widget.photosRepository,
  );

  @override
  void dispose() {
    _jsonController.dispose();
    super.dispose();
  }

  Future<File> _latestBackupFile() async {
    final Directory dir = await getApplicationDocumentsDirectory();
    return File(
      '${dir.path}${Platform.pathSeparator}enirem_latest_backup.json',
    );
  }

  Future<void> _exportBackup() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final BoutiqueBackupSnapshot snapshot = await _service.exportSnapshot();
      final String json = snapshot.toJsonString();
      final String savedPath;
      if (widget.saveBackupFile != null) {
        savedPath = await widget.saveBackupFile!(json);
      } else {
        final File file = await _latestBackupFile();
        await file.parent.create(recursive: true);
        await file.writeAsString(json, flush: true);
        savedPath = file.path;
      }

      if (!mounted) return;
      setState(() {
        _jsonController.text = json;
        _lastSavedPath = savedPath;
        _lastExportSummary =
            '${snapshot.customers.length} customers · '
            '${snapshot.orders.length} orders · '
            '${snapshot.payments.length} payments · '
            '${snapshot.photos.length} photos';
      });
      showEniRemToast(
        context,
        message: 'Backup exported',
        subtitle: _lastExportSummary,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyBackup() async {
    final String text = _jsonController.text.trim();
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showEniRemToast(context, message: 'Backup JSON copied');
  }

  Future<void> _loadFromSavedFile() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final String? raw;
      String? path;
      if (widget.loadBackupFile != null) {
        raw = await widget.loadBackupFile!();
      } else {
        final File file = await _latestBackupFile();
        if (!await file.exists()) {
          raw = null;
        } else {
          raw = await file.readAsString();
          path = file.path;
        }
      }
      if (raw == null) {
        if (!mounted) return;
        showEniRemToast(
          context,
          message: 'No saved backup file',
          subtitle: 'Export a backup first.',
          isError: true,
        );
        return;
      }
      if (!mounted) return;
      setState(() {
        _jsonController.text = raw!;
        if (path != null) _lastSavedPath = path;
      });
      showEniRemToast(context, message: 'Loaded saved backup file');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    final String raw = _jsonController.text.trim();
    if (raw.isEmpty || _busy) {
      if (raw.isEmpty) {
        showEniRemToast(
          context,
          message: 'Paste backup JSON or load saved file first',
          isError: true,
        );
      }
      return;
    }

    setState(() => _busy = true);
    try {
      final BoutiqueBackupSnapshot snapshot =
          BoutiqueBackupSnapshot.fromJsonString(raw);
      await _service.restoreSnapshot(snapshot, actorId: widget.actorId);
      if (!mounted) return;
      showEniRemToast(
        context,
        message: 'Backup restored',
        subtitle:
            '${snapshot.customers.length} customers · '
            '${snapshot.orders.length} orders · '
            '${snapshot.photos.length} photos',
      );
    } catch (error) {
      if (!mounted) return;
      showEniRemToast(
        context,
        message: 'Invalid backup data',
        subtitle: error.toString(),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EniRemColors.bg,
      appBar: AppBar(title: const Text('Backup & restore')),
      body: SafeArea(
        top: false,
        child: EniRemContentWidth(
          child: ListView(
            padding: const EdgeInsets.all(EniRemSpacing.screenPadding),
            children: <Widget>[
              EniRemCard(
                padding: const EdgeInsets.all(EniRemSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Export backup',
                      style: EniRemTypography.sectionTitle,
                    ),
                    const SizedBox(height: EniRemSpacing.xs),
                    const Text(
                      'Saves customers, measurements, orders, payments, calendar settings, message templates, and local photos.',
                      style: EniRemTypography.secondary,
                    ),
                    const SizedBox(height: EniRemSpacing.md),
                    EniRemPrimaryButton(
                      label: _busy ? 'Working...' : 'Export backup now',
                      icon: Icons.backup_outlined,
                      onPressed: _busy ? null : _exportBackup,
                    ),
                    if (_lastExportSummary != null) ...<Widget>[
                      const SizedBox(height: EniRemSpacing.sm),
                      Text(
                        _lastExportSummary!,
                        style: EniRemTypography.secondaryStrong,
                      ),
                    ],
                    if (_lastSavedPath != null) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        'File: $_lastSavedPath',
                        style: EniRemTypography.secondary,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: EniRemSpacing.md),
              EniRemCard(
                padding: const EdgeInsets.all(EniRemSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Restore backup',
                      style: EniRemTypography.sectionTitle,
                    ),
                    const SizedBox(height: EniRemSpacing.xs),
                    const Text(
                      'Load the last saved backup file or paste exported JSON below.',
                      style: EniRemTypography.secondary,
                    ),
                    const SizedBox(height: EniRemSpacing.sm),
                    Wrap(
                      spacing: EniRemSpacing.sm,
                      runSpacing: EniRemSpacing.sm,
                      children: <Widget>[
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _loadFromSavedFile,
                          icon: const Icon(Icons.folder_open_outlined, size: 18),
                          label: const Text('Load saved file'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _jsonController.text.trim().isEmpty
                              ? null
                              : _copyBackup,
                          icon: const Icon(Icons.copy_outlined, size: 18),
                          label: const Text('Copy JSON'),
                        ),
                      ],
                    ),
                    const SizedBox(height: EniRemSpacing.md),
                    EniRemTextField(
                      label: 'Backup JSON',
                      controller: _jsonController,
                      maxLines: 6,
                      hintText: 'Export or paste backup JSON here',
                    ),
                    const SizedBox(height: EniRemSpacing.md),
                    EniRemSecondaryButton(
                      label: _busy ? 'Working...' : 'Restore backup',
                      icon: Icons.restore_outlined,
                      onPressed: _busy ? null : _restoreBackup,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
