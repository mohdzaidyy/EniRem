import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/customers/customers.dart';
import '../../modules/orders/orders.dart';
import '../shared/shared.dart';

/// Lists all unbought item purchases sorted by delivery date ascending.
class ToBuyScreen extends StatelessWidget {
  const ToBuyScreen({
    required this.ordersRepository,
    required this.customersRepository,
    required this.actorId,
    super.key,
  });

  final OrdersRepository ordersRepository;
  final CustomersRepository customersRepository;
  final String actorId;

  Future<void> _markBought(BuildContext context, ToBuyEntry entry) async {
    await ordersRepository.setPurchaseBought(
      purchaseId: entry.purchase.id,
      bought: true,
      actorId: actorId,
    );
    if (!context.mounted) return;
    showEniRemToast(
      context,
      message: '${entry.purchase.name} bought',
      subtitle: 'Removed from To buy.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EniRemColors.bg,
      appBar: AppBar(title: const Text('To buy')),
      body: SafeArea(
        top: false,
        child: EniRemContentWidth(
          child: StreamBuilder<List<Customer>>(
            stream: customersRepository.watchCustomers(includeArchived: true),
            builder: (
              BuildContext context,
              AsyncSnapshot<List<Customer>> customersSnap,
            ) {
              final Map<String, Customer> customerById = <String, Customer>{
                for (final Customer c
                    in customersSnap.data ?? const <Customer>[])
                  c.id: c,
              };

              return StreamBuilder<List<ToBuyEntry>>(
                stream: ordersRepository.watchToBuy(),
                builder: (
                  BuildContext context,
                  AsyncSnapshot<List<ToBuyEntry>> snapshot,
                ) {
                  if (!snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: EniRemColors.primary,
                      ),
                    );
                  }
                  final List<ToBuyEntry> entries = snapshot.data!;
                  if (entries.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(EniRemSpacing.screenPadding),
                      child: Center(
                        child: EniRemEmptyState(
                          icon: Icons.shopping_bag_outlined,
                          title: 'Nothing to buy',
                          message:
                              'Lace, lining, or trims added to open order items appear here.',
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      EniRemSpacing.screenPadding,
                      EniRemSpacing.xs,
                      EniRemSpacing.screenPadding,
                      EniRemSpacing.xl,
                    ),
                    itemCount: entries.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: EniRemSpacing.sm),
                    itemBuilder: (BuildContext context, int index) {
                      final ToBuyEntry entry = entries[index];
                      final Customer? customer =
                          customerById[entry.order.customerId];
                      return EniRemCard(
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    entry.purchase.quantity != null
                                        ? '${entry.purchase.name} (${entry.purchase.quantity})'
                                        : entry.purchase.name,
                                    style: EniRemTypography.bodyStrong,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${customer?.name ?? entry.order.number} · ${entry.item.garmentName}',
                                    style: EniRemTypography.secondary,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Due ${_formatDate(entry.item.deliveryDate)} · ₹${entry.purchase.amountCharged}',
                                    style: EniRemTypography.secondaryStrong,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: EniRemSpacing.sm),
                            EniRemSecondaryButton(
                              label: 'Bought',
                              icon: Icons.check_rounded,
                              expand: false,
                              onPressed: () => _markBought(context, entry),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

String _formatDate(DateTime date) {
  const List<String> months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final DateTime local = date.toLocal();
  return '${local.day} ${months[local.month - 1]}';
}
