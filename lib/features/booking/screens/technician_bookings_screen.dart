import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../core/models/booking.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/booking_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/segments.dart';
import '../../../core/widgets/ui.dart';
import '../widgets/booking_card.dart';
import '../widgets/cancel_sheet.dart';

/// L'agenda du prestataire : à accepter, à venir jour par jour, passé.
class TechnicianBookingsScreen extends StatefulWidget {
  const TechnicianBookingsScreen({super.key});
  @override
  State<TechnicianBookingsScreen> createState() =>
      _TechnicianBookingsScreenState();
}

class _TechnicianBookingsScreenState extends State<TechnicianBookingsScreen> {
  /// null tant que la personne n'a pas choisi : on ouvre là où il y a à faire.
  int? _tab;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final user = context.read<AuthProvider>().user;
    if (user != null) {
      await context.read<BookingProvider>().fetchTechnicianBookings(user.id);
    }
  }

  Future<void> _accept(Booking b) async {
    final provider = context.read<BookingProvider>();
    final ok = await provider.updateBookingStatus(b.id, 'confirmed');
    if (!mounted) return;
    showNote(
        context, ok ? 'Rendez-vous confirmé.' : provider.error ?? 'Impossible.',
        failed: !ok);
    _load();
  }

  Future<void> _refuse(Booking b) async {
    if (await confirmCancel(context, b.id, asProvider: true)) _load();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BookingProvider>();
    final all = provider.technicianBookings;
    // le client n'a pas fini de payer : rien à accepter encore
    final requests =
        provider.pendingBookings.where((b) => !b.isUnpaid).toList();
    final planned = all.where((b) => b.isConfirmed).toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    final past = all.where((b) => b.isCompleted || b.isCancelled).toList()
      ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    final tab = _tab ?? (requests.isNotEmpty ? 0 : 1);
    final shown = [requests, planned, past][tab];
    return Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
            child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 32),
                    children: [
                      PageTitle('Agenda',
                          action: IconButton(
                              tooltip: 'Mes horaires',
                              onPressed: () => context.push('/availability'),
                              icon: const Icon(LucideIcons.calendarClock,
                                  color: AppColors.primaryDark))),
                      Segments(
                          items: [
                            ('À accepter', requests.length),
                            ('À venir', planned.length),
                            ('Passés', 0)
                          ],
                          selected: tab,
                          onSelected: (i) => setState(() => _tab = i)),
                      Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                          child: provider.isLoading && all.isEmpty
                              ? const Skeleton(height: 84, count: 5)
                              : provider.error != null && all.isEmpty
                                  ? EmptyView.failed(_load)
                                  : shown.isEmpty
                                      ? EmptyView(
                                          title: const [
                                            'Aucune demande en attente',
                                            'Aucun rendez-vous à venir',
                                            'Aucun rendez-vous passé'
                                          ][tab],
                                          message: tab == 2
                                              ? null
                                              : 'Les clients réservent pendant vos heures d’ouverture.')
                                      : Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: _rows(shown, tab))),
                    ]))));
  }

  List<Widget> _rows(List<Booking> bookings, int tab) {
    final rows = <Widget>[];
    String? day;
    for (final b in bookings) {
      final current = longDay(b.dateTime);
      if (tab == 1 && current != day) {
        rows.add(Heading(whenIs(b.dateTime).split(' à ').first));
        day = current;
      }
      rows.add(DecoratedBox(
          decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.divider))),
          child: Column(children: [
            BookingCard(
                booking: b,
                isTechnician: true,
                onTap: () async {
                  await context.push('/booking-detail/${b.id}');
                  if (mounted) _load();
                }),
            if (tab == 0)
              Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Row(children: [
                    Expanded(
                        child: CustomButton(
                            text: 'Refuser',
                            isOutlined: true,
                            height: 48,
                            padding: EdgeInsets.zero,
                            onPressed: () => _refuse(b))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: CustomButton(
                            text: 'Accepter',
                            height: 48,
                            padding: EdgeInsets.zero,
                            onPressed: () => _accept(b))),
                  ])),
          ])));
    }
    return rows;
  }
}
