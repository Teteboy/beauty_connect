// Chaque écran important, sur un petit téléphone et avec un texte agrandi :
// un débordement ou une erreur fait échouer le test.
import 'dart:convert';
import 'dart:io';

import 'package:beauty_connect/core/providers/auth_provider.dart';
import 'package:beauty_connect/core/providers/booking_provider.dart';
import 'package:beauty_connect/core/providers/favorites_provider.dart';
import 'package:beauty_connect/core/providers/message_provider.dart';
import 'package:beauty_connect/core/providers/notification_provider.dart';
import 'package:beauty_connect/core/providers/review_provider.dart';
import 'package:beauty_connect/core/providers/service_provider.dart';
import 'package:beauty_connect/core/utils/format.dart';
import 'package:beauty_connect/features/booking/screens/booking_detail_screen.dart';
import 'package:beauty_connect/features/booking/screens/booking_screen.dart';
import 'package:beauty_connect/features/booking/screens/deposit_payment_screen.dart';
import 'package:beauty_connect/features/dispute/screens/dispute_screen.dart';
import 'package:beauty_connect/features/home/screens/customer_home_screen.dart';
import 'package:beauty_connect/features/home/screens/technician_home_screen.dart';
import 'package:beauty_connect/features/profile/screens/availability_screen.dart';
import 'package:beauty_connect/features/profile/screens/earnings_screen.dart';
import 'package:beauty_connect/features/profile/screens/verification_screen.dart';
import 'package:beauty_connect/features/profile/screens/payment_methods_screen.dart';
import 'package:beauty_connect/features/profile/screens/subscription_screen.dart';
import 'package:beauty_connect/features/services/screens/service_detail_screen.dart';
import 'package:beauty_connect/features/auth/screens/login_screen.dart';
import 'package:beauty_connect/features/auth/screens/register_screen.dart';
import 'package:beauty_connect/features/auth/screens/forgot_password_screen.dart';
import 'package:beauty_connect/features/booking/screens/bookings_screen.dart';
import 'package:beauty_connect/features/booking/screens/technician_bookings_screen.dart';
import 'package:beauty_connect/features/messages/screens/messages_screen.dart';
import 'package:beauty_connect/features/messages/screens/chat_screen.dart';
import 'package:beauty_connect/features/notifications/screens/notifications_screen.dart';
import 'package:beauty_connect/features/onboarding/onboarding_screen.dart';
import 'package:beauty_connect/features/role_selection/role_selection_screen.dart';
import 'package:beauty_connect/features/profile/screens/profile_screen.dart';
import 'package:beauty_connect/features/profile/screens/favorites_screen.dart';
import 'package:beauty_connect/features/profile/screens/help_support_screen.dart';
import 'package:beauty_connect/features/profile/screens/privacy_policy_screen.dart';
import 'package:beauty_connect/features/profile/screens/notification_settings_screen.dart';
import 'package:beauty_connect/features/review/screens/review_screen.dart';
import 'package:beauty_connect/features/services/screens/services_screen.dart';
import 'package:beauty_connect/features/services/screens/my_services_screen.dart';
import 'package:beauty_connect/features/services/screens/service_form_screen.dart';
import 'package:beauty_connect/features/services/screens/service_catalogue_screen.dart';
import 'package:beauty_connect/features/users/screens/users_screen.dart';
import 'package:beauty_connect/core/widgets/photos.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

String wall(Duration fromNow) {
  final d = DateTime.now().add(fromNow);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}T${two(d.hour)}:${two(d.minute)}:00.000Z';
}

final stamp = DateTime.now().toUtc().toIso8601String();
Map<String, dynamic> person(int id, String role) => {
      'id': id,
      'firstName': id == 1 ? 'Amina-Christelle' : 'Léa',
      'lastName': id == 1 ? 'Njoya Mbarga' : 'Mballa',
      'email': 'p$id@example.com',
      'phone': '+237690000000',
      'role': role,
      'location': 'Douala, Bonapriso',
      'isVerified': id == 1,
      'createdAt': stamp,
      'updatedAt': stamp,
    };
