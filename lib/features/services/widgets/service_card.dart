import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../core/models/service.dart';
import '../../../core/providers/favorites_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/photos.dart';

/// Une prestation dans une liste : la photo d'abord.
class ServiceCard extends StatelessWidget {
  final Service service;
  const ServiceCard({super.key, required this.service});

  static String price(num value) => cfa(value);
  static String category(String value) =>
      const {
        'Hair': 'Coiffure',
        'Nails': 'Ongles',
        'Makeup': 'Maquillage',
        'Skin': 'Soins',
        'Skincare': 'Soins',
        'Eyebrows': 'Sourcils',
        'Eyelashes': 'Cils',
        'Other': 'Autres soins',
        'Barber': 'Barbier',
        'Tattoo': 'Tatouage',
        'Wellness': 'Bien-être'
      }[value] ??
      value;

  static String rating(Service s) => s.technician?.ratingAvg == null
      ? 'Pas encore d’avis'
      : '${s.technician!.ratingAvg!.toStringAsFixed(1).replaceAll('.', ',')} (${s.technician!.reviewsCount})';

  @override
  Widget build(BuildContext context) {
    final person = service.technician;
    return InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.push('/service/${service.id}'),
        child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              Photo(Photo.of(service),
                  label: category(service.category), width: 104, height: 112),
              const SizedBox(width: 16),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(service.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 17,
                            height: 1.2,
                            letterSpacing: -0.3,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark)),
                    const SizedBox(height: 3),
                    Text(
                        [
                          person?.fullName,
                          if (person?.location?.isNotEmpty == true)
                            person!.location
                        ].whereType<String>().join(', '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14, color: AppColors.textMedium)),
                    const SizedBox(height: 8),
                    Text(cfa(service.price),
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryDark)),
                    const SizedBox(height: 2),
                    Row(children: [
                      if (person?.ratingAvg != null) ...[
                        const Icon(Icons.star,
                            size: 15, color: AppColors.accent),
                        const SizedBox(width: 3),
                      ],
                      Flexible(
                          child: Text(rating(service),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 14,
                                  color: AppColors.textMedium))),
                      if (person?.isVerified == true) ...[
                        const SizedBox(width: 8),
                        const Icon(LucideIcons.badgeCheck,
                            size: 16,
                            color: AppColors.primary,
                            semanticLabel: 'Vérifié'),
                      ],
                    ]),
                  ])),
              Heart(technicianId: service.technicianId),
            ])));
  }
}

class Heart extends StatelessWidget {
  final int technicianId;
  const Heart({super.key, required this.technicianId});
  @override
  Widget build(BuildContext context) =>
      Consumer<FavoritesProvider>(builder: (context, favorites, _) {
        final liked = favorites.isFavorite(technicianId);
        return IconButton(
            tooltip: liked ? 'Retirer des favoris' : 'Ajouter aux favoris',
            onPressed: () => favorites.toggle(technicianId),
            icon: Icon(liked ? Icons.favorite : Icons.favorite_border,
                color: liked ? AppColors.accent : AppColors.textLight));
      });
}
