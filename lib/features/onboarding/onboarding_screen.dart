import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/custom_button.dart';

/// Trois pages plein écran pour dire ce que fait l'application.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pages = [
    (
      'hair',
      'La bonne main, près de chez vous',
      'Coiffure, ongles, barbe, massage : comparez les prix et les avis.'
    ),
    (
      'nails',
      'Une heure vraiment libre',
      'Vous voyez l’agenda réel du prestataire. La place que vous prenez est à vous.'
    ),
    (
      'barber',
      '500 CFA pour garder la place',
      'Compris dans le prix, rendus si vous annulez plus de 24 heures avant.'
    ),
  ];
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _done() async {
    await StorageService().setBool('has_seen_onboarding', true);
    if (mounted) context.go('/role-selection');
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _pages.length - 1;
    return Scaffold(
        backgroundColor: AppColors.primaryDark,
        body: Column(children: [
          Expanded(
              child: PageView.builder(
                  controller: _controller,
                  itemCount: _pages.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                                child: Image.asset(
                                    'assets/photos/${_pages[i].$1}.jpg',
                                    fit: BoxFit.cover,
                                    alignment: const Alignment(0, -0.4),
                                    excludeFromSemantics: true)),
                            Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(24, 28, 24, 0),
                                child: Text(_pages[i].$2,
                                    style: const TextStyle(
                                        fontSize: 34,
                                        height: 1.06,
                                        letterSpacing: -1.4,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white))),
                            Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(24, 12, 24, 0),
                                child: Text(_pages[i].$3,
                                    style: const TextStyle(
                                        fontSize: 17,
                                        height: 1.45,
                                        color: Color(0xFFCFD7F2)))),
                          ]))),
          SafeArea(
              top: false,
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
                  child: Column(children: [
                    Semantics(
                        label: 'Page ${_page + 1} sur ${_pages.length}',
                        child: Row(
                            children: List.generate(
                                _pages.length,
                                (i) => AnimatedContainer(
                                    duration:
                                        const Duration(milliseconds: 220),
                                    width: i == _page ? 30 : 8,
                                    height: 8,
                                    margin: const EdgeInsets.only(right: 8),
                                    decoration: BoxDecoration(
                                        color: i == _page
                                            ? AppColors.accentLight
                                            : Colors.white38,
                                        borderRadius:
                                            BorderRadius.circular(8)))))),
                    const SizedBox(height: 20),
                    CustomButton(
                        text: last ? 'Commencer' : 'Suivant',
                        onPressed: last
                            ? _done
                            : () => _controller.nextPage(
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOut)),
                    TextButton(
                        onPressed: last ? () => context.go('/login') : _done,
                        style: TextButton.styleFrom(
                            foregroundColor: Colors.white),
                        child: Text(last ? 'J’ai déjà un compte' : 'Passer')),
                  ]))),
        ]));
  }
}
