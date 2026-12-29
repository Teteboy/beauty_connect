import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/favorites_provider.dart';
import '../../../core/providers/service_provider.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/ui.dart';

/// Mon compte.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _stats;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (context.read<AuthProvider>().user?.isTechnician == true) {
      context.read<ServiceProvider>().loadMyServices();
    }
    try {
      final stats = await ApiService.get('/auth/profile/stats');
      if (mounted) setState(() => _stats = stats as Map<String, dynamic>);
    } catch (_) {
      // sans chiffres, la page reste entière
    }
  }

  /// Seulement les chiffres que le serveur connaît.
  String? _figures(bool provider) {
    final s = _stats;
    if (s == null) return null;
    final done = (s['completed'] as num?)?.toInt() ?? 0;
    final rating = s['ratingAvg'] as num?;
    return [
      switch (done) {
        0 => 'Aucun rendez-vous honoré',
        1 => '1 rendez-vous honoré',
        _ => '$done rendez-vous honorés',
      },
      if (provider && rating != null)
        '${rating.toStringAsFixed(1).replaceAll('.', ',')} sur 5',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) {
      return const Scaffold(
          body: SafeArea(
              child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Skeleton(height: 90, count: 4))));
    }
    final provider = user.isTechnician;
    final figures = _figures(provider);
    final photos = provider
        ? context
            .watch<ServiceProvider>()
            .myServices
            .expand((s) => [
                  if (s.imageUrl?.isNotEmpty == true) s.imageUrl!,
                  ...s.images
                      .map((i) => i.imageUrl)
                      .where((u) => u.isNotEmpty),
                ])
            .toSet()
            .toList()
        : const <String>[];
    return Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
            child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                    children: [
                      Row(children: [
                        InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => context.push('/edit-profile'),
                            child: Semantics(
                                label: 'Changer ma photo',
                                child: Stack(children: [
                                  Face.of(user, radius: 44),
                                  const Positioned(
                                      right: 0,
                                      bottom: 0,
                                      child: CircleAvatar(
                                          radius: 15,
                                          backgroundColor: AppColors.primary,
                                          child: Icon(LucideIcons.camera,
                                              size: 15,
                                              color: Colors.white))),
                                ]))),
                        const SizedBox(width: 18),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(user.fullName,
                                  style: const TextStyle(
                                      fontSize: 26,
                                      height: 1.12,
                                      letterSpacing: -0.9,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primaryDark)),
                              const SizedBox(height: 4),
                              Text(
                                  [
                                    if (provider &&
                                        user.specialty?.isNotEmpty == true)
                                      user.specialty!,
                                    if (user.location?.isNotEmpty == true)
                                      user.location!,
                                  ].join(', '),
                                  style: const TextStyle(
                                      fontSize: 15,
                                      color: AppColors.textMedium)),
                              if (figures != null)
                                Text(figures,
                                    style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary)),
                            ])),
                      ]),
                      if (provider) ...[
                        if (user.profileImage?.isNotEmpty != true)
                          Padding(
                              padding: const EdgeInsets.only(top: 20),
                              child: EmptyView(
                                  title: 'Montrez votre visage',
                                  message:
                                      'Les clients réservent plus facilement chez quelqu’un qu’ils voient.',
                                  action: 'Ajouter ma photo',
                                  onAction: () =>
                                      context.push('/edit-profile'))),
                        Heading('Mes photos',
                            action: 'Gérer',
                            onAction: () => context.push('/my-services')),
                        SizedBox(
                            height: 124,
                            child: ListView(
                                scrollDirection: Axis.horizontal,
                                children: [
                                  for (final p in photos)
                                    Padding(
                                        padding:
                                            const EdgeInsets.only(right: 10),
                                        child: Photo(p,
                                            label: '',
                                            width: 110,
                                            height: 124)),
                                  Material(
                                      color: AppColors.navyBackground,
                                      borderRadius: BorderRadius.circular(16),
                                      child: InkWell(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          onTap: () =>
                                              context.push('/my-services'),
                                          child: const SizedBox(
                                              width: 110,
                                              height: 124,
                                              child: Icon(
                                                  LucideIcons.imagePlus,
                                                  semanticLabel:
                                                      'Ajouter une photo',
                                                  color:
                                                      AppColors.primary)))),
                                ])),
                        _link(LucideIcons.eye, 'Voir ma page publique',
                            '/service-catalogue/${user.id}'),
                      ],
                      const Heading('Mon compte'),
                      _link(LucideIcons.userPen, 'Modifier mon profil',
                          '/edit-profile'),
                      if (!provider)
                        _link(LucideIcons.heart, 'Mes favoris', '/favorites'),
                      if (provider) ...[
                        _link(LucideIcons.wallet, 'Gains', '/earnings'),
                        _link(LucideIcons.calendarClock, 'Mes horaires',
                            '/availability'),
                        _link(
                            LucideIcons.badgeCheck,
                            user.isVerified ? 'Profil vérifié' : 'Faire vérifier mon profil',
                            '/verification'),
                        _link(LucideIcons.creditCard, 'Ma formule',
                            '/subscription'),
                      ],
                      _link(LucideIcons.receiptText, 'Paiements',
                          '/payment-methods'),
                      _link(LucideIcons.bell, 'Notifications',
                          '/notification-settings'),
                      _link(LucideIcons.messageSquare, 'WhatsApp',
                          '/whatsapp-preferences'),
                      _link(LucideIcons.lock, 'Confidentialité et sécurité',
                          '/privacy'),
                      _link(LucideIcons.circleQuestionMark, 'Aide', '/help'),
                      const SizedBox(height: 12),
                      TextButton(
                          style: TextButton.styleFrom(
                              foregroundColor: AppColors.error,
                              minimumSize: const Size.fromHeight(52)),
                          onPressed: () async {
                            await context.read<AuthProvider>().logout();
                            if (!context.mounted) return;
                            context.read<FavoritesProvider>().reset();
                            context.go('/login');
                          },
                          child: const Text('Se déconnecter',
                              style: TextStyle(fontSize: 16))),
                    ]))));
  }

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
