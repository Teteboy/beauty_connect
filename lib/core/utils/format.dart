import 'package:intl/intl.dart';

/// Affichage commun : montants, dates et téléphones.
String cfa(num value) => '${NumberFormat('#,##0', 'fr')
    .format(value)
    .replaceAll('\u202f', '\u00a0')} CFA';

String longDay(DateTime d) => DateFormat('EEEE d MMMM', 'fr').format(d);
String shortDay(DateTime d) => DateFormat('EEE d MMM', 'fr').format(d);
String hour(DateTime d) => DateFormat('HH:mm').format(d);

/// « Aujourd’hui à 10:00 », « Demain à 10:00 » ou « Samedi 2 janvier à 10:00 ».
String whenIs(DateTime d, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final days = DateTime(d.year, d.month, d.day)
      .difference(DateTime(today.year, today.month, today.day))
      .inDays;
  final day = switch (days) {
    0 => 'Aujourd’hui',
    1 => 'Demain',
    _ => _capital(longDay(d)),
  };
  return '$day à ${hour(d)}';
}

String _capital(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Neuf chiffres commençant par 6, avec ou sans +237.
bool isMobileMoney(String value) => RegExp(r'^6\d{8}$').hasMatch(
    value.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^237'), ''));
