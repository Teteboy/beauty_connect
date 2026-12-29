import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/models/booking.dart';
import '../../../core/providers/booking_provider.dart';
import '../../../core/providers/review_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/navigation.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/custom_text_field.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/ui.dart';

/// Donner son avis sur un rendez-vous terminé.
class ReviewScreen extends StatefulWidget {
  final String bookingId;
  const ReviewScreen({super.key, required this.bookingId});
  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  static const _words = ['Décevant', 'Moyen', 'Bien', 'Très bien', 'Parfait'];
  final _comment = TextEditingController();
  Booking? _booking;
  int _rating = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final booking = await context
          .read<BookingProvider>()
          .fetchBookingById(widget.bookingId);
      if (mounted) setState(() => _booking = booking);
    });
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    FocusScope.of(context).unfocus();
    final provider = context.read<ReviewProvider>();
    final ok = await provider.createReview(
        bookingId: widget.bookingId,
        rating: _rating,
        comment: _comment.text.trim());
    if (!mounted) return;
    showNote(context, ok ? 'Avis publié.' : 'L’avis n’a pas été publié.',
        failed: !ok);
    if (ok) safePop(context, fallback: '/bookings');
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<ReviewProvider>().isLoading;
    final b = _booking;
    return PageFrame(
        title: 'Votre avis',
        fallback: '/bookings',
        action: CustomButton(
            text: 'Publier',
            isLoading: busy,
            onPressed: _rating == 0 || busy ? null : _publish),
        children: [
          if (b != null)
            Row(children: [
              Face.of(b.technician, radius: 30),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(b.technicianName,
                        style: const TextStyle(
                            fontSize: 18,
                            letterSpacing: -0.4,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark)),
                    Text('${b.serviceName}, ${shortDay(b.dateTime)}',
                        style: const TextStyle(
                            fontSize: 15, color: AppColors.textMedium)),
                  ])),
            ])
          else
            const Skeleton(height: 60),
          const SizedBox(height: 32),
          Row(children: [
            for (var i = 1; i <= 5; i++)
              Expanded(
                  child: Semantics(
                      button: true,
                      selected: i == _rating,
                      label: '$i sur 5, ${_words[i - 1]}',
                      excludeSemantics: true,
                      child: InkResponse(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _rating = i);
                          },
                          child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Icon(
                                  i <= _rating
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  size: 52,
                                  color: i <= _rating
                                      ? AppColors.accent
                                      : AppColors.textLight))))),
          ]),
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                  _rating == 0 ? 'Touchez une étoile' : _words[_rating - 1],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark))),
          CustomTextField(
              controller: _comment,
              label: 'Un mot pour les autres clients (facultatif)',
              maxLines: 5,
              inputFormatters: [LengthLimitingTextInputFormatter(500)]),
          const SizedBox(height: 12),
          const Text('Votre prénom sera affiché avec l’avis.',
              style: TextStyle(fontSize: 15, color: AppColors.textMedium)),
        ]);
  }
}
