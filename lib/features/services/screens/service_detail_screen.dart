import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../core/models/service.dart';
import '../../../core/providers/favorites_provider.dart';
import '../../../core/providers/service_provider.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/navigation.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/ui.dart';
import '../widgets/service_card.dart';

/// Présenter une prestation et la personne qui la fait.
class ServiceDetailScreen extends StatefulWidget {
  final String serviceId;
  const ServiceDetailScreen({super.key, required this.serviceId});
  @override
  State<ServiceDetailScreen> createState() => _ServiceDetailScreenState();
}

class _ServiceDetailScreenState extends State<ServiceDetailScreen> {
  Service? _service;
  List<dynamic> _reviews = const [];
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    Service? service;
    try {
      service = await context
          .read<ServiceProvider>()
          .fetchServiceById(int.parse(widget.serviceId));
    } catch (_) {
      service = null;
    }
    List<dynamic> reviews = const [];
    if (service != null) {
      try {
        reviews = (await ApiService.get(
                '/reviews/technician/${service.technicianId}'))['reviews']
            as List;
      } catch (_) {
        // la page reste utile sans les avis
      }
    }
    if (!mounted) return;
    setState(() {
      _service = service;
      _reviews = reviews;
      _failed = service == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final service = _service;
    if (service == null) {
      return PageFrame(title: 'Prestation', fallback: '/services', children: [
        _failed ? EmptyView.failed(_load) : const Skeleton(height: 200, count: 3)
      ]);
    }
    final person = service.technician;
    final image = Photo.of(service);
    final average = _reviews.isEmpty
        ? null
        : _reviews.fold<num>(0, (sum, r) => sum + (r['rating'] as num)) /
            _reviews.length;
    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(slivers: [
        SliverAppBar(
            pinned: true,
            expandedHeight: 300,
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            leading: IconButton(
                tooltip: 'Retour',
                style: IconButton.styleFrom(
                    backgroundColor: AppColors.primaryDark.withValues(alpha: .5)),
                onPressed: () => safePop(context, fallback: '/services'),
                icon: const Icon(LucideIcons.arrowLeft)),
            actions: [
              Consumer<FavoritesProvider>(builder: (context, favorites, _) {
                final liked = favorites.isFavorite(service.technicianId);
                return IconButton(
                    tooltip:
                        liked ? 'Retirer des favoris' : 'Ajouter aux favoris',
                    style: IconButton.styleFrom(
                        backgroundColor:
                            AppColors.primaryDark.withValues(alpha: .5)),
                    onPressed: () => favorites.toggle(service.technicianId),
                    icon: Icon(liked ? Icons.favorite : Icons.favorite_border));
              }),
              const SizedBox(width: 8),
            ],
            flexibleSpace: FlexibleSpaceBar(
                background: GestureDetector(
                    onTap: image?.isNotEmpty == true
                        ? () => showPhotos(context, _photos(service), 0)
                        : null,
                    child: Photo(image,
                        label: ServiceCard.category(service.category),
                        radius: 0)))),
        SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            sliver: SliverList.list(children: [
              Text(service.name,
                  style: const TextStyle(
                      fontSize: 30,
                      height: 1.12,
                      letterSpacing: -1.1,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDark)),
              const SizedBox(height: 8),
              Text('${cfa(service.price)}, ${service.durationMinutes} min',
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary)),
              const SizedBox(height: 16),
              Text(service.description,
                  style: const TextStyle(
                      fontSize: 16,
                      height: 1.55,
                      color: AppColors.textMedium)),
              if (_photos(service).length > 1)
                Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: SizedBox(
                        height: 104,
                        child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _photos(service).length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, i) => GestureDetector(
                                onTap: () => showPhotos(
                                    context, _photos(service), i),
                                child: Photo(_photos(service)[i],
                                    label: '', width: 104, height: 104))))),
              const Heading('Avec'),
              Row(children: [
                Face.of(person, radius: 30),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Row(children: [
                        Flexible(
                            child: Text(person?.fullName ?? '',
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textDark))),
                        if (person?.isVerified == true)
                          const Padding(
                              padding: EdgeInsets.only(left: 6),
                              child: Icon(LucideIcons.badgeCheck,
                                  size: 19,
                                  color: AppColors.primary,
                                  semanticLabel: 'Vérifié')),
                      ]),
                      Text(
                          [
                            if (person?.location?.isNotEmpty == true)
                              person!.location!,
                            average == null
                                ? 'Pas encore d’avis'
                                : '${average.toStringAsFixed(1).replaceAll('.', ',')} sur 5',
                          ].join(', '),
                          style: const TextStyle(
                              fontSize: 15, color: AppColors.textMedium)),
                    ])),
                IconButton.filledTonal(
                    tooltip: 'Écrire',
                    onPressed: () =>
                        context.push('/chat/${service.technicianId}'),
                    icon: const Icon(LucideIcons.messageCircle)),
              ]),
              if (_reviews.isNotEmpty) ...[
                Heading(_reviews.length == 1 ? '1 avis' : '${_reviews.length} avis'),
                for (final r in _reviews.take(5)) _review(r),
              ],
            ])),
      ]),
      bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.divider))),
          child: SafeArea(
              top: false,
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: CustomButton(
                      text: service.isAvailable
                          ? 'Voir les heures libres'
                          : 'Indisponible pour le moment',
                      onPressed: service.isAvailable
                          ? () => context.push('/create-booking/${service.id}')
                          : null)))),
    );
  }

  /// Les photos du travail ; à défaut, celle de la personne.
  static List<String> _photos(Service s) {
    final work = {
      if (s.imageUrl?.isNotEmpty == true) s.imageUrl!,
      ...s.images.map((i) => i.imageUrl).where((u) => u.isNotEmpty),
    }.toList();
    final cover = Photo.of(s);
    return work.isEmpty && cover?.isNotEmpty == true ? [cover!] : work;
  }

  Widget _review(dynamic r) {
    final rating = (r['rating'] as num).toInt();
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
              label: '$rating sur 5',
              child: Row(children: [
                for (var i = 1; i <= 5; i++)
                  Icon(i <= rating ? Icons.star : Icons.star_border,
                      size: 17, color: AppColors.accent)
              ])),
          if (r['comment']?.toString().isNotEmpty == true)
            Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(r['comment'].toString(),
                    style: const TextStyle(
                        fontSize: 16,
                        height: 1.45,
                        color: AppColors.textDark))),
          const SizedBox(height: 4),
          Text(r['customer']?['firstName']?.toString() ?? '',
              style:
                  const TextStyle(fontSize: 14, color: AppColors.textMedium)),
        ]));
  }
}
