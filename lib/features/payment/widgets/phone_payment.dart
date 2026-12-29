import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/services/payment_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/custom_button.dart';

/// Demande un numéro, lance le paiement, puis attend la confirmation sur le téléphone.
class PhonePayment extends StatefulWidget {
  final int amount;
  final Future<Payment> Function(String phone) pay;
  final VoidCallback onPaid;

  /// Un paiement déjà lancé (l'écran a été fermé puis rouvert).
  final Payment? pending;
  const PhonePayment(
      {super.key,
      required this.amount,
      required this.pay,
      required this.onPaid,
      this.pending});

  @override
  State<PhonePayment> createState() => _PhonePaymentState();
}

class _PhonePaymentState extends State<PhonePayment> {
  final _phone = TextEditingController();
  Payment? _payment;
  Timer? _timer;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.pending != null) _follow(widget.pending!);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    super.dispose();
  }

  void _follow(Payment payment) {
    _payment = payment;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _check());
  }

  Future<void> _check() async {
    final waiting = _payment;
    if (waiting == null) return;
    final Payment now;
    try {
      now = await PaymentService.find(waiting.id);
    } catch (_) {
      return; // réseau instable : on réessaie dans trois secondes
    }
    if (!mounted || now.isPending || _payment == null) return;
    _timer?.cancel();
    if (now.isFailed) {
      setState(() {
        _payment = null;
        _error = now.problem ?? 'Le paiement n’a pas abouti.';
      });
    } else {
      _payment = null;
      HapticFeedback.mediumImpact();
      widget.onPaid();
    }
  }

  Future<void> _pay() async {
    if (!isMobileMoney(_phone.text)) {
      setState(() => _error = 'Saisissez un numéro MTN ou Orange à 9 chiffres.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final payment = await widget.pay(_phone.text);
      if (mounted) setState(() => _follow(payment));
    } catch (e) {
      if (mounted) setState(() => _error = PaymentService.message(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_payment != null) {
      return Semantics(
          liveRegion: true,
          child: const Column(children: [
            SizedBox(height: 28),
            Icon(LucideIcons.smartphone, size: 56, color: AppColors.primary),
            SizedBox(height: 18),
            Text('Confirmez sur votre téléphone',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 22,
                    letterSpacing: -0.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark)),
            SizedBox(height: 6),
            Text(
                'Tapez votre code Mobile Money. Cet écran se met à jour tout seul.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: AppColors.textMedium)),
            SizedBox(height: 22),
            SizedBox(
                width: 120,
                child: LinearProgressIndicator(
                    color: AppColors.primary,
                    backgroundColor: AppColors.navyBackground)),
            SizedBox(height: 28),
          ]));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Numéro MTN ou Orange',
          style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryDark)),
      const SizedBox(height: 8),
      TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumberNational],
          onSubmitted: (_) => _pay(),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
              prefixIcon: const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 8, 0),
                  child: Text('+237',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMedium))),
              prefixIconConstraints: const BoxConstraints(),
              hintText: '6 77 12 34 56',
              errorText: _error,
              errorMaxLines: 3)),
      const SizedBox(height: 18),
      CustomButton(
          text: 'Payer ${cfa(widget.amount)}',
          isLoading: _sending,
          onPressed: _pay),
    ]);
  }
}
