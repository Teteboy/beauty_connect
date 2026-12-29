import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/models/booking.dart';
import '../../../core/providers/booking_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/ui.dart';

/// Dit ce que l'annulation coûte avant de la confirmer. Vrai si c'est annulé.
Future<bool> confirmCancel(BuildContext context, String bookingId,
    {required bool asProvider}) async {
  final provider = context.read<BookingProvider>();
  final booking = await provider.fetchBookingById(bookingId);
  if (!context.mounted) return false;
  if (booking == null) {
    showNote(context, 'Connexion impossible. Réessayez.', failed: true);
    return false;
  }
  final agreed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => _CancelSheet(booking: booking, asProvider: asProvider));
  if (agreed != true || !context.mounted) return false;
  final done = await provider.updateBookingStatus(bookingId, 'cancelled');
  if (!context.mounted) return done;
  showNote(context,
      done ? 'Réservation annulée.' : provider.error ?? 'Annulation impossible.',
      failed: !done);
  return done;
}

class _CancelSheet extends StatelessWidget {
  final Booking booking;
  final bool asProvider;
  const _CancelSheet({required this.booking, required this.asProvider});

  @override
  Widget build(BuildContext context) {
    final fee = cfa(booking.feeAmount);
    final String cost;
    if (booking.feeStatus != 'held') {
      cost = 'L’autre personne sera prévenue.';
    } else if (asProvider) {
      cost = 'Le client sera prévenu et ses $fee lui seront rendus.';
    } else if (booking.cancelRefundable) {
      cost = 'Vos $fee vous seront rendus.';
    } else {
      cost =
          'Le rendez-vous est dans moins de 24 heures : les $fee ne sont pas rendus.';
    }
    return SafeArea(
        top: false,
        child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Annuler ce rendez-vous ?',
                      style: TextStyle(
                          fontSize: 24,
                          letterSpacing: -0.6,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryDark)),
                  const SizedBox(height: 6),
                  Text('${booking.serviceName}, ${whenIs(booking.dateTime)}',
                      style: const TextStyle(
                          fontSize: 16, color: AppColors.textMedium)),
                  const SizedBox(height: 16),
                  Block(
                      attention: true,
                      child: Text(cost,
                          style: const TextStyle(
                              fontSize: 16,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textDark))),
                  const SizedBox(height: 18),
                  CustomButton(
                      text: 'Annuler le rendez-vous',
                      isDestructive: true,
                      onPressed: () => Navigator.of(context).pop(true)),
                  const SizedBox(height: 10),
                  CustomButton(
                      text: 'Le garder',
                      onPressed: () => Navigator.of(context).pop(false)),
                ])));
  }
}
