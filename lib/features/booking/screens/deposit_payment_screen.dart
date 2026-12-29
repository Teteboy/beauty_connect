import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../core/models/booking.dart';
import '../../../core/providers/booking_provider.dart';
import '../../../core/services/payment_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/ui.dart';
import '../../payment/widgets/phone_payment.dart';

/// Payer les frais qui gardent la place.
class DepositPaymentScreen extends StatefulWidget {
  final String bookingId;
  const DepositPaymentScreen({super.key, required this.bookingId});
  @override
  State<DepositPaymentScreen> createState() => _DepositPaymentScreenState();
}

class _DepositPaymentScreenState extends State<DepositPaymentScreen> {
  Booking? _booking;
  Payment? _pending;
  bool _failed = false;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _load();
    _clock = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final booking =
        await context.read<BookingProvider>().fetchBookingById(widget.bookingId);
    Payment? pending;
    try {
      pending = (await PaymentService.list())
          .where((p) => p.bookingId == widget.bookingId && p.isPending)
          .firstOrNull;
    } catch (_) {
      // sans cette liste on peut quand même payer ; le serveur refuse un doublon
    }
    if (!mounted) return;
    setState(() {
      _booking = booking;
      _pending = pending;
      _failed = booking == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final booking = _booking;
    if (_failed || booking == null) {
      return PageFrame(title: 'Garder votre place', children: [
        _failed ? EmptyView.failed(_load) : const Skeleton(height: 180, count: 2)
      ]);
    }
    if (!booking.isUnpaid) return _result(booking);
    final left = booking.expiresAt?.difference(DateTime.now()).inMinutes;
    final late = left != null && left < 0;
    return PageFrame(
        title: 'Garder votre place',
        fallback: '/booking-detail/${booking.id}',
        children: [
          Text(whenIs(booking.dateTime),
              style: const TextStyle(
                  fontSize: 28,
                  height: 1.15,
                  letterSpacing: -0.9,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark)),
          const SizedBox(height: 6),
          Text('${booking.serviceName}, ${booking.technicianName}',
              style:
                  const TextStyle(fontSize: 16, color: AppColors.textMedium)),
          const SizedBox(height: 20),
          Block(
              child: Column(children: [
            FactRow('Prix', cfa(booking.price)),
            FactRow('À payer maintenant', cfa(booking.feeAmount),
                strong: true),
            FactRow('À régler sur place',
                cfa(booking.price - booking.feeAmount)),
          ])),
          const SizedBox(height: 12),
          Text(
              late
                  ? 'Le délai de paiement est passé. Choisissez une nouvelle heure.'
                  : 'Rendus si vous annulez plus de 24 heures avant.${left == null ? '' : ' Il vous reste ${left + 1} min pour payer.'}',
              style:
                  const TextStyle(fontSize: 14, color: AppColors.textMedium)),
          const SizedBox(height: 26),
          if (late)
            CustomButton(
                text: 'Choisir une nouvelle heure',
                onPressed: () =>
                    context.go('/create-booking/${booking.serviceId}'))
          else
            PhonePayment(
                amount: booking.feeAmount,
                pending: _pending,
                pay: (phone) =>
                    PaymentService.payBookingFee(booking.id, phone),
                onPaid: _load),
        ]);
  }

  Widget _result(Booking booking) {
    final confirmed = booking.isConfirmed;
    final cancelled = booking.isCancelled;
    return PageFrame(title: '', fallback: '/my-bookings', children: [
      const SizedBox(height: 40),
      Icon(cancelled ? LucideIcons.clockAlert : LucideIcons.circleCheck,
          size: 64, color: cancelled ? AppColors.action : AppColors.success),
      const SizedBox(height: 20),
      Text(
          cancelled
              ? 'La réservation a expiré'
              : confirmed
                  ? 'C’est réservé'
                  : 'Demande envoyée',
          textAlign: TextAlign.center,
          style: const TextStyle(
              fontSize: 32,
              letterSpacing: -1,
              fontWeight: FontWeight.w800,
              color: AppColors.primaryDark)),
      const SizedBox(height: 8),
      Text(
          cancelled
              ? 'Si un paiement est passé trop tard, il vous sera rendu.'
              : confirmed
                  ? '${whenIs(booking.dateTime)}, avec ${booking.technicianName}.'
                  : '${booking.technicianName} doit encore accepter. Nous vous préviendrons.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, color: AppColors.textMedium)),
      const SizedBox(height: 32),
      CustomButton(
          text: 'Voir la réservation',
          onPressed: () => context.go('/booking-detail/${booking.id}')),
    ]);
  }
}
