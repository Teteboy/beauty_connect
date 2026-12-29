import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_logo.dart';

/// Client ou prestataire : on touche, on avance.
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
          child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              children: [
            const Align(
                alignment: Alignment.centerLeft,
                child: AppLogo(size: 52, circular: false)),
            const SizedBox(height: 20),
            const Text('Que voulez-vous faire ?',
                style: TextStyle(
                    fontSize: 34,
                    height: 1.08,
                    letterSpacing: -1.4,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark)),
            const SizedBox(height: 22),
            _choice(context, 'customer', 'together', 'Prendre rendez-vous'),
            const SizedBox(height: 14),
            _choice(context, 'technician', 'barber', 'Proposer mes services'),
            const SizedBox(height: 14),
            TextButton(
                onPressed: () => context.go('/login'),
                child: const Text('J’ai déjà un compte')),
          ])));

  Widget _choice(
          BuildContext context, String role, String photo, String label) =>
      Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: Material(
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: Ink.image(
                  height: 200,
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.5),
                  image: AssetImage('assets/photos/$photo.jpg'),
                  child: InkWell(
                      onTap: () => context.go('/register', extra: role),
                      child: Container(
                          padding: const EdgeInsets.all(20),
                          alignment: Alignment.bottomLeft,
                          decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                  begin: Alignment(0, -0.2),
                                  end: Alignment.bottomCenter,
                                  colors: [
                                Color(0x000F1D52),
                                Color(0xF00F1D52)
                              ])),
                          child: Row(children: [
                            Expanded(
                                child: Align(
                                    alignment: Alignment.bottomLeft,
                                    child: Text(label,
                                        style: const TextStyle(
                                            fontSize: 24,
                                            letterSpacing: -0.7,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white)))),
                            const Align(
                                alignment: Alignment.bottomRight,
                                child: Icon(LucideIcons.arrowRight,
                                    color: Colors.white)),
                          ]))))));
}
