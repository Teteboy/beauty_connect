import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../core/models/booking.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/booking_provider.dart';
import '../../../core/providers/notification_provider.dart';
import '../../../core/providers/service_provider.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/ui.dart';

/// Accueil prestataire : la journée, ce qui attend une réponse, l'argent.
class TechnicianHomeScreen extends StatefulWidget {
  const TechnicianHomeScreen({super.key});
  @override
  State<TechnicianHomeScreen> createState() => _TechnicianHomeScreenState();
}

class _TechnicianHomeScreenState extends State<TechnicianHomeScreen> {
  int? _available;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    await Future.wait([
      context.read<ServiceProvider>().loadMyServices(),
      context.read<BookingProvider>().fetchTechnicianBookings(user.id),
      context.read<NotificationProvider>().fetchNotifications(),
      ApiService.get('/payments/earnings').then((data) {
        if (mounted) {
          setState(() => _available = (data['available'] as num).toInt());
        }
      }).catchError((_) {}),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final bookings = context.watch<BookingProvider>();
    final services = context.watch<ServiceProvider>();
    final unread = context.watch<NotificationProvider>().unreadCount;
    final now = DateTime.now();
    final today = bookings.todayBookings.where((b) => !b.isCancelled).toList();
    // tant que le client n'a pas payé, il n'y a rien à décider
    final requests =
        bookings.pendingBookings.where((b) => !b.isUnpaid).toList();
    final next = bookings.technicianBookings
        .where((b) => b.isConfirmed && b.dateTime.isAfter(now))
        .toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    final loading = bookings.isLoading && bookings.technicianBookings.isEmpty;

    return Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
            child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
                    children: [
                      Row(children: [
                        MyFace(context.watch<AuthProvider>().user),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Text(
                                loading
                                    ? 'Votre journée'
                                    : switch (today.length) {
                                        0 => 'Rien de prévu aujourd’hui',
                                        1 => 'Un rendez-vous aujourd’hui',
                                        final n =>
                                          '$n rendez-vous aujourd’hui',
                                      },
                                style: const TextStyle(
                                    fontSize: 24,
                                    height: 1.12,
                                    letterSpacing: -0.8,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryDark))),
                        IconButton(
                            tooltip: 'Notifications',
                            onPressed: () => context.push('/notifications'),
                            icon: Badge(
                                isLabelVisible: unread > 0,
                                backgroundColor: AppColors.action,
                                label: Text('$unread'),
                                child: const Icon(LucideIcons.bell,
                                    color: AppColors.primaryDark))),
                      ]),
                      const SizedBox(height: 18),
                      if (loading)
                        const Skeleton(height: 76, count: 4)
                      else if (bookings.error != null &&
                          bookings.technicianBookings.isEmpty)
                        EmptyView.failed(_load)
                      else ...[
                        if (requests.isNotEmpty) ...[
                          Block(
                              attention: true,
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                        requests.length == 1
                                            ? 'Une demande attend votre réponse'
                                            : '${requests.length} demandes attendent votre réponse',
                                        style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primaryDark)),
                                    for (final b in requests.take(3))
                                      _line(b, whenIs(b.dateTime)),
                                  ])),
                          const SizedBox(height: 14),
                        ],
                        for (final b in today) _agenda(b, now),
                        if (today.isEmpty && next.isNotEmpty) ...[
                          const Text('Prochain rendez-vous',
                              style: TextStyle(
                                  fontSize: 15, color: AppColors.textMedium)),
                          _line(next.first, whenIs(next.first.dateTime)),
                        ],
                        if (today.isEmpty && next.isEmpty)
                          EmptyView(
                              title: services.myServices.isEmpty
                                  ? 'Publiez votre première prestation'
                                  : 'Votre agenda est ouvert',
                              message: services.myServices.isEmpty
                                  ? 'Un nom, un prix et une durée suffisent pour recevoir des réservations.'
                                  : 'Vérifiez vos horaires pour que les clients voient vos heures libres.',
                              action: services.myServices.isEmpty
                                  ? 'Ajouter une prestation'
                                  : 'Voir mes horaires',
                              onAction: () => context.push(
                                  services.myServices.isEmpty
                                      ? '/add-service'
                                      : '/availability')),
                      ],
                      const SizedBox(height: 26),
                      Material(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(20),
                          child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () => context.push('/earnings'),
                              child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Row(children: [
                                    const Expanded(
                                        child: Text('Gains disponibles',
                                            style: TextStyle(
                                                fontSize: 16,
                                                color: Colors.white))),
                                    Text(
                                        _available == null
                                            ? '…'
                                            : cfa(_available!),
                                        style: const TextStyle(
                                            fontSize: 24,
                                            letterSpacing: -0.8,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white)),
                                    const SizedBox(width: 8),
                                    const Icon(LucideIcons.chevronRight,
                                        color: Colors.white, size: 20),
                                  ])))),
                      const SizedBox(height: 18),
                      if (user?.isVerified != true)
                        _link(LucideIcons.badgeCheck, 'Faire vérifier mon profil',
                            '/verification'),
                      _link(LucideIcons.calendarClock, 'Mes horaires',
                          '/availability'),
                      _link(LucideIcons.scissors, 'Mes prestations',
                          '/my-services'),
                      _link(LucideIcons.chartNoAxesColumn, 'Mes statistiques',
                          '/analytics'),
                      _link(LucideIcons.creditCard, 'Ma formule',
                          '/subscription'),
                    ]))));
  }

  /// Une ligne de la journée, l'heure en repère à gauche.
  Widget _agenda(Booking b, DateTime now) {
    final end = b.dateTime
        .add(Duration(minutes: b.service?.durationMinutes ?? 60));
    final current = !b.dateTime.isAfter(now) && end.isAfter(now);
    final past = !end.isAfter(now);
    return InkWell(
        onTap: () => context.push('/booking-detail/${b.id}'),
        child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child:
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                  width: 62,
                  child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(hour(b.dateTime),
                          style: TextStyle(
                              fontSize: 18,
                              letterSpacing: -0.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                              color: past
                                  ? AppColors.textLight
                                  : AppColors.primaryDark)))),
              Expanded(
                  child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                          color: current
                              ? AppColors.primary
                              : AppColors.navyBackground,
                          borderRadius: BorderRadius.circular(14)),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(b.customerName,
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: current
                                        ? Colors.white
                                        : AppColors.textDark)),
                            Text(
                                b.isConfirmed && past
                                    ? '${b.serviceName}. À clôturer'
                                    : '${b.serviceName}, jusqu’à ${hour(end)}',
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: b.isConfirmed && past
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: current
                                        ? Colors.white
                                        : b.isConfirmed && past
                                            ? AppColors.action
                                            : AppColors.textMedium)),
                          ]))),
            ])));
  }

  Widget _line(Booking b, String title) => InkWell(
      onTap: () => context.push('/booking-detail/${b.id}'),
      child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark)),
                  Text('${b.customerName}, ${b.serviceName}',
                      style: const TextStyle(
                          fontSize: 15, color: AppColors.textMedium)),
                ])),
            const Icon(LucideIcons.chevronRight,
                size: 20, color: AppColors.primary),
          ])));

  Widget _link(IconData icon, String label, String path) => InkWell(
      onTap: () => context.push(path),
      child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.divider))),
          child: Row(children: [
            Icon(icon, size: 21, color: AppColors.primary),
            const SizedBox(width: 14),
            Expanded(
                child: Text(label,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textDark))),
            const Icon(LucideIcons.chevronRight,
                size: 18, color: AppColors.textLight),
          ])));
}
