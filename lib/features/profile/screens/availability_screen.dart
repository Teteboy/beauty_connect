import 'package:flutter/material.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/ui.dart';

/// Les horaires de la semaine, tels que le serveur les applique.
class AvailabilityScreen extends StatefulWidget {
  const AvailabilityScreen({super.key});
  @override
  State<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _Day {
  bool open;
  String from;
  String to;
  _Day(this.open, this.from, this.to);
}

class _AvailabilityScreenState extends State<AvailabilityScreen> {
  static const _names = [
    'Dimanche',
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi'
  ];

  /// Du lundi au dimanche ; le serveur compte depuis le dimanche (0).
  static const _order = [1, 2, 3, 4, 5, 6, 0];

  /// Les horaires du serveur pour qui n'a rien réglé.
  final _days = List.generate(7, (i) => _Day(true, '08:00', '18:00'));
  bool _pause = false;
  String _pauseFrom = '12:30';
  String _pauseTo = '13:30';
  bool _loaded = false;
  bool _failed = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows =
          (await ApiService.get('/availability/me'))['availability'] as List;
      if (!mounted) return;
      setState(() {
        for (final row in rows) {
          final day = _days[(row['dayOfWeek'] as num).toInt()];
          final slots = (row['slots'] as List? ?? []).cast<String>();
          day.open = row['isEnabled'] == true;
          if (slots.length >= 2) {
            day.from = slots.first;
            day.to = slots.last;
          }
          if (slots.length == 4) {
            _pause = true;
            _pauseFrom = slots[1];
            _pauseTo = slots[2];
          }
        }
        _loaded = true;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<String?> _pick(String value) async {
    final parts = value.split(':').map(int.parse).toList();
    final picked = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: parts[0], minute: parts[1]),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!));
    return picked == null
        ? null
        : '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
  }

  /// Les heures « HH:mm » se comparent comme du texte.
  String? _problem() {
    for (final i in _order) {
      final d = _days[i];
      if (d.open && d.from.compareTo(d.to) >= 0) {
        return '${_names[i]} : la fermeture doit suivre l’ouverture.';
      }
    }
    return _pause && _pauseFrom.compareTo(_pauseTo) >= 0
        ? 'La fin de la pause doit suivre son début.'
        : null;
  }

  Future<void> _save() async {
    final problem = _problem();
    if (problem != null) return showNote(context, problem, failed: true);
    setState(() => _saving = true);
    try {
      await ApiService.put('/availability/me', {
        'days': [
          for (final (i, d) in _days.indexed)
            {
              'dayOfWeek': i,
              'isEnabled': d.open,
              // la pause ne compte que les jours où elle tombe pendant l'ouverture
              'slots': [
                d.from,
                if (_pause &&
                    d.from.compareTo(_pauseFrom) < 0 &&
                    d.to.compareTo(_pauseTo) > 0) ...[_pauseFrom, _pauseTo],
                d.to
              ],
            }
        ]
      });
      if (mounted) showNote(context, 'Horaires enregistrés.');
    } catch (_) {
      if (mounted) {
        showNote(context, 'Horaires non enregistrés. Vérifiez votre connexion.',
            failed: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
          title: 'Mes horaires',
          fallback: '/profile',
          action: _loaded
              ? CustomButton(
                  text: 'Enregistrer', isLoading: _saving, onPressed: _save)
              : null,
          children: [
            if (!_loaded)
              _failed
                  ? EmptyView.failed(_load)
                  : const Skeleton(height: 64, count: 7)
            else ...[
              const Text(
                  'Les clients réservent seulement pendant ces heures. Les rendez-vous déjà pris ne changent pas.',
                  style: TextStyle(
                      fontSize: 16, height: 1.45, color: AppColors.textMedium)),
              const SizedBox(height: 12),
              for (final i in _order)
                _line(_names[i], _days[i].open, _days[i].from, _days[i].to,
                    onOpen: (v) => setState(() => _days[i].open = v),
                    onFrom: (v) => setState(() => _days[i].from = v),
                    onTo: (v) => setState(() => _days[i].to = v)),
              const Heading('Pause'),
              _line('Chaque jour', _pause, _pauseFrom, _pauseTo,
                  closed: 'Sans pause',
                  onOpen: (v) => setState(() => _pause = v),
                  onFrom: (v) => setState(() => _pauseFrom = v),
                  onTo: (v) => setState(() => _pauseTo = v)),
            ],
          ]);

  Widget _line(String name, bool on, String from, String to,
          {String closed = 'Fermé',
          required ValueChanged<bool> onOpen,
          required ValueChanged<String> onFrom,
          required ValueChanged<String> onTo}) =>
      Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.divider))),
          child: Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(name,
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark)),
                  if (on)
                    Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                      _time('$name, début', from, onFrom),
                      const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Text('à', style: TextStyle(fontSize: 16))),
                      _time('$name, fin', to, onTo),
                    ])
                  else
                    Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(closed,
                            style: const TextStyle(
                                fontSize: 16, color: AppColors.textMedium))),
                ])),
            Semantics(
                label: name,
                child: Switch(
                    value: on,
                    activeTrackColor: AppColors.primary,
                    onChanged: onOpen)),
          ]));

  Widget _time(String label, String value, ValueChanged<String> onPicked) =>
      Semantics(
          label: label,
          child: TextButton(
              style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  backgroundColor: AppColors.navyBackground,
                  minimumSize: const Size(72, 44)),
              onPressed: () async {
                final picked = await _pick(value);
                if (picked != null && mounted) onPicked(picked);
              },
              child: Text(value,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600))));
}
