import 'api_service.dart';

class PayConfig {
  final bool enabled;
  final int fee;
  final int payWithinMinutes;
  final int minPayout;
  final Map<String, int> plans;
  PayConfig.fromJson(Map<String, dynamic> json)
      : enabled = json['enabled'] == true,
        fee = (json['fee'] as num?)?.toInt() ?? 0,
        payWithinMinutes = (json['payWithinMinutes'] as num?)?.toInt() ?? 15,
        minPayout = (json['minPayout'] as num?)?.toInt() ?? 0,
        plans = (json['plans'] as Map<String, dynamic>? ?? {})
            .map((k, v) => MapEntry(k, (v as num).toInt()));
}

class Payment {
  final String id;
  final String kind;
  final String? bookingId;
  final int amount;
  final String status;
  final String? problem;
  final DateTime createdAt;
  Payment.fromJson(Map<String, dynamic> json)
      : id = json['id'].toString(),
        kind = json['kind']?.toString() ?? '',
        bookingId = json['bookingId']?.toString(),
        amount = (json['amount'] as num?)?.toInt() ?? 0,
        status = json['status']?.toString() ?? 'pending',
        problem = json['problem']?.toString(),
        createdAt =
            DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
                DateTime.now();

  bool get isPending => status == 'pending';
  bool get isFailed => status == 'failed';
}

/// Paiements Mobile Money. Le serveur décide de tout ; l'application demande et affiche.
class PaymentService {
  static Future<PayConfig> config() async =>
      PayConfig.fromJson(await ApiService.get('/payments/config'));

  static Future<Payment> payBookingFee(String bookingId, String phone) async {
    final answer = await ApiService.post(
        '/payments/booking-fee', {'bookingId': bookingId, 'phone': phone});
    return Payment.fromJson(answer['payment']);
  }

  static Future<Payment> paySubscription(String plan, String phone) async {
    final answer = await ApiService.post(
        '/subscriptions', {'plan': plan, 'phone': phone});
    return Payment.fromJson(answer['payment']);
  }

  static Future<Payment> find(String id) async =>
      Payment.fromJson((await ApiService.get('/payments/$id'))['payment']);

  static Future<List<Payment>> list() async =>
      ((await ApiService.get('/payments'))['payments'] as List? ?? [])
          .map((p) => Payment.fromJson(p as Map<String, dynamic>))
          .toList();

  /// Message du serveur, sans le préfixe technique.
  static String message(Object e) {
    final text = e.toString().replaceFirst('Exception: ', '');
    return text.startsWith('Network error')
        ? 'Connexion impossible. Réessayez.'
        : text;
  }
}
