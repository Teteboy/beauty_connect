import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/providers/booking_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/ui.dart';

/// Une bande de jours et les heures réellement libres du prestataire.
class SlotPicker extends StatefulWidget {
  final int technicianId;
  final int serviceId;
  final DateTime? selected;
  final ValueChanged<DateTime?> onSelected;
  const SlotPicker(
      {super.key,
      required this.technicianId,
      required this.serviceId,
      required this.selected,
      required this.onSelected});
  @override
  State<SlotPicker> createState() => _SlotPickerState();
}

class _SlotPickerState extends State<SlotPicker> {
  static const _days = 30;
  static const _dayWidth = 68.0;
  final _strip = ScrollController();
  late final DateTime _today;
  int _day = 0;
  List<DateTime>? _slots;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _today = DateTime(now.year, now.month, now.day);
    _load();
  }

  @override
  void dispose() {
    _strip.dispose();
    super.dispose();
  }

  DateTime _date(int i) => DateTime(_today.year, _today.month, _today.day + i);

  Future<void> _load() async {
    final day = _day;
    setState(() {
      _slots = null;
      _failed = false;
    });
    List<DateTime>? slots;
    try {
      slots = await context.read<BookingProvider>().fetchFreeSlots(
          technicianId: widget.technicianId,
          serviceId: widget.serviceId,
          day: _date(day));
    } catch (_) {
      slots = null;
    }
    // un autre jour a pu être choisi pendant le chargement
    if (!mounted || day != _day) return;
    setState(() {
      _slots = slots;
      _failed = slots == null;
    });
  }

  void _pick(int day) {
    if (day == _day) return;
    HapticFeedback.selectionClick();
    _day = day;
    widget.onSelected(null);
    _load();
    if (_strip.hasClients) {
      _strip.animateTo(
          ((day - 1) * (_dayWidth + 8))
              .clamp(0.0, _strip.position.maxScrollExtent)
              .toDouble(),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slots = _slots;
    // les textes agrandis par la personne doivent tenir
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
          height: 84 * scale,
          child: ListView.separated(
              controller: _strip,
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: _days,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => _dayTile(i))),
      const SizedBox(height: 18),
      if (_failed)
        EmptyView.failed(_load)
      else if (slots == null)
        const Skeleton(height: 48, count: 2)
      else if (slots.isEmpty)
        EmptyView(
            title: 'Aucune place ce jour-là',
            action: _day < _days - 1 ? 'Voir le jour suivant' : null,
            onAction: () => _pick(_day + 1))
      else ...[
        ..._part('Matin', slots.where((s) => s.hour < 12)),
        ..._part('Après-midi', slots.where((s) => s.hour >= 12 && s.hour < 17)),
        ..._part('Soir', slots.where((s) => s.hour >= 17)),
      ]
    ]);
  }

  List<Widget> _part(String name, Iterable<DateTime> slots) => [
        if (slots.isNotEmpty) ...[
          Text(name,
              style:
                  const TextStyle(fontSize: 14, color: AppColors.textMedium)),
          const SizedBox(height: 8),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final s in slots) _slotTile(s)]),
          const SizedBox(height: 16),
        ]
      ];

  Widget _dayTile(int i) {
    final d = _date(i);
    final on = i == _day;
    final color = on ? Colors.white : AppColors.textMedium;
    return Semantics(
        button: true,
        selected: on,
        label: DateFormat('EEEE d MMMM', 'fr').format(d),
        excludeSemantics: true,
        child: Material(
            color: on ? AppColors.primary : AppColors.navyBackground,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _pick(i),
                child: SizedBox(
                    width: _dayWidth,
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                              i == 0
                                  ? 'auj.'
                                  : DateFormat('EEE', 'fr').format(d),
                              style: TextStyle(fontSize: 13, color: color)),
                          Text('${d.day}',
                              style: TextStyle(
                                  fontSize: 23,
                                  height: 1.2,
                                  letterSpacing: -0.8,
                                  fontWeight: FontWeight.w700,
                                  color: on
                                      ? Colors.white
                                      : AppColors.primaryDark)),
                          Text(DateFormat('MMM', 'fr').format(d),
                              style: TextStyle(fontSize: 12, color: color)),
                        ])))));
  }

  Widget _slotTile(DateTime s) {
    final on = s == widget.selected;
    return Semantics(
        selected: on,
        child: Material(
            color: on ? AppColors.primary : Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                    color: on ? AppColors.primary : AppColors.divider,
                    width: 1.4)),
            child: InkWell(
                customBorder: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                onTap: () {
                  HapticFeedback.selectionClick();
                  widget.onSelected(s);
                },
                child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 17, vertical: 13),
                    child: Text(DateFormat('HH:mm').format(s),
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color:
                                on ? Colors.white : AppColors.primaryDark))))));
  }
}
