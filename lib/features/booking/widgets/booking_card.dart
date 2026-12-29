import 'package:flutter/material.dart';
import '../../../core/models/booking.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/photos.dart';
import '../../services/widgets/service_card.dart';

/// Un rendez-vous dans une liste. Le client voit la prestation, le prestataire
/// voit la personne.
class BookingCard extends StatelessWidget {
  final Booking booking;
  final bool isTechnician;
  final VoidCallback? onTap;
  const BookingCard(
      {super.key,
      required this.booking,
      this.isTechnician = false,
      this.onTap});

  static (String, Color) state(Booking b) => switch (b.status) {
        'pending' when b.isUnpaid => ('À payer', AppColors.action),
        'pending' => ('En attente', AppColors.action),
        'confirmed' => ('Confirmé', AppColors.primary),
        'completed' => ('Terminé', AppColors.success),
        _ when b.endedBy == 'no_show' => ('Absence', AppColors.textMedium),
        _ => ('Annulé', AppColors.textMedium),
      };

  @override
  Widget build(BuildContext context) {
    final service = booking.service;
    final (label, color) = state(booking);
    return InkWell(
        onTap: onTap,
        child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(children: [
              if (isTechnician)
                Face.of(booking.customer, radius: 30)
              else
                Photo(service == null ? null : Photo.of(service),
                    label: service == null
                        ? ''
                        : ServiceCard.category(service.category),
                    width: 76,
                    height: 84,
                    radius: 14),
              const SizedBox(width: 16),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(whenIs(booking.dateTime),
                        style: const TextStyle(
                            fontSize: 18,
                            height: 1.2,
                            letterSpacing: -0.4,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark)),
                    const SizedBox(height: 3),
                    Text(
                        '${booking.serviceName}, ${isTechnician ? booking.customerName : booking.technicianName}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15,
                            height: 1.35,
                            color: AppColors.textMedium)),
                    const SizedBox(height: 4),
                    Text(label,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: color)),
                  ])),
            ])));
  }
}