Map<String, dynamic> service() => {
      'id': 7,
      'name': 'Tresses collées avec rajouts et soin hydratant',
      'description': 'Prestation soignée, matériel fourni.',
      'price': '18000.00',
      'durationMinutes': 120,
      'category': 'Hair',
      'isAvailable': true,
      'technicianId': 1,
      'technician': person(1, 'technician'),
      'createdAt': stamp,
      'updatedAt': stamp,
    };
Map<String, dynamic> booking(
        {String status = 'confirmed',
        String fee = 'held',
        Duration at = const Duration(hours: 30),
        Map<String, dynamic> more = const {}}) =>
    {
      'id': 'b1',
      'customerId': 2,
      'technicianId': 1,
      'serviceId': 7,
      'dateTime': wall(at),
      'status': status,
      'price': '18000.00',
      'feeAmount': 500,
      'feeStatus': fee,
      'expiresAt': DateTime.now()
          .add(const Duration(minutes: 14))
          .toUtc()
          .toIso8601String(),
      'cancelTerms': {'refundable': false},
      'service': service(),
      'customer': person(2, 'customer'),
      'technician': person(1, 'technician'),
      'createdAt': stamp,
      'updatedAt': stamp,
      ...more,
    };

Map<String, dynamic> message(int from, String content) => {
      'id': 'm$from',
      'senderId': from,
      'receiverId': from == 1 ? 2 : 1,
      'content': content,
      'isRead': false,
      'timestamp': stamp,
      'createdAt': stamp,
      'updatedAt': stamp,
    };

/// Un faux serveur : ce qu'il renvoie, et ce que l'application lui a envoyé.
class Server {
  Map<String, dynamic> current = booking();
  String role = 'customer';
  String payment = 'pending';
  final sent = <String>[];

  Future<http.Response> answer(http.Request r) async {
    final path = r.url.path.split('/api').last;
    if (r.method != 'GET') sent.add('${r.method} $path ${r.body}');
    final pay = {
      'id': 'p1',
      'kind': 'booking_fee',
      'bookingId': 'b1',
      'amount': 500,
      'status': payment,
      'createdAt': stamp
    };
    final Object body = switch (path) {
      '/auth/me' => person(role == 'customer' ? 2 : 1, role),
      '/services' || '/services/my-services' => [service()],
      '/services/7' => service(),
      '/bookings' => r.method == 'POST'
          ? {'booking': current}
          : [current],
      '/bookings/technician/1' => [current],
      '/bookings/b1' => current,
      '/bookings/b1/status' => {'booking': current, 'message': 'ok'},
      '/availability/1/slots' => {
          'slots': ['09:00', '09:30', '13:00', '17:30']
        },
      '/reviews/technician/1' => {
          'reviews': [
            {
              'rating': 4,
              'comment': 'Très bien',
              'customer': {'firstName': 'Marc'}
            }
          ]
        },
      '/payments/config' => {
          'enabled': true,
          'fee': 500,
          'payWithinMinutes': 15,
          'minPayout': 1000,
          'plans': {'basic': 0, 'pro': 5000, 'premium': 12000}
        },
      '/payments/earnings' => {
          'available': 1250,
          'waiting': 250,
          'minPayout': 1000,
          'entries': [
            {'amount': 250, 'kind': 'fee_share', 'createdAt': stamp}
          ],
          'payouts': [
            {'amount': 2000, 'status': 'requested', 'createdAt': stamp}
          ]
        },
      '/payments' => {
          'payments': [
            {...pay, 'status': 'refund_due'}
          ]
        },
      '/payments/booking-fee' => {'payment': pay},
      '/payments/p1' => {'payment': pay},
      '/subscriptions/mine' => {
          'subscription': {'plan': 'pro', 'expiresAt': stamp}
        },
      '/availability/me' => {
          'availability': [
            {
              'dayOfWeek': 1,
              'isEnabled': true,
              'slots': ['09:00', '12:00', '14:00', '19:00']
            },
            {'dayOfWeek': 0, 'isEnabled': false, 'slots': []}
          ]
        },
      '/verification/status' => {
          'verification': {'status': 'rejected', 'notes': 'Photo floue'}
        },
      '/favorites/ids' => {
          'ids': [1]
        },
      '/services/technician/1' => [service()],
      '/auth/profile/stats' => {'completed': 12, 'ratingAvg': 4.6},
      '/auth/users/1' => person(1, 'technician'),
      '/auth/users' => {
          'users': [person(1, 'technician')]
        },
      '/messages/conversations' => [
          {
            'user': person(1, 'technician'),
            'lastMessage': message(1, 'À demain, pensez à venir cheveux secs'),
            'unreadCount': 2
          }
        ],
      '/messages/conversations/1' => [
          message(2, 'Bonjour, faut-il apporter les rajouts ?'),
          message(1, 'Non, tout est compris dans le prix.'),
        ],
      '/notifications' => {
          'success': true,
          'data': [
            {
              'id': 'n1',
              'userId': 2,
              'title': 'Rendez-vous confirmé',
              'message': 'Amina-Christelle vous attend demain à 09:00',
              'type': 'booking',
              'isRead': false,
              'relatedId': 'b1',
              'createdAt': stamp,
              'updatedAt': stamp
            }
          ]
        },
      _ => {'message': 'ok'},
    };
    return http.Response.bytes(utf8.encode(jsonEncode(body)), 200,
        headers: {'content-type': 'application/json; charset=utf-8'});
  }
}

