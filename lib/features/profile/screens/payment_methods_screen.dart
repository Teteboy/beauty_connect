import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/payment_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/ui.dart';

/// Tous les paiements de la personne et où ils en sont.
class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});
  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  List<Payment>? _payments;
  bool _failed = false;

  static const _labels = {
    'pending': 'En attente',
    'paid': 'Payé',
    'failed': 'Non abouti',
    'refund_due': 'Remboursement en préparation',
    'refunding': 'Remboursement envoyé',
    'refunded': 'Remboursé',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final payments = await PaymentService.list();
      if (mounted) {
        setState(() {
          _payments = payments;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final payments = _payments;
    return PageFrame(
        title: 'Paiements',
        fallback: '/profile',
        onRefresh: _load,
        children: [
          if (_failed)
            EmptyView.failed(_load)
          else if (payments == null)
            const Skeleton(height: 64, count: 4)
          else if (payments.isEmpty)
            const EmptyView(
                title: 'Aucun paiement',
                message: 'Vos paiements et remboursements apparaîtront ici.')
          else
            for (final p in payments)
              InkWell(
                  onTap: p.bookingId == null
                      ? null
                      : () => context.push('/booking-detail/${p.bookingId}'),
                  child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: const BoxDecoration(
                          border: Border(
                              bottom: BorderSide(color: AppColors.divider))),
                      child: Row(children: [
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(
                                  p.kind == 'subscription'
                                      ? 'Abonnement'
                                      : 'Frais de réservation',
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textDark)),
                              const SizedBox(height: 2),
                              Text(
                                  '${shortDay(p.createdAt)}, ${_labels[p.status] ?? p.status}',
                                  style: const TextStyle(
                                      fontSize: 14,
                                      color: AppColors.textMedium)),
                            ])),
                        const SizedBox(width: 12),
                        Text(cfa(p.amount),
                            style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDark)),
                      ])))
        ]);
  }
}
