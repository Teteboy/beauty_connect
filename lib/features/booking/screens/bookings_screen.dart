import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/models/booking.dart';
import '../../../core/providers/booking_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/segments.dart';
import '../../../core/widgets/ui.dart';
import '../widgets/booking_card.dart';

/// Les rendez-vous du client.
class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});
  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => context.read<BookingProvider>().fetchBookings());
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BookingProvider>();
    final all = provider.customerBookings;
    final open = all.where((b) => b.isPending || b.isConfirmed).toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    final past = all.where((b) => !b.isPending && !b.isConfirmed).toList();
    final shown = _tab == 0 ? open : past;
    return Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
            child: RefreshIndicator(
                onRefresh: provider.fetchBookings,
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 32),
                    children: [
                      const PageTitle('Rendez-vous'),
                      Segments(
                          items: [('À venir', open.length), ('Passés', 0)],
                          selected: _tab,
                          onSelected: (i) => setState(() => _tab = i)),
                      Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                          child: provider.isLoading && all.isEmpty
                              ? const Skeleton(height: 96, count: 4)
                              : provider.error != null && all.isEmpty
                                  ? EmptyView.failed(provider.fetchBookings)
                                  : shown.isEmpty
                                      ? EmptyView(
                                          title: _tab == 0
                                              ? 'Aucun rendez-vous à venir'
                                              : 'Aucun rendez-vous passé',
                                          message: _tab == 0
                                              ? 'Choisissez une prestation et une heure libre.'
                                              : null,
                                          action: _tab == 0
                                              ? 'Trouver une prestation'
                                              : null,
                                          onAction: () =>
                                              context.go('/services'))
                                      : Column(children: [
                                          for (final b in shown) _row(b)
                                        ])),
                    ]))));
  }

  Widget _row(Booking b) => DecoratedBox(
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.divider))),
      child: BookingCard(
          booking: b,
          onTap: () async {
            await context
                .push(b.isUnpaid ? '/deposit/${b.id}' : '/booking-detail/${b.id}');
            if (mounted) context.read<BookingProvider>().fetchBookings();
          }));
}
