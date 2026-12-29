import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/providers/service_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/photos.dart';
import '../../services/widgets/service_card.dart';

/// Une rangée de grandes photos ; celles qui en ont une passent devant.
class FeaturedServices extends StatelessWidget {
  const FeaturedServices({super.key});

  @override
  Widget build(BuildContext context) {
    final all = context.watch<ServiceProvider>().services;
    final services = [
      ...all.where((s) => Photo.of(s)?.isNotEmpty == true),
      ...all.where((s) => Photo.of(s)?.isNotEmpty != true),
    ].take(8).toList();
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    return SizedBox(
        height: 230 + 78 * scale,
        child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: services.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (context, i) {
              final s = services[i];
              return SizedBox(
                  width: 190,
                  child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => context.push('/service/${s.id}'),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Photo(Photo.of(s),
                                label: ServiceCard.category(s.category),
                                width: 190,
                                height: 220,
                                radius: 20),
                            const SizedBox(height: 10),
                            Text(s.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 16,
                                    height: 1.25,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textDark)),
                            Text(s.technician?.fullName ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 14,
                                    height: 1.3,
                                    color: AppColors.textMedium)),
                            Text(cfa(s.price),
                                style: const TextStyle(
                                    fontSize: 15,
                                    height: 1.4,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryDark)),
                          ])));
            }));
  }
}
