import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/models/booking.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/booking_provider.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/payment_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/ui.dart';
import '../../dispute/screens/dispute_screen.dart';
import '../widgets/cancel_sheet.dart';
import '../widgets/reschedule_sheet.dart';

/// Un rendez-vous : où il en est, et la seule chose à faire maintenant.
class BookingDetailScreen extends StatefulWidget {
  final String bookingId;
  const BookingDetailScreen({super.key, required this.bookingId});
  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  Booking? _booking;
  bool _failed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final booking = await context
        .read<BookingProvider>()
        .fetchBookingById(widget.bookingId);
    if (!mounted) return;
    setState(() {
      _booking = booking ?? _booking;
      _failed = booking == null;
    });
  }

  Future<void> _set(String status, String done, {bool noShow = false}) async {
    setState(() => _busy = true);
    final provider = context.read<BookingProvider>();
    final ok = await provider.updateBookingStatus(widget.bookingId, status,
        noShow: noShow);
    if (!mounted) return;
    setState(() => _busy = false);
    showNote(context, ok ? done : provider.error ?? 'Changement impossible.',
        failed: !ok);
    _load();
  }

  Future<void> _cancel(bool asProvider) async {
    if (await confirmCancel(context, widget.bookingId, asProvider: asProvider)) {
      _load();
    }
  }

  Future<void> _call() async {
    try {
      final answer =
          await ApiService.get('/calls/booking/${widget.bookingId}');
      await launchUrl(Uri.parse(answer['url'].toString()),
          mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) showNote(context, PaymentService.message(e), failed: true);
    }
  }

  Future<void> _dispute({Map<String, dynamic>? answering}) async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => DisputeScreen(
            bookingId: widget.bookingId,
            disputeId: answering?['id']?.toString(),
            statement: answering?['statement']?.toString())));
    _load();
  }

  static const _titles = {
    'pending': 'En attente',
    'confirmed': 'Confirmé',
    'completed': 'Terminé',
    'cancelled': 'Annulé',
  };

  static const _fees = {
    'unpaid': 'À payer',
    'held': 'Payés',
    'settled': 'Payés',
    'refund_due': 'Remboursement en préparation',
    'refunded': 'Remboursés',
  };

  @override
  Widget build(BuildContext context) {
    final asProvider =
        context.watch<AuthProvider>().user?.role == 'technician';
    final back = asProvider ? '/technician-bookings' : '/my-bookings';
    final b = _booking;
    if (b == null) {
      return PageFrame(title: 'Rendez-vous', fallback: back, children: [
        _failed ? EmptyView.failed(_load) : const Skeleton(height: 110, count: 4)
      ]);
    }
    final person = asProvider ? b.customer : b.technician;
    final open = b.isPending || b.isConfirmed;
    final started = !b.dateTime.isAfter(DateTime.now());
    return PageFrame(
        title: 'Rendez-vous',
        fallback: back,
        onRefresh: _load,
        action: _action(b, asProvider, started),
        children: [
          Text(
              b.endedBy == 'no_show'
                  ? 'Absence signalée'
                  : _titles[b.status] ?? b.status,
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: b.isPending
                      ? AppColors.action
                      : b.isCompleted
                          ? AppColors.success
                          : b.isCancelled
                              ? AppColors.textLight
                              : AppColors.primary)),
          const SizedBox(height: 4),
          Text(whenIs(b.dateTime),
              style: const TextStyle(
                  fontSize: 32,
                  height: 1.1,
                  letterSpacing: -1.2,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark)),
          const SizedBox(height: 8),
          Text(
              '${b.serviceName}${b.service == null ? '' : ', ${b.service!.durationMinutes} min'}',
              style:
                  const TextStyle(fontSize: 17, color: AppColors.textMedium)),
          const SizedBox(height: 22),
          ..._news(b, asProvider),
          if (person != null)
            Row(children: [
              CircleAvatar(
                  radius: 27,
                  backgroundColor: AppColors.navyBackground,
                  foregroundImage: person.profileImage?.isNotEmpty == true
                      ? NetworkImage(person.profileImage!)
                      : null,
                  child: Text(person.initials,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary))),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(person.fullName,
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark)),
                    if (person.location?.isNotEmpty == true)
                      Text(person.location!,
                          style: const TextStyle(
                              fontSize: 15, color: AppColors.textMedium)),
                  ])),
              if (b.isConfirmed && person.phone?.isNotEmpty == true)
                IconButton.filledTonal(
                    tooltip: 'Appeler',
                    onPressed: () =>
                        launchUrl(Uri(scheme: 'tel', path: person.phone)),
                    icon: const Icon(LucideIcons.phone)),
              const SizedBox(width: 4),
              IconButton.filledTonal(
                  tooltip: 'Écrire',
                  onPressed: () => context.push('/chat/${person.id}'),
                  icon: const Icon(LucideIcons.messageCircle)),
            ]),
          const Heading('Paiement'),
          FactRow('Prix', cfa(b.price)),
          if (b.feeAmount > 0) ...[
            FactRow('Frais de réservation',
                '${cfa(b.feeAmount)}\n${_fees[b.feeStatus] ?? ''}'),
            if (open)
              FactRow('À régler sur place', cfa(b.price - b.feeAmount)),
          ],
          if (b.notes?.isNotEmpty == true) ...[
            const Heading('Message'),
            Text(b.notes!, style: const TextStyle(fontSize: 16, height: 1.5)),
          ],
          const SizedBox(height: 20),
          const Divider(),
          if (open && !started && !b.isUnpaid)
            _link(LucideIcons.calendarClock, 'Choisir une autre heure',
                () async {
              if (await RescheduleSheet.show(context, b) == true && mounted) {
                showNote(context, 'Rendez-vous déplacé.');
                _load();
              }
            }),
          if (b.isConfirmed)
            _link(LucideIcons.video, 'Appel vidéo', _call),
          if (b.canDispute)
            _link(LucideIcons.scale, 'Contester ce rendez-vous',
                () => _dispute()),
          if (asProvider && b.isConfirmed && started)
            _link(
                LucideIcons.userX,
                'Le client n’est pas venu',
                () => _set('cancelled', 'Absence signalée. 250 CFA vous reviennent.',
                    noShow: true)),
          if (open && !(asProvider && b.isPending))
            _link(LucideIcons.circleX, 'Annuler', () => _cancel(asProvider),
                risk: true),
        ]);
  }

  /// Ce qui a changé et mérite d'être lu avant le reste.
  List<Widget> _news(Booking b, bool asProvider) {
    final dispute = b.dispute;
    if (dispute == null) return const [];
    final status = dispute['status'];
    final mustAnswer =
        asProvider && status == 'open' && dispute['answer'] == null;
    return [
      Block(
          attention: mustAnswer,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                status == 'open'
                    ? 'Contestation en cours'
                    : 'Contestation terminée',
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark)),
            const SizedBox(height: 4),
            Text(
                status == 'open'
                    ? mustAnswer
                        ? 'Le client conteste ce rendez-vous. Donnez votre version avant la décision.'
                        : 'Notre équipe lit les deux versions et va décider.'
                    : dispute['resolution']?.toString() ?? '',
                style: const TextStyle(fontSize: 15, height: 1.4)),
            if (mustAnswer) ...[
              const SizedBox(height: 14),
              CustomButton(
                  text: 'Donner ma version',
                  onPressed: () => _dispute(answering: dispute))
            ],
          ])),
      const SizedBox(height: 22),
    ];
  }

  Widget? _action(Booking b, bool asProvider, bool started) {
    if (!asProvider) {
      if (b.isUnpaid) {
        return CustomButton(
            text: 'Payer ${cfa(b.feeAmount)} pour garder la place',
            onPressed: () async {
              await context.push('/deposit/${b.id}');
              if (mounted) _load();
            });
      }
      if (b.isCompleted) {
        return CustomButton(
            text: 'Donner un avis',
            onPressed: () => context.push('/review/${b.id}'));
      }
      return null;
    }
    if (b.isPending && !b.isUnpaid) {
      return Row(children: [
        Expanded(
            child: CustomButton(
                text: 'Refuser',
                isOutlined: true,
                onPressed: _busy ? null : () => _cancel(true))),
        const SizedBox(width: 12),
        Expanded(
            child: CustomButton(
                text: 'Accepter',
                isLoading: _busy,
                onPressed: () => _set('confirmed', 'Rendez-vous confirmé.'))),
      ]);
    }
    if (b.isConfirmed && started) {
      return CustomButton(
          text: 'La prestation est faite',
          isLoading: _busy,
          onPressed: () => _set('completed', 'Rendez-vous terminé.'));
    }
    return null;
  }

  Widget _link(IconData icon, String label, VoidCallback onTap,
          {bool risk = false}) =>
      InkWell(
          onTap: onTap,
          child: Container(
              constraints: const BoxConstraints(minHeight: 54),
              child: Row(children: [
                Icon(icon,
                    size: 21,
                    color: risk ? AppColors.error : AppColors.primary),
                const SizedBox(width: 14),
                Expanded(
                    child: Text(label,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color:
                                risk ? AppColors.error : AppColors.textDark))),
              ])));
}
