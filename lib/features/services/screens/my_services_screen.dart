import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../core/models/service.dart';
import '../../../core/providers/service_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/segments.dart';
import '../../../core/widgets/ui.dart';
import '../widgets/service_card.dart';

/// Le catalogue du prestataire, comme les clients le voient.
class MyServicesScreen extends StatefulWidget {
  const MyServicesScreen({super.key});
  @override
  State<MyServicesScreen> createState() => _MyServicesScreenState();
}

class _MyServicesScreenState extends State<MyServicesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => context.read<ServiceProvider>().loadMyServices());
  }

  Future<void> _open(String path) async {
    await context.push(path);
    if (mounted) context.read<ServiceProvider>().loadMyServices();
  }

  Future<void> _show(Service s, bool visible) async {
    final ok = await context
        .read<ServiceProvider>()
        .updateService(serviceId: '${s.id}', isAvailable: visible);
    if (!ok && mounted) {
      showNote(context, 'La modification n’a pas été enregistrée.',
          failed: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ServiceProvider>();
    final services = provider.myServices;
    return Scaffold(
        backgroundColor: Colors.white,
        floatingActionButton: services.isEmpty
            ? null
            : FloatingActionButton.extended(
                // le thème dessine un rond, qui couperait le mot
                shape: const StadiumBorder(),
                backgroundColor: AppColors.action,
                foregroundColor: Colors.white,
                onPressed: () => _open('/add-service'),
                icon: const Icon(LucideIcons.plus),
                label: const Text('Ajouter')),
        body: SafeArea(
            child: RefreshIndicator(
                onRefresh: provider.loadMyServices,
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 100),
                    children: [
                      const PageTitle('Mes prestations'),
                      Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: provider.isLoading && services.isEmpty
                              ? const Skeleton(height: 220, count: 2)
                              : provider.error != null && services.isEmpty
                                  ? EmptyView.failed(provider.loadMyServices)
                                  : services.isEmpty
                                      ? EmptyView(
                                          title: 'Votre première prestation',
                                          message:
                                              'Une photo, un prix, une durée : les clients peuvent réserver.',
                                          action: 'Ajouter une prestation',
                                          onAction: () => _open('/add-service'))
                                      : Column(children: [
                                          for (final s in services)
                                            _card(s, provider.isLoading)
                                        ])),
                    ]))));
  }

  Widget _card(Service s, bool busy) => Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _open('/edit-service/${s.id}'),
            child: Opacity(
                opacity: s.isAvailable ? 1 : 0.45,
                // sa propre photo de profil ne remplace pas celle du travail
                child: Photo(
                    s.imageUrl?.isNotEmpty == true
                        ? s.imageUrl
                        : s.images.firstOrNull?.imageUrl,
                    label: 'Ajouter une photo',
                    height: 190,
                    width: double.infinity,
                    radius: 20))),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
              child: InkWell(
                  onTap: () => _open('/edit-service/${s.id}'),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.name,
                            style: const TextStyle(
                                fontSize: 18,
                                height: 1.2,
                                letterSpacing: -0.4,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primaryDark)),
                        const SizedBox(height: 3),
                        Text(
                            '${cfa(s.price)}, ${s.durationMinutes} min, ${ServiceCard.category(s.category).toLowerCase()}',
                            style: const TextStyle(
                                fontSize: 15, color: AppColors.textMedium)),
                        if (!s.isAvailable)
                          const Text('Masquée aux clients',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.action)),
                      ]))),
          Semantics(
              label: 'Visible par les clients',
              child: Switch(
                  value: s.isAvailable,
                  activeTrackColor: AppColors.primary,
                  onChanged: busy ? null : (v) => _show(s, v))),
        ]),
      ]));
}
