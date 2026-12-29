import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/models/service.dart';
import '../../../core/providers/favorites_provider.dart';
import '../../../core/providers/service_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/ui.dart';
import '../../services/widgets/service_card.dart';

/// Les prestataires gardés par le client, retrouvés dans le catalogue.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    context.read<FavoritesProvider>().load();
    await context.read<ServiceProvider>().fetchServices();
  }

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<FavoritesProvider>();
    final catalogue = context.watch<ServiceProvider>();
    final people = <int, List<Service>>{};
    for (final s in catalogue.services) {
      if (favorites.isFavorite(s.technicianId)) {
        people.putIfAbsent(s.technicianId, () => []).add(s);
      }
    }
    return PageFrame(
        title: 'Mes favoris',
        fallback: '/profile',
        onRefresh: _load,
        children: [
          if (catalogue.isLoading && catalogue.services.isEmpty)
            const Skeleton(height: 220, count: 2)
          else if (catalogue.error != null && catalogue.services.isEmpty)
            EmptyView.failed(_load)
          else if (people.isEmpty)
            EmptyView(
                title: 'Aucun favori',
                message:
                    'Touchez le cœur d’un prestataire pour le retrouver ici.',
                action: 'Voir les prestations',
                onAction: () => context.go('/services')),
          for (final services in people.values) _person(services),
        ]);
  }

  Widget _person(List<Service> services) {
    final first = services.first;
    final person = first.technician;
    final cheapest =
        services.map((s) => s.price).reduce((a, b) => a < b ? a : b);
    final photo = services.map(Photo.of).whereType<String>().firstOrNull;
    return Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () =>
                context.push('/service-catalogue/${first.technicianId}'),
            child: Column(children: [
              Photo(photo,
                  label: ServiceCard.category(first.category),
                  height: 180,
                  width: double.infinity,
                  radius: 20),
              const SizedBox(height: 12),
              Row(children: [
                Face.of(person, radius: 24),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(person?.fullName ?? 'Prestataire',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark)),
                      Text('À partir de ${cfa(cheapest)}',
                          style: const TextStyle(
                              fontSize: 15, color: AppColors.textMedium)),
                    ])),
                Heart(technicianId: first.technicianId),
              ]),
            ])));
  }
}
