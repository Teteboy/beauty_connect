import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../theme/app_colors.dart';
import '../utils/navigation.dart';
import 'custom_button.dart';

/// Page intérieure : retour, titre, contenu défilant et action en bas.
class PageFrame extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final Widget? action;
  final Future<void> Function()? onRefresh;
  final String fallback;
  const PageFrame(
      {super.key,
      required this.title,
      required this.children,
      this.action,
      this.onRefresh,
      this.fallback = '/home'});

  @override
  Widget build(BuildContext context) {
    final list = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: children);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
          title: Text(title),
          leading: IconButton(
              tooltip: 'Retour',
              onPressed: () => safePop(context, fallback: fallback),
              icon: const Icon(LucideIcons.arrowLeft))),
      body: onRefresh == null
          ? list
          : RefreshIndicator(onRefresh: onRefresh!, child: list),
      bottomNavigationBar: action == null
          ? null
          : DecoratedBox(
              decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppColors.divider))),
              child: SafeArea(
                  top: false,
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                      child: action))),
    );
  }
}

/// Ligne « intitulé … valeur ».
class FactRow extends StatelessWidget {
  final String label;
  final String value;
  final bool strong;
  const FactRow(this.label, this.value, {super.key, this.strong = false});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
        fontSize: 15,
        color: strong ? AppColors.action : AppColors.textDark,
        fontWeight: strong ? FontWeight.w700 : FontWeight.w600);
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: Text(label,
                  style: strong
                      ? style
                      : const TextStyle(
                          fontSize: 15, color: AppColors.textMedium))),
          const SizedBox(width: 16),
          ConstrainedBox(
              constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.45),
              child: Text(value, textAlign: TextAlign.right, style: style))
        ]));
  }
}

/// Bloc de couleur calme : navy pâle par défaut, orange pâle quand on attend
/// quelque chose de la personne.
class Block extends StatelessWidget {
  final Widget child;
  final bool attention;
  const Block({super.key, required this.child, this.attention = false});

  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: attention ? AppColors.orangePale : AppColors.navyBackground,
          borderRadius: BorderRadius.circular(18)),
      child: child);
}

class Heading extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const Heading(this.text, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 8),
      child: Row(children: [
        Expanded(
            child: Semantics(
                header: true,
                child: Text(text,
                    style: const TextStyle(
                        fontSize: 20,
                        height: 1.2,
                        letterSpacing: -0.4,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark)))),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!))
      ]));
}

/// Rien à montrer, ou un échec : on dit quoi faire ensuite.
class EmptyView extends StatelessWidget {
  final String title;
  final String? message;
  final String? action;
  final VoidCallback? onAction;
  const EmptyView(
      {super.key,
      required this.title,
      this.message,
      this.action,
      this.onAction});

  factory EmptyView.failed(VoidCallback retry, {String? message}) => EmptyView(
      title: 'Chargement impossible',
      message: message ?? 'Vérifiez votre connexion.',
      action: 'Réessayer',
      onAction: retry);

  @override
  Widget build(BuildContext context) => Block(
          child: Column(children: [
        const SizedBox(height: 10),
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDark)),
        if (message != null)
          Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(message!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 15, color: AppColors.textMedium))),
        if (action != null)
          Padding(
              padding: const EdgeInsets.only(top: 16),
              child: CustomButton(
                  text: action!, isOutlined: true, onPressed: onAction)),
        const SizedBox(height: 6),
      ]));
}

/// Formes grises pendant le chargement, à la taille du contenu attendu.
class Skeleton extends StatefulWidget {
  final double height;
  final int count;
  const Skeleton({super.key, this.height = 92, this.count = 1});
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
      label: 'Chargement',
      child: FadeTransition(
          opacity: Tween(begin: 1.0, end: 0.5).animate(_pulse),
          child: Column(
              children: List.generate(
                  widget.count,
                  (_) => Container(
                      height: widget.height,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                          color: AppColors.navyBackground,
                          borderRadius: BorderRadius.circular(16)))))));
}

void showNote(BuildContext context, String message, {bool failed = false}) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(message),
        backgroundColor: failed ? AppColors.error : AppColors.primaryDark));

extension BackTo on BuildContext {
  /// Ouvre par-dessus quand c'est possible pour garder le retour.
  void open(String path) => push(path);
}
