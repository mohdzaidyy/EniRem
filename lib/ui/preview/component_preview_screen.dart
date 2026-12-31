import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../shared/shared.dart';

/// Interactive catalog of EniRem theme tokens and shared UI components (T02).
class ComponentPreviewScreen extends StatefulWidget {
  const ComponentPreviewScreen({super.key});

  @override
  State<ComponentPreviewScreen> createState() => _ComponentPreviewScreenState();
}

class _ComponentPreviewScreenState extends State<ComponentPreviewScreen> {
  int _selectedSegment = 0;
  int _selectedTabIndex = 0;
  int _selectedFilter = 0;
  bool _notificationsEnabled = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        EniRemSpacing.screenPadding,
        EniRemSpacing.md,
        EniRemSpacing.screenPadding,
        104,
      ),
      children: <Widget>[
        const Text('EniRem Design Kit', style: EniRemTypography.screenTitle),
        const SizedBox(height: EniRemSpacing.xs),
        const Text(
          'Warm amber tokens, readable Inter type, and shared controls.',
          style: EniRemTypography.secondary,
        ),
        const SizedBox(height: EniRemSpacing.lg),

        // Colors
        const Text('Colors', style: EniRemTypography.sectionTitle),
        const SizedBox(height: EniRemSpacing.sm),
        const Wrap(
          spacing: EniRemSpacing.sm,
          runSpacing: EniRemSpacing.sm,
          children: <Widget>[
            _Swatch('bg', EniRemColors.bg),
            _Swatch('surface', EniRemColors.surface),
            _Swatch('ink', EniRemColors.ink),
            _Swatch('primary', EniRemColors.primary),
            _Swatch('apricot', EniRemColors.apricot),
            _Swatch('line', EniRemColors.line),
            _Swatch('control', EniRemColors.control),
            _Swatch('success', EniRemColors.success),
            _Swatch('warning', EniRemColors.warning),
            _Swatch('danger', EniRemColors.danger),
          ],
        ),
        const SizedBox(height: EniRemSpacing.lg),

        // Typography
        const Text('Typography', style: EniRemTypography.sectionTitle),
        const SizedBox(height: EniRemSpacing.sm),
        const EniRemCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Screen title 26 bold', style: EniRemTypography.screenTitle),
              SizedBox(height: EniRemSpacing.sm),
              Text(
                'Section title 20 semibold',
                style: EniRemTypography.sectionTitle,
              ),
              SizedBox(height: EniRemSpacing.sm),
              Text('Body and inputs 17 regular', style: EniRemTypography.body),
              SizedBox(height: EniRemSpacing.xs),
              Text('Secondary text 15 muted', style: EniRemTypography.secondary),
              SizedBox(height: EniRemSpacing.md),
              Divider(),
              SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Money', style: EniRemTypography.secondary),
                      Text('₹2,400', style: EniRemTypography.money),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text('Measurement', style: EniRemTypography.secondary),
                      Text('36 1/2 in', style: EniRemTypography.measurement),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: EniRemSpacing.lg),

        // Search and controls
        const Text('Controls', style: EniRemTypography.sectionTitle),
        const SizedBox(height: EniRemSpacing.sm),
        EniRemSearchField(
          hintText: 'Search customer or phone',
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          onClear: () {
            _searchController.clear();
            setState(() {});
          },
        ),
        const SizedBox(height: EniRemSpacing.md),
        EniRemSegmentedControl<int>(
          segments: const <(int, String)>[
            (0, 'Today'),
            (1, 'Pending'),
          ],
          selected: _selectedSegment,
          onChanged: (int value) => setState(() => _selectedSegment = value),
        ),
        const SizedBox(height: EniRemSpacing.md),
        EniRemUnderlineTabs(
          tabs: const <String>['Overview', 'Orders', 'Notes'],
          selectedIndex: _selectedTabIndex,
          onChanged: (int index) => setState(() => _selectedTabIndex = index),
        ),
        const SizedBox(height: EniRemSpacing.md),
        EniRemCard(
          child: EniRemToggleRow(
            title: 'Daily reminders',
            subtitle: 'Notify at 09:00 about due items',
            value: _notificationsEnabled,
            onChanged: (bool value) =>
                setState(() => _notificationsEnabled = value),
          ),
        ),
        const SizedBox(height: EniRemSpacing.lg),

        // Buttons
        const Text('Buttons', style: EniRemTypography.sectionTitle),
        const SizedBox(height: EniRemSpacing.sm),
        EniRemPrimaryButton(
          label: 'Save order',
          trailingIcon: Icons.arrow_forward_rounded,
          onPressed: () => showEniRemToast(
            context,
            message: 'Order saved',
            subtitle: 'All details are stored on this phone.',
          ),
        ),
        const SizedBox(height: EniRemSpacing.sm),
        EniRemSecondaryButton(
          label: 'Save draft',
          onPressed: () => showEniRemToast(
            context,
            message: 'Draft saved',
          ),
        ),
        const SizedBox(height: EniRemSpacing.lg),

        // Inputs
        const Text('Inputs', style: EniRemTypography.sectionTitle),
        const SizedBox(height: EniRemSpacing.sm),
        const EniRemCard(
          child: Column(
            children: <Widget>[
              EniRemTextField(
                label: 'Customer name',
                hintText: 'Meera Patel',
                helperText: 'As written in your notebook',
              ),
              SizedBox(height: EniRemSpacing.md),
              EniRemTextField(
                label: 'Phone number',
                hintText: '98765 43210',
                errorText: 'Already saved under Meera Patel',
                keyboardType: TextInputType.phone,
              ),
            ],
          ),
        ),
        const SizedBox(height: EniRemSpacing.lg),

        // Status & filter chips
        const Text('Status chips', style: EniRemTypography.sectionTitle),
        const SizedBox(height: EniRemSpacing.sm),
        const Wrap(
          spacing: EniRemSpacing.sm,
          runSpacing: EniRemSpacing.sm,
          children: <Widget>[
            EniRemStatusChip(
              label: 'Booked',
              tone: EniRemStatusTone.neutral,
            ),
            EniRemStatusChip(
              label: 'Stitching',
              tone: EniRemStatusTone.primary,
            ),
            EniRemStatusChip(
              label: 'Due soon',
              tone: EniRemStatusTone.warning,
            ),
            EniRemStatusChip(
              label: 'Ready',
              tone: EniRemStatusTone.success,
            ),
            EniRemStatusChip(
              label: 'Overdue',
              tone: EniRemStatusTone.danger,
            ),
          ],
        ),
        const SizedBox(height: EniRemSpacing.sm),
        Wrap(
          spacing: EniRemSpacing.sm,
          runSpacing: EniRemSpacing.sm,
          children: <Widget>[
            EniRemFilterChip(
              label: 'All',
              selected: _selectedFilter == 0,
              onTap: () => setState(() => _selectedFilter = 0),
            ),
            EniRemFilterChip(
              label: 'Suits',
              selected: _selectedFilter == 1,
              onTap: () => setState(() => _selectedFilter = 1),
            ),
            EniRemFilterChip(
              label: 'Blouses',
              selected: _selectedFilter == 2,
              onTap: () => setState(() => _selectedFilter = 2),
            ),
          ],
        ),
        const SizedBox(height: EniRemSpacing.lg),

        // Cards
        const Text('Cards', style: EniRemTypography.sectionTitle),
        const SizedBox(height: EniRemSpacing.sm),
        EniRemOrderCard(
          customerName: 'Ananya Sharma',
          garmentSummary: 'Anarkali suit · Fresh',
          dueDateLabel: '14 Jan',
          statusLabel: 'Stitching',
          statusTone: EniRemStatusTone.primary,
          balanceLabel: '₹1,400',
          onTap: () {},
        ),
        const SizedBox(height: EniRemSpacing.md),
        EniRemDarkCard(
          title: 'Due today',
          subtitle: '3 suits ready for trial',
          trailing: EniRemDarkPillButton(
            label: 'View',
            trailingIcon: Icons.chevron_right_rounded,
            onPressed: () {},
          ),
        ),
        const SizedBox(height: EniRemSpacing.lg),

        // Inline toast sample
        const Text('Toast', style: EniRemTypography.sectionTitle),
        const SizedBox(height: EniRemSpacing.sm),
        const EniRemToastBanner(
          message: 'Payment recorded',
          subtitle: 'Advance ₹1,000 received via UPI.',
        ),
        const SizedBox(height: EniRemSpacing.lg),

        // Empty state sample
        const Text('Empty state', style: EniRemTypography.sectionTitle),
        const SizedBox(height: EniRemSpacing.sm),
        EniRemEmptyState(
          icon: Icons.checkroom_rounded,
          title: 'No orders due yet',
          message: 'Orders booked for this day will appear here.',
          actionLabel: 'New order',
          onAction: () {},
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.name, this.color);

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: EniRemColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EniRemColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: EniRemColors.line),
            ),
          ),
          const SizedBox(width: 8),
          Text(name, style: EniRemTypography.chip),
        ],
      ),
    );
  }
}