Future<void> tapOn(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 100,
      scrollable: find.byType(Scrollable).first);
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
}

void screen(String name, Widget Function() build,
    {void Function(Server)? given,
    Future<void> Function(WidgetTester, Server)? then}) {
  testWidgets(name, (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'auth_token': 't'});
    final server = Server();
    given?.call(server);
    // dire quel élément déborde, pas seulement qu'un élément déborde
    final report = FlutterError.onError;
    FlutterError.onError = (details) {
      for (final line in details.toString().split('\n')) {
        if (line.contains('file:///') || line.contains('overflowed')) {
          debugPrint('↳ $line');
        }
      }
      report?.call(details);
    };
    addTearDown(() => FlutterError.onError = report);
    await http.runWithClient(() async {
      final auth = AuthProvider();
      await auth.getCurrentUser();
      await tester.pumpWidget(MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider(create: (_) => ServiceProvider()),
            ChangeNotifierProvider(create: (_) => BookingProvider()),
            ChangeNotifierProvider(create: (_) => FavoritesProvider()),
            ChangeNotifierProvider(create: (_) => NotificationProvider()),
            ChangeNotifierProvider(create: (_) => MessageProvider()),
            ChangeNotifierProvider(create: (_) => ReviewProvider()),
          ],
          child: MaterialApp.router(
              theme: ThemeData(fontFamily: 'Inter'),
              builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                      textScaler: const TextScaler.linear(1.3),
                      disableAnimations: true),
                  child: child!),
              routerConfig: GoRouter(routes: [
                GoRoute(path: '/', builder: (_, __) => build()),
              ], errorBuilder: (_, state) => Text('→ ${state.uri}')))));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      await then?.call(tester, server);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      FlutterError.onError = report;
    }, () => MockClient(server.answer));
  });
}

