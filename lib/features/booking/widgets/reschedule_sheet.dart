import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/models/booking.dart';
import '../../../core/providers/booking_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/ui.dart';
import 'slot_picker.dart';

/// Déplacer une réservation vers une autre heure libre.
class RescheduleSheet extends StatefulWidget {
  final Booking booking;
  const RescheduleSheet({super.key, required this.booking});

  /// Vrai quand la réservation a été déplacée.
  static Future<bool?> show(BuildContext context, Booking booking) =>
      showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          backgroundColor: Colors.white,
          builder: (_) => RescheduleSheet(booking: booking));

  @override
  State<RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends State<RescheduleSheet> {
  DateTime? _slot;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final provider = context.read<BookingProvider>();
    final done = await provider.rescheduleBooking(widget.booking.id, _slot!);
    if (!mounted) return;
    if (done) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = provider.error ?? 'Changement impossible. Réessayez.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
      top: false,
      child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Choisir une autre heure',
                style: TextStyle(
                    fontSize: 24,
                    letterSpacing: -0.6,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark)),
            const SizedBox(height: 4),
            Text('Actuellement : ${whenIs(widget.booking.dateTime)}',
                style: const TextStyle(
                    fontSize: 15, color: AppColors.textMedium)),
            const SizedBox(height: 18),
            SlotPicker(
                technicianId: widget.booking.technicianId,
                serviceId: widget.booking.serviceId,
                selected: _slot,
                onSelected: (s) => setState(() => _slot = s)),
            if (_error != null)
              Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_error!,
                      style: const TextStyle(
                          color: AppColors.error,
                          fontWeight: FontWeight.w600))),
            CustomButton(
                text: _slot == null
                    ? 'Choisissez une heure'
                    : 'Déplacer : ${whenIs(_slot!)}',
                isLoading: _saving,
                onPressed: _slot == null ? null : _save),
          ])));
}
