import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/models/service.dart';
import '../../../core/providers/booking_provider.dart';
import '../../../core/providers/service_provider.dart';
import '../../../core/services/payment_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/ui.dart';
import '../widgets/slot_picker.dart';

/// Choisir une heure libre et réserver.
class BookingScreen extends StatefulWidget {
  final int serviceId;
  const BookingScreen({super.key, required this.serviceId});
  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final _notes = TextEditingController();
  Service? _service;
  PayConfig? _config;
  DateTime? _slot;
  bool _failed = false;
  bool _sending = false;
  int _reload = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    Service? service;
    try {
      service =
          await context.read<ServiceProvider>().fetchServiceById(widget.serviceId);
    } catch (_) {
      service = null;
    }
    PayConfig? config;
    try {
      config = await PaymentService.config();
    } catch (_) {
      // les frais seront annoncés à l'étape de paiement
    }
    if (!mounted) return;
    setState(() {
      _service = service;
      _config = config;
      _failed = service == null;
    });
  }

  Future<void> _book() async {
    final slot = _slot;
    if (slot == null || _sending) return;
    setState(() => _sending = true);
    final provider = context.read<BookingProvider>();
    final note = _notes.text.trim();
    final booking = await provider.createBooking(
        serviceId: widget.serviceId,
        dateTime: slot,
        notes: note.isEmpty ? null : note);
    if (!mounted) return;
    setState(() => _sending = false);
    if (booking == null) {
      showNote(context, provider.error ?? 'Réservation impossible. Réessayez.',
          failed: true);
      setState(() {
        _slot = null;
        _reload++; // l'heure vient peut-être d'être prise
      });
      return;
    }
    HapticFeedback.lightImpact();
    // le même écran demande le paiement, ou confirme quand il n'y a rien à payer
    context.go('/deposit/${booking.id}');
  }

  @override
  Widget build(BuildContext context) {
    final service = _service;
    if (service == null) {
      return PageFrame(title: 'Réserver', fallback: '/services', children: [
        _failed ? EmptyView.failed(_load) : const Skeleton(height: 120, count: 3)
      ]);
    }
    final config = _config;
    final fee = config != null && config.enabled && service.price >= config.fee
        ? config.fee
        : 0;
    final slot = _slot;
    return PageFrame(
        title: 'Réserver',
        fallback: '/service/${service.id}',
        action: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(
                child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 160),
                    layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...previous, if (current != null) current]),
                    child: Text(slot == null ? 'Choisissez une heure' : whenIs(slot),
                        key: ValueKey(slot),
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: slot == null
                                ? AppColors.textLight
                                : AppColors.primaryDark)))),
            const SizedBox(width: 12),
            Text(cfa(service.price),
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark)),
          ]),
          if (fee > 0)
            Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                        'Dont ${cfa(fee)} maintenant pour garder votre place',
                        style: const TextStyle(
                            fontSize: 14, color: AppColors.textMedium)))),
          const SizedBox(height: 12),
          CustomButton(
              text: 'Réserver cette heure',
              isLoading: _sending,
              onPressed: slot == null ? null : _book),
        ]),
        children: [
          Text(service.name,
              style: const TextStyle(
                  fontSize: 26,
                  height: 1.15,
                  letterSpacing: -0.8,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark)),
          const SizedBox(height: 4),
          Text(
              '${service.technician?.fullName ?? ''}, ${service.durationMinutes} min',
              style:
                  const TextStyle(fontSize: 16, color: AppColors.textMedium)),
          const Heading('Quand ?'),
          SlotPicker(
              key: ValueKey(_reload),
              technicianId: service.technicianId,
              serviceId: service.id,
              selected: slot,
              onSelected: (s) => setState(() => _slot = s)),
          const Heading('Un message pour le prestataire'),
          TextField(
              controller: _notes,
              maxLines: 3,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                  counterText: '', hintText: 'Facultatif')),
        ]);
  }
}
