import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../core/models/service.dart';
import '../../../core/models/user.dart';
import '../../../core/providers/favorites_provider.dart';
import '../../../core/providers/service_provider.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/ui.dart';
import '../widgets/service_card.dart';

/// La page d'un prestataire : son travail en photos, puis ce qu'on réserve.
class ServiceCatalogueScreen extends StatefulWidget {
  /// Identifiant du prestataire.
  final String serviceId;
  const ServiceCatalogueScreen({super.key, required this.serviceId});
  @override
  State<ServiceCatalogueScreen> createState() => _ServiceCatalogueScreenState();
}

class _ServiceCatalogueScreenState extends State<ServiceCatalogueScreen> {
  List<Service> _services = [];
  User? _person;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    context.read<FavoritesProvider>().load();
    final id = int.tryParse(widget.serviceId) ?? 0;
    final provider = context.read<ServiceProvider>();
    await provider.fetchTechnicianServices(id);
    if (!mounted) return;
    final failed = provider.error != null;
    final services = List.of(provider.technicianServices);
    var person = services.firstOrNull?.technician;
    if (person == null && !failed) {
      // aucune prestation publiée : la page existe quand même
      try {
        person = User.fromJson(
            await ApiService.get('/auth/users/$id') as Map<String, dynamic>);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _failed = failed || person == null;
      _services = services;
      _person = person;
    });
  }

  @override
  Widget build(BuildContext context) {
    final person = _person;
    if (_loading || _failed || person == null) {
      return PageFrame(title: 'Prestataire', fallback: '/services', children: [
        _loading ? const Skeleton(height: 150, count: 3) : EmptyView.failed(_load)
      ]);
    }
    final photos = {
      for (final s in _services) ...[
        if (s.imageUrl?.isNotEmpty == true) s.imageUrl!,
        ...s.images.map((i) => i.imageUrl).where((u) => u.isNotEmpty),
      ]
    }.toList();
    return PageFrame(
        title: person.firstName,
        fallback: '/services',
        onRefresh: _load,
        action: CustomButton(
            text: 'Écrire à ${person.firstName}',
            isOutlined: true,
            icon: LucideIcons.messageCircle,
            onPressed: () => context.push('/chat/${person.id}')),
        children: [
          Row(children: [
            Face.of(person, radius: 42),
            const SizedBox(width: 16),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(person.fullName,
                      style: const TextStyle(
                          fontSize: 24,
                          height: 1.12,
                          letterSpacing: -0.8,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryDark)),
                  const SizedBox(height: 4),
                  Text(
                      [
                        if (person.specialty?.isNotEmpty == true)
                          person.specialty!,
                        if (person.location?.isNotEmpty == true)
                          person.location!,
                      ].join(', '),
                      style: const TextStyle(
                          fontSize: 15, color: AppColors.textMedium)),
                ])),
            Heart(technicianId: person.id),
          ]),
          const SizedBox(height: 14),
          Wrap(spacing: 18, runSpacing: 4, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.star,
                  size: 18,
                  color: person.ratingAvg == null
                      ? AppColors.textLight
                      : AppColors.accent),
              const SizedBox(width: 5),
              Text(
                  person.ratingAvg == null
                      ? 'Pas encore d’avis'
                      : '${person.ratingAvg!.toStringAsFixed(1).replaceAll('.', ',')} (${person.reviewsCount} avis)',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600)),
            ]),
            if (person.isVerified)
              const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(LucideIcons.badgeCheck,
                    size: 18, color: AppColors.primary),
                SizedBox(width: 5),
                Text('Identité vérifiée',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ]),
          ]),
          if (person.bio?.isNotEmpty == true)
            Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(person.bio!,
                    style: const TextStyle(
                        fontSize: 16,
                        height: 1.55,
                        color: AppColors.textMedium))),
          if (photos.isNotEmpty) ...[
            const SizedBox(height: 22),
            _work(photos),
          ],
          const Heading('Prestations'),
          if (_services.isEmpty)
            const EmptyView(title: 'Aucune prestation pour le moment'),
          for (final s in _services) ServiceCard(service: s),
        ]);
  }

  /// La première en grand, les autres à côté ; un appui les ouvre.
  Widget _work(List<String> photos) {
    Widget open(int i, double height) => Semantics(
        button: true,
        label: 'Photo ${i + 1} sur ${photos.length}',
        child: GestureDetector(
            onTap: () => showPhotos(context, photos, i),
            child: Photo(photos[i],
                label: '', height: height, width: double.infinity)));
    if (photos.length < 3) {
      return Column(children: [
        for (var i = 0; i < photos.length; i++)
          Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child: open(i, 230)),
      ]);
    }
    return Column(children: [
      Row(children: [
        Expanded(flex: 2, child: open(0, 248)),
        const SizedBox(width: 8),
        Expanded(
            child: Column(children: [
          open(1, 120),
          const SizedBox(height: 8),
          open(2, 120),
        ])),
      ]),
      if (photos.length > 3)
        TextButton(
            onPressed: () => showPhotos(context, photos, 0),
            child: Text('Voir les ${photos.length} photos')),
    ]);
  }
}
