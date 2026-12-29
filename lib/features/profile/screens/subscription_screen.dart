import 'package:flutter/material.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/payment_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/ui.dart';
import '../../payment/widgets/phone_payment.dart';

/// Formules des prestataires, payées pour un mois par Mobile Money.
class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});
  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  static const _names = {
    'basic': 'Essentiel',
    'pro': 'Pro',
    'premium': 'Premium'
  };
  PayConfig? _config;
  Payment? _pending;
  String _current = 'basic';
  DateTime? _until;
  String? _chosen;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final config = await PaymentService.config();
      final sub =
          (await ApiService.get('/subscriptions/mine'))['subscription'];
      final pending = (await PaymentService.list())
          .where((p) => p.kind == 'subscription' && p.isPending)
          .firstOrNull;
      if (!mounted) return;
      setState(() {
        _config = config;
        _pending = pending;
        _current = sub?['plan']?.toString() ?? 'basic';
        _until = DateTime.tryParse(sub?['expiresAt']?.toString() ?? '');
        _chosen = null;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;
    if (config == null) {
      return PageFrame(title: 'Ma formule', fallback: '/profile', children: [
        _failed ? EmptyView.failed(_load) : const Skeleton(height: 84, count: 3)
      ]);
    }
    final chosen = _chosen;
    return PageFrame(
        title: 'Ma formule',
        fallback: '/profile',
        onRefresh: _load,
        children: [
          Text('Vous avez la formule ${_names[_current] ?? _current}',
              style: const TextStyle(
                  fontSize: 26,
                  height: 1.2,
                  letterSpacing: -0.8,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark)),
          const SizedBox(height: 6),
          Text(
              _until == null
                  ? 'Elle est gratuite, sans limite de durée.'
                  : 'Jusqu’au ${longDay(_until!.toLocal())}. Elle ne se renouvelle pas toute seule.',
              style:
                  const TextStyle(fontSize: 15, color: AppColors.textMedium)),
          const SizedBox(height: 22),
          if (_pending != null)
            PhonePayment(
                key: ValueKey(_pending!.id),
                amount: _pending!.amount,
                pending: _pending,
                pay: (_) async => _pending!,
                onPaid: _paid)
          else ...[
            for (final plan in config.plans.entries)
              if (plan.value > 0) _option(plan.key, plan.value),
            if (!config.enabled)
              const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: EmptyView(
                      title: 'Bientôt disponible',
                      message:
                          'Le paiement des formules n’est pas encore ouvert.'))
            else if (chosen != null) ...[
              const SizedBox(height: 18),
              PhonePayment(
                  key: ValueKey(chosen),
                  amount: config.plans[chosen]!,
                  pay: (phone) => PaymentService.paySubscription(chosen, phone),
                  onPaid: _paid)
            ],
          ],
        ]);
  }

  void _paid() {
    showNote(context, 'Votre formule est active.');
    _load();
  }

  Widget _option(String key, int price) {
    final selected = _chosen == key;
    return Semantics(
        selected: selected,
        button: true,
        child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => setState(() => _chosen = key),
                child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: selected ? AppColors.navyBackground : null,
                        border: Border.all(
                            width: selected ? 2 : 1,
                            color: selected
                                ? AppColors.primary
                                : AppColors.divider)),
                    child: Row(children: [
                      Expanded(
                          child: Text(
                              key == _current
                                  ? 'Prolonger ${_names[key] ?? key} d’un mois'
                                  : '${_names[key] ?? key}, un mois',
                              style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryDark))),
                      const SizedBox(width: 12),
                      Text(cfa(price),
                          style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary)),
                    ])))));
  }
}
