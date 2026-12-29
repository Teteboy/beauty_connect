import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../core/models/booking.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/booking_provider.dart';
import '../../../core/providers/notification_provider.dart';
import '../../../core/providers/service_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/ui.dart';
import '../../services/widgets/service_card.dart';
import '../widgets/categories_grid.dart';
import '../widgets/featured_services.dart';

/// Accueil client : le prochain rendez-vous d'abord, puis de quoi en prendre un autre.
class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});
  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() => Future.wait([
        context.read<ServiceProvider>().fetchServices(),
        context.read<BookingProvider>().fetchBookings(),
        context.read<NotificationProvider>().fetchNotifications(),
      ]);

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final next = context.watch<BookingProvider>().upcomingBookings.firstOrNull;
    final services = context.watch<ServiceProvider>();
    const side = EdgeInsets.symmetric(horizontal: 20);
    return Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
            child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 32),
                    children: [
                      Padding(
                          padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
                          child: Row(children: [
                            MyFace(user),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Text(
                                    user == null || user.firstName.isEmpty
                                        ? 'Bonjour'
                                        : 'Bonjour ${user.firstName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 24,
                                        letterSpacing: -0.8,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primaryDark))),
                            const _Bell(),
                          ])),
                      const SizedBox(height: 14),
                      Padding(padding: side, child: _Search()),
                      if (next != null)
                        Padding(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                            child: NextAppointment(booking: next)),
                      const SizedBox(height: 22),
                      const CategoriesGrid(),
                      if (services.isLoading && services.services.isEmpty)
                        const Padding(
                            padding: EdgeInsets.fromLTRB(20, 28, 20, 0),
                            child: Skeleton(height: 104, count: 4))
                      else if (services.error != null &&
                          services.services.isEmpty)
                        Padding(
                            padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                            child: EmptyView.failed(_load))
                      else if (services.services.isEmpty)
                        const Padding(
                            padding: EdgeInsets.fromLTRB(20, 28, 20, 0),
                            child: EmptyView(
                                title: 'Bientôt près de chez vous',
                                message:
                                    'Les premiers prestataires publient leurs services.'))
                      else ...[
                        const Padding(
                            padding: side, child: Heading('À découvrir')),
                        const FeaturedServices(),
                        Padding(
                            padding: side,
                            child: Heading('Toutes les prestations',
                                action: 'Tout voir',
                                onAction: () => context.go('/services'))),
                        Padding(
                            padding: side,
                            child: Column(children: [
                              for (final s in services.services.take(5))
                                ServiceCard(service: s)
                            ])),
                      ],
                    ]))));
  }
}

class _Search extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TextField(
      textInputAction: TextInputAction.search,
      onSubmitted: (q) => context.go(q.trim().isEmpty
          ? '/services'
          : '/services?search=${Uri.encodeComponent(q.trim())}'),
      style: const TextStyle(fontSize: 17),
      decoration: InputDecoration(
          hintText: 'Tresses, barbe, massage…',
          filled: true,
          fillColor: AppColors.navyBackground,
          prefixIcon: const Icon(LucideIcons.search, color: AppColors.primary),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide:
                  const BorderSide(color: AppColors.primary, width: 2))));
}

class _Bell extends StatelessWidget {
  const _Bell();
  @override
  Widget build(BuildContext context) {
    final unread = context.watch<NotificationProvider>().unreadCount;
    return IconButton(
        tooltip: unread > 0 ? '$unread notifications non lues' : 'Notifications',
        onPressed: () => context.push('/notifications'),
        icon: Badge(
            isLabelVisible: unread > 0,
            backgroundColor: AppColors.action,
            label: Text('$unread'),
            child: const Icon(LucideIcons.bell, color: AppColors.primaryDark)));
  }
}

/// Le prochain rendez-vous, avec ce qu'il reste à faire.
class NextAppointment extends StatelessWidget {
  final Booking booking;
  const NextAppointment({super.key, required this.booking});

  @override
  Widget build(BuildContext context) {
    final unpaid = booking.isUnpaid;
    return Material(
        color: unpaid ? AppColors.action : AppColors.primary,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => context.push(unpaid
                ? '/deposit/${booking.id}'
                : '/booking-detail/${booking.id}'),
            child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(children: [
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(
                            unpaid
                                ? 'Payez ${cfa(booking.feeAmount)} pour garder votre place'
                                : booking.isPending
                                    ? 'En attente de réponse'
                                    : 'Votre prochain rendez-vous',
                            style: const TextStyle(
                                fontSize: 15, color: Colors.white)),
                        const SizedBox(height: 6),
                        Text(whenIs(booking.dateTime),
                            style: const TextStyle(
                                fontSize: 24,
                                height: 1.15,
                                letterSpacing: -0.8,
                                fontWeight: FontWeight.w800,
                                color: Colors.white)),
                        const SizedBox(height: 6),
                        Text(
                            '${booking.serviceName}, ${booking.technicianName}',
                            style: const TextStyle(
                                fontSize: 15, color: Colors.white)),
                      ])),
                  const SizedBox(width: 12),
                  const Icon(LucideIcons.chevronRight, color: Colors.white),
                ]))));
  }
}
