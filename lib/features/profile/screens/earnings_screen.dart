import 'package:flutter/material.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/payment_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/ui.dart';

/// Ce que la plateforme doit au prestataire, et les versements demandés.
class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key});
  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  Map<String, dynamic>? _data;
  bool _failed = false;

  static const _kinds = {
    'fee_share': 'Part sur une réservation',
    'fee_share_reversal': 'Contestation perdue',
    'payout': 'Versement demandé',
    'payout_reversal': 'Versement refusé, somme rendue',
  };
  static const _payouts = {
    'requested': 'En attente de vérification',
    'sending': 'Envoi en cours',
    'paid': 'Versé',
    'refused': 'Refusé',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ApiService.get('/payments/earnings');
      if (mounted) {
        setState(() {
          _data = data as Map<String, dynamic>;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _ask(int amount) async {
    final done = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        showDragHandle: true,
        builder: (_) => _PayoutSheet(amount: amount));
    if (done == true && mounted) {
      showNote(context, 'Demande envoyée. Nous vérifions, puis nous versons.');
      _load();
    }
  }

  int _int(String key) => (_data?[key] as num?)?.toInt() ?? 0;
  DateTime _date(dynamic v) =>
      DateTime.tryParse(v?.toString() ?? '')?.toLocal() ?? DateTime.now();

  @override
  Widget build(BuildContext context) {
    if (_data == null) {
      return PageFrame(title: 'Gains', fallback: '/technician-home', children: [
        _failed ? EmptyView.failed(_load) : const Skeleton(height: 140, count: 3)
      ]);
    }
    final available = _int('available');
    final waiting = _int('waiting');
    final minimum = _int('minPayout');
    final payouts = (_data!['payouts'] as List? ?? []);
    final entries = (_data!['entries'] as List? ?? [])
        .where((e) => !e['kind'].toString().startsWith('payout'))
        .toList();
    return PageFrame(
        title: 'Gains',
        fallback: '/technician-home',
        onRefresh: _load,
        action: CustomButton(
            text: available >= minimum
                ? 'Demander ${cfa(available)}'
                : 'Versement à partir de ${cfa(minimum)}',
            onPressed: available >= minimum ? () => _ask(available) : null),
        children: [
          const Text('Disponible',
              style: TextStyle(fontSize: 16, color: AppColors.textMedium)),
          FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(cfa(available),
                  style: const TextStyle(
                      fontSize: 46,
                      height: 1.15,
                      letterSpacing: -2,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDark))),
          const SizedBox(height: 14),
          Block(
              child: Text(
                  waiting > 0
                      ? '${cfa(waiting)} arrivent. Chaque part devient disponible 24 heures après le rendez-vous, si le client ne conteste pas.'
                      : 'Vous recevez 250 CFA par réservation honorée, et aussi quand un client ne vient pas. Le prix de la prestation vous est réglé sur place.',
                  style: const TextStyle(
                      fontSize: 15,
                      height: 1.45,
                      color: AppColors.textMedium))),
          if (payouts.isNotEmpty) const Heading('Versements'),
          for (final p in payouts)
            FactRow(
                '${shortDay(_date(p['createdAt']))}, ${_payouts[p['status']] ?? p['status']}',
                cfa(p['amount'] as num)),
          const Heading('Détail'),
          if (entries.isEmpty)
            const Text('Vos premières parts apparaîtront ici.',
                style: TextStyle(fontSize: 15, color: AppColors.textMedium)),
          for (final e in entries)
            FactRow(
                '${_kinds[e['kind']] ?? e['kind']}\n${shortDay(_date(e['createdAt']))}',
                '${(e['amount'] as num) > 0 ? '+' : ''}${cfa(e['amount'] as num)}'),
        ]);
  }
}

class _PayoutSheet extends StatefulWidget {
  final int amount;
  const _PayoutSheet({required this.amount});
  @override
  State<_PayoutSheet> createState() => _PayoutSheetState();
}

class _PayoutSheetState extends State<_PayoutSheet> {
  final _phone = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!isMobileMoney(_phone.text)) {
      setState(() => _error = 'Saisissez un numéro MTN ou Orange à 9 chiffres.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ApiService.post('/payments/payouts', {'phone': _phone.text});
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = PaymentService.message(e);
          _sending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
          top: false,
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Recevoir ${cfa(widget.amount)}',
                    style: const TextStyle(
                        fontSize: 24,
                        letterSpacing: -0.6,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark)),
                const SizedBox(height: 16),
                TextField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                        labelText: 'Numéro Mobile Money qui reçoit',
                        prefixText: '+237  ',
                        errorText: _error,
                        errorMaxLines: 3)),
                const SizedBox(height: 18),
                CustomButton(
                    text: 'Demander le versement',
                    isLoading: _sending,
                    onPressed: _send),
              ])));
}
