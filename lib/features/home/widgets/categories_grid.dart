import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';

/// Les univers : quatre en images, les autres en mots.
class CategoriesGrid extends StatelessWidget {
  const CategoriesGrid({super.key});

  static const _pictured = [
    ('Coiffure', 'Hair', 'hair', 0.25),
    ('Barbier', 'Barber', 'barber', -0.1),
    ('Ongles', 'Nails', 'nails', 0.75),
    ('Tatouage', 'Tattoo', 'tattoo', 0.2),
  ];
  static const _others = [
    ('Maquillage', 'Makeup'),
    ('Massage', 'Massage'),
    ('Soins', 'Skincare'),
    ('Cils', 'Eyelashes'),
    ('Bien-être', 'Wellness'),
    ('Fitness', 'Fitness'),
  ];

  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(
            height: 150,
            child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: _pictured.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, i) => _tile(context, _pictured[i]))),
        const SizedBox(height: 12),
        SizedBox(
            height: 48,
            child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                scrollDirection: Axis.horizontal,
                itemCount: _others.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) => ActionChip(
                    label: Text(_others[i].$1),
                    backgroundColor: AppColors.navyBackground,
                    side: BorderSide.none,
                    labelStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary),
                    onPressed: () =>
                        context.go('/services?category=${_others[i].$2}')))),
      ]);

  Widget _tile(BuildContext context, (String, String, String, double) c) => Semantics(
      button: true,
      label: c.$1,
      excludeSemantics: true,
      child: Material(
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: Ink.image(
              width: 126,
              height: 150,
              fit: BoxFit.cover,
              alignment: Alignment(c.$4, -0.6),
              image: ResizeImage(AssetImage('assets/photos/${c.$3}.jpg'),
                  height: 460),
              child: InkWell(
                  onTap: () => context.go('/services?category=${c.$2}'),
                  child: Container(
                      alignment: Alignment.bottomLeft,
                      padding: const EdgeInsets.all(12),
                      decoration: const BoxDecoration(
                          gradient: LinearGradient(
                              begin: Alignment.center,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x000F1D52), Color(0xE60F1D52)])),
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(c.$1,
                              style: const TextStyle(
                                  fontSize: 18,
                                  letterSpacing: -0.4,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white))))))));
}
