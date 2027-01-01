import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/customers/customers.dart';
import '../../modules/photos/photos.dart';
import '../photos/photos_ui.dart';
import '../shared/shared.dart';
import 'customer_detail_screen.dart';

/// Add or edit customer screen with live duplicate-phone warning.
class CustomerFormScreen extends StatefulWidget {
  const CustomerFormScreen({
    required this.repository,
    required this.actorId,
    this.existingCustomer,
    this.measurementsRepository,
    this.photosRepository,
    this.photoPicker,
    super.key,
  });

  final CustomersRepository repository;
  final String actorId;
  final Customer? existingCustomer;
  final MeasurementsRepository? measurementsRepository;
  final PhotosRepository? photosRepository;
  final PhotoPicker? photoPicker;

  @override
  State<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends State<CustomerFormScreen> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.existingCustomer?.name ?? '',
  );
  late final TextEditingController _phoneController = TextEditingController(
    text: widget.existingCustomer?.phone ?? '',
  );
  late final TextEditingController _whatsappController = TextEditingController(
    text: widget.existingCustomer?.whatsapp ?? '',
  );
  late final TextEditingController _addressController = TextEditingController(
    text: widget.existingCustomer?.address ?? '',
  );
  late final TextEditingController _notesController = TextEditingController(
    text: widget.existingCustomer?.notes ?? '',
  );

  String? _nameError;
  String? _phoneError;
  Customer? _duplicateMatch;
  bool _saving = false;
  int _lookupToken = 0;

  bool get _isEditing => widget.existingCustomer != null;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _whatsappController.dispose();
    _addressController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _checkDuplicate(String value) async {
    final int token = ++_lookupToken;
    if (normalizePhone(value).length < 7) {
      if (mounted && _duplicateMatch != null) {
        setState(() => _duplicateMatch = null);
      }
      return;
    }

    final Customer? found = await widget.repository.findByPhone(
      value,
      excludeCustomerId: widget.existingCustomer?.id,
    );
    if (!mounted || token != _lookupToken) return;
    setState(() => _duplicateMatch = found);
  }

  Future<void> _save() async {
    if (_saving) return;

    final String name = _nameController.text.trim();
    final String phone = _phoneController.text.trim();

    setState(() {
      _nameError = name.isEmpty ? 'Enter the customer name.' : null;
      _phoneError =
          normalizePhone(phone).isEmpty ? 'Enter a phone number.' : null;
    });

    if (_nameError != null || _phoneError != null) return;

    setState(() => _saving = true);
    try {
      final Customer? duplicate = await widget.repository.findByPhone(
        phone,
        excludeCustomerId: widget.existingCustomer?.id,
      );
      if (!mounted) return;
      if (duplicate != null && duplicate.id != _duplicateMatch?.id) {
        setState(() {
          _duplicateMatch = duplicate;
          _saving = false;
        });
        return;
      }

      final Customer saved = await widget.repository.saveCustomer(
        id: widget.existingCustomer?.id,
        input: CustomerSaveInput(
          name: name,
          phone: phone,
          whatsapp: _whatsappController.text,
          address: _addressController.text,
          notes: _notesController.text,
        ),
        actorId: widget.actorId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } on CustomerValidationException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showEniRemToast(
        context,
        message: 'Check details',
        subtitle: error.message,
        isError: true,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showEniRemToast(
        context,
        message: 'Could not save customer',
        subtitle: 'Please try again.',
        isError: true,
      );
    }
  }

  Future<void> _openExisting(Customer existing) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => CustomerDetailScreen(
          repository: widget.repository,
          actorId: widget.actorId,
          customerId: existing.id,
          initialCustomer: existing,
          measurementsRepository: widget.measurementsRepository,
          photosRepository: widget.photosRepository,
          photoPicker: widget.photoPicker,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Customer? dup = _duplicateMatch;

    return Scaffold(
      backgroundColor: EniRemColors.bg,
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit customer' : 'New customer'),
      ),
      body: SafeArea(
        top: false,
        child: EniRemContentWidth(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              EniRemSpacing.screenPadding,
              EniRemSpacing.sm,
              EniRemSpacing.screenPadding,
              EniRemSpacing.xl,
            ),
            children: <Widget>[
              EniRemCard(
                padding: const EdgeInsets.all(EniRemSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    EniRemTextField(
                      label: 'Name *',
                      controller: _nameController,
                      hintText: 'Meera Patel',
                      errorText: _nameError,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) {
                        if (_nameError != null) {
                          setState(() => _nameError = null);
                        }
                      },
                    ),
                    const SizedBox(height: EniRemSpacing.md),
                    EniRemTextField(
                      label: 'Phone *',
                      controller: _phoneController,
                      hintText: '98765 43210',
                      errorText: _phoneError,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      onChanged: (String value) {
                        if (_phoneError != null) {
                          setState(() => _phoneError = null);
                        }
                        _checkDuplicate(value);
                      },
                    ),
                    if (dup != null) ...<Widget>[
                      const SizedBox(height: EniRemSpacing.md),
                      _DuplicatePhoneWarning(
                        existing: dup,
                        onViewExisting: () => _openExisting(dup),
                      ),
                    ],
                    const SizedBox(height: EniRemSpacing.md),
                    EniRemTextField(
                      label: 'WhatsApp number',
                      controller: _whatsappController,
                      hintText: 'Optional if same as phone',
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: EniRemSpacing.md),
                    EniRemTextField(
                      label: 'Address',
                      controller: _addressController,
                      hintText: 'Optional',
                      maxLines: 2,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: EniRemSpacing.md),
                    EniRemTextField(
                      label: 'Notes',
                      controller: _notesController,
                      hintText: 'Fit preference or reminders',
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: EniRemSpacing.lg),
              EniRemPrimaryButton(
                label: _isEditing
                    ? 'Save changes'
                    : (dup != null ? 'Save anyway' : 'Save customer'),
                isLoading: _saving,
                onPressed: _save,
              ),
              if (!_isEditing) ...<Widget>[
                const SizedBox(height: EniRemSpacing.sm),
                const Text(
                  'A default "Self" profile is created automatically. Works offline.',
                  textAlign: TextAlign.center,
                  style: EniRemTypography.secondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DuplicatePhoneWarning extends StatelessWidget {
  const _DuplicatePhoneWarning({
    required this.existing,
    required this.onViewExisting,
  });

  final Customer existing;
  final VoidCallback onViewExisting;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(EniRemSpacing.md),
        decoration: BoxDecoration(
          color: EniRemColors.warningBg,
          borderRadius: EniRemRadii.inputBorder,
          border: Border.all(color: EniRemColors.warning, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.warning_amber_rounded,
                  color: EniRemColors.warning,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Phone already saved',
                    style: EniRemTypography.bodyStrong.copyWith(
                      color: EniRemColors.warning,
                    ),
                  ),
                ),
                if (existing.archived)
                  const EniRemStatusChip(
                    label: 'Archived',
                    tone: EniRemStatusTone.neutral,
                  ),
              ],
            ),
            const SizedBox(height: EniRemSpacing.xs),
            Text(
              '${existing.name} · ${existing.phone}',
              style: EniRemTypography.body,
            ),
            const SizedBox(height: EniRemSpacing.sm),
            EniRemSecondaryButton(
              label: 'View existing customer',
              expand: false,
              onPressed: onViewExisting,
            ),
          ],
        ),
      ),
    );
  }
}
