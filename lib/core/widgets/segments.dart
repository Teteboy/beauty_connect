import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';

/// Quelques vues d'une même liste, avec leur nombre.
class Segments extends StatelessWidget {
  final List<(String, int)> items;
  final int selected;
  final ValueChanged<int> onSelected;
  const Segments(
      {super.key,
      required this.items,
      required this.selected,
      required this.onSelected});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(children: [
        for (final (i, (label, count)) in items.indexed)
          Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                  label: Text(count > 0 ? '$label $count' : label),
                  selected: i == selected,
                  showCheckmark: false,
                  side: BorderSide.none,
                  selectedColor: AppColors.primary,
                  backgroundColor: AppColors.navyBackground,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  labelStyle: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color:
                          i == selected ? Colors.white : AppColors.primary),
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    onSelected(i);
                  })),
      ]));
}

/// Titre d'une page principale (celles de la barre du bas).
class PageTitle extends StatelessWidget {
  final String text;
  final Widget? action;
  const PageTitle(this.text, {super.key, this.action});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 8, 14),
      child: Row(children: [
        Expanded(
            child: Semantics(
                header: true,
                child: Text(text,
                    style: const TextStyle(
                        fontSize: 32,
                        height: 1.1,
                        letterSpacing: -1.2,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark)))),
        if (action != null) action! else const SizedBox(height: 48),
      ]));
}