void main() {
  // un appui à côté doit faire échouer le test, pas passer inaperçu
  WidgetController.hitTestWarningShouldBeFatal = true;
  setUpAll(() async {
    await initializeDateFormatting('fr');
    // la vraie police : celle des tests est deux fois plus large
    final inter = FontLoader('Inter');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      inter.addFont(File('google_fonts/Inter-$weight.ttf')
          .readAsBytes()
          .then((b) => ByteData.view(b.buffer)));
    }
    await inter.load();
  });

  test('dates, montants et numéros', () {
    final now = DateTime(2026, 12, 29, 15);
    expect(whenIs(DateTime(2026, 12, 29, 16), now: now),
        'Aujourd’hui à 16:00');
    expect(whenIs(DateTime(2026, 12, 30, 9, 30), now: now), 'Demain à 09:30');
    expect(whenIs(DateTime(2027, 1, 2, 10), now: now),
        'Samedi 2 janvier à 10:00');
    expect(cfa(12000).replaceAll('\u00a0', ' '), '12 000 CFA');
    expect(isMobileMoney('+237 6 77 12 34 56'), isTrue);
    expect(isMobileMoney('233 42 11 11'), isFalse);
  });

  screen('accueil client : le rendez-vous à venir est en tête',
      () => const CustomerHomeScreen(), then: (tester, _) async {
    expect(find.text('Votre prochain rendez-vous'), findsOneWidget);
    // sans photo, ses initiales dans l'en-tête, qui ouvrent son profil
    await tester.tap(find.byType(MyFace));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('→ /profile'), findsOneWidget);
  });
  screen('accueil client : il reste à payer', () => const CustomerHomeScreen(),
      given: (s) => s.current = booking(status: 'pending', fee: 'unpaid'),
      then: (tester, _) async {
        expect(find.textContaining('pour garder votre place'), findsOneWidget);
      });
  screen('accueil prestataire : une demande', () => const TechnicianHomeScreen(),
      given: (s) {
        s.role = 'technician';
        s.current = booking(status: 'pending');
      },
      then: (tester, _) async {
        expect(find.text('Une demande attend votre réponse'), findsOneWidget);
      });
  screen('accueil prestataire : un client qui n’a pas payé n’apparaît pas',
      () => const TechnicianHomeScreen(),
      given: (s) {
        s.role = 'technician';
        s.current = booking(status: 'pending', fee: 'unpaid');
      },
      then: (tester, _) async {
        expect(find.textContaining('Léa'), findsNothing);
      });
  screen('prestation', () => const ServiceDetailScreen(serviceId: '7'),
      then: (tester, _) async {
    expect(find.text('Voir les heures libres'), findsOneWidget);
  });

  screen('réserver : seulement les heures du serveur',
      () => const BookingScreen(serviceId: 7), then: (tester, server) async {
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('10:00'), findsNothing);
    await tester.ensureVisible(find.text('13:00'));
    await tester.pump();
    await tester.tap(find.text('13:00'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('à 13:00'), findsOneWidget);
    expect(find.textContaining('maintenant pour garder'), findsOneWidget);
  });

  screen('payer : un mauvais numéro n’est pas envoyé, un bon attend le client',
      () => const DepositPaymentScreen(bookingId: 'b1'),
      given: (s) => s.current = booking(status: 'pending', fee: 'unpaid'),
      then: (tester, server) async {
        final button = find.textContaining('Payer');
        // le soir, la date est plus longue et le champ passe sous l'écran
        await tester.scrollUntilVisible(find.byType(TextField), 100,
            scrollable: find.byType(Scrollable).first);
        await tester.enterText(find.byType(TextField), '233421111');
        await tapOn(tester, button.last);
        await tester.pump();
        expect(find.textContaining('9 chiffres'), findsOneWidget);
        expect(server.sent, isEmpty);
        await tester.enterText(find.byType(TextField), '677 12 34 56');
        await tapOn(tester, button.last);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 100));
        expect(server.sent.single, contains('/payments/booking-fee'));
        expect(find.text('Confirmez sur votre téléphone'), findsOneWidget);
        server.payment = 'paid';
        server.current = booking();
        await tester.pump(const Duration(seconds: 4));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('C’est réservé'), findsOneWidget);
      });

  screen('rendez-vous : l’annulation dit ce qu’elle coûte',
      () => const BookingDetailScreen(bookingId: 'b1'),
      then: (tester, server) async {
    await tester.scrollUntilVisible(find.text('Annuler'), 120,
        scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(ListView).first, const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Annuler'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.textContaining('ne sont pas rendus'), findsOneWidget);
    expect(server.sent, isEmpty);
  });
  screen('rendez-vous : le prestataire accepte ou refuse',
      () => const BookingDetailScreen(bookingId: 'b1'),
      given: (s) {
        s.role = 'technician';
        s.current = booking(status: 'pending');
      },
      then: (tester, server) async {
        await tester.tap(find.text('Accepter'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(server.sent.single, contains('"confirmed"'));
      });
  screen('rendez-vous : le prestataire doit répondre à une contestation',
      () => const BookingDetailScreen(bookingId: 'b1'),
      given: (s) {
        s.role = 'technician';
        s.current = booking(
            status: 'completed',
            fee: 'settled',
            at: const Duration(hours: -5),
            more: {
              'dispute': {
                'id': 3,
                'status': 'open',
                'statement': 'Pas conforme',
                'answer': null
              }
            });
      },
      then: (tester, _) async {
        expect(find.text('Donner ma version'), findsOneWidget);
      });
  screen('contester : il faut un motif',
      () => const DisputeScreen(bookingId: 'b1'), then: (tester, server) async {
    await tester.tap(find.text('Envoyer'));
    await tester.pump();
    expect(server.sent, isEmpty);
  });
  screen('gains', () => const EarningsScreen(), then: (tester, _) async {
    expect(find.textContaining('Demander'), findsOneWidget);
  });
  screen('paiements', () => const PaymentsScreen(), then: (tester, _) async {
    expect(find.textContaining('Remboursement en préparation'), findsOneWidget);
  });
  screen('formule', () => const SubscriptionScreen());

  screen('premières pages', () => const OnboardingScreen(),
      then: (tester, _) async {
    await tester.tap(find.text('Suivant'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Une heure vraiment libre'), findsOneWidget);
  });
  screen('client ou prestataire', () => const RoleSelectionScreen(),
      then: (tester, _) async {
    await tester.tap(find.text('Prendre rendez-vous'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('/register'), findsOneWidget);
  });
  screen('connexion : aucun bouton qui ne mène à rien',
      () => const LoginScreen(), then: (tester, server) async {
    expect(find.text('Google'), findsNothing);
    await tapOn(tester, find.text('Se connecter'));
    await tester.pump();
    expect(server.sent, isEmpty);
  });
  screen('inscription prestataire',
      () => const RegisterScreen(initialRole: 'technician'));
  screen('mot de passe oublié', () => const ForgotPasswordScreen());
  screen('nouveau mot de passe', () => const ResetPasswordScreen(token: ''));

  screen('recherche : un mot sans résultat propose de tout afficher',
      () => const ServicesScreen(), then: (tester, _) async {
    expect(find.textContaining('Tresses collées'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    await tapOn(tester, find.text('Tout afficher'));
    await tester.pump();
    expect(find.textContaining('Tresses collées'), findsOneWidget);
  });
  screen('page du prestataire',
      () => const ServiceCatalogueScreen(serviceId: '1'),
      then: (tester, _) async {
    expect(find.text('Identité vérifiée'), findsOneWidget);
    expect(find.text('Écrire à Amina-Christelle'), findsOneWidget);
  });
  screen('une prestation ne se publie pas sans photo',
      () => const ServiceFormScreen(), then: (tester, server) async {
    final fields = find.byType(TextFormField);
    Future<void> fill(int i, String text) async {
      await tester.ensureVisible(fields.at(i));
      await tester.enterText(fields.at(i), text);
    }

    await fill(0, 'Tresses');
    await fill(1, '8000');
    await tester.tap(find.text('Publier'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Ajoutez une photo de votre travail.'), findsOneWidget);
    expect(server.sent, isEmpty);
  });
  screen('modifier une prestation',
      () => const ServiceFormScreen(serviceId: '7'),
      then: (tester, _) async {
    expect(find.text('Autres photos'), findsOneWidget);
  });
  screen('mes prestations', () => const MyServicesScreen(),
      given: (s) => s.role = 'technician');

  screen('rendez-vous du client', () => const BookingsScreen(),
      then: (tester, _) async {
    expect(find.text('À venir 1'), findsOneWidget);
    expect(find.text('Confirmé'), findsOneWidget);
  });
  screen('agenda : une demande s’accepte depuis la liste',
      () => const TechnicianBookingsScreen(),
      given: (s) {
        s.role = 'technician';
        s.current = booking(status: 'pending');
      },
      then: (tester, server) async {
        await tapOn(tester, find.text('Accepter'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(server.sent.single, contains('"confirmed"'));
        await tester.pump(const Duration(milliseconds: 300));
      });
  screen('agenda : un client qui n’a pas payé n’est pas à accepter',
      () => const TechnicianBookingsScreen(),
      given: (s) {
        s.role = 'technician';
        s.current = booking(status: 'pending', fee: 'unpaid');
      },
      then: (tester, _) async {
        expect(find.text('Accepter'), findsNothing);
      });

  screen('messages', () => const MessagesScreen(), then: (tester, _) async {
    expect(find.text('Amina-Christelle Njoya Mbarga'), findsOneWidget);
  });
  screen('conversation : ni « en ligne » ni « lu » inventés',
      () => const ChatScreen(userId: '1'), then: (tester, server) async {
    expect(find.text('Amina-Christelle Njoya Mbarga'), findsOneWidget);
    expect(find.textContaining('En ligne'), findsNothing);
    expect(find.textContaining('lu'), findsNothing);
  });
  screen('nouveau message', () => const UsersScreen());
  screen('notifications', () => const NotificationsScreen(),
      then: (tester, _) async {
    expect(find.text('à l’instant'), findsOneWidget);
  });

  screen('profil : les vrais chiffres', () => const ProfileScreen(),
      then: (tester, _) async {
    expect(find.text('12 rendez-vous honorés'), findsOneWidget);
  });
  screen('profil du prestataire', () => const ProfileScreen(),
      given: (s) => s.role = 'technician',
      then: (tester, _) async {
        expect(find.textContaining('4,6 sur 5'), findsOneWidget);
        expect(find.text('Ajouter ma photo'), findsOneWidget);
      });
  screen('favoris', () => const FavoritesScreen(), then: (tester, _) async {
    expect(find.textContaining('À partir de'), findsOneWidget);
  });
  screen('avis : le vrai rendez-vous',
      () => const ReviewScreen(bookingId: 'b1'), then: (tester, server) async {
    expect(find.text('Amina-Christelle Njoya Mbarga'), findsOneWidget);
    await tester.tap(find.text('Publier'));
    expect(server.sent, isEmpty);
  });
  screen('aide', () => const HelpSupportScreen());
  screen('confidentialité', () => const PrivacyPolicyScreen());
  screen('réglage des notifications', () => const NotificationSettingsScreen());
  screen('horaires : la pause est envoyée au serveur',
      () => const AvailabilityScreen(), then: (tester, server) async {
    expect(find.text('19:00'), findsOneWidget);
    await tester.tap(find.text('Enregistrer'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(server.sent.single,
        contains('["09:00","12:00","14:00","19:00"]'));
  });
  screen('vérification : le motif du refus vient du serveur',
      () => const VerificationScreen(), then: (tester, server) async {
    expect(find.text('Dossier refusé : Photo floue'), findsOneWidget);
    await tester.tap(find.text('Envoyer'), warnIfMissed: false);
    expect(server.sent, isEmpty);
  });
}
