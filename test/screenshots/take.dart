// Photographs the real app (its own navigation, theme and fonts) with invented data:
//   flutter test test/screenshots/take.dart
// The pictures are written to build/screens. Not named *_test.dart, so an ordinary `flutter test` skips it.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:beauty_connect/core/providers/analytics_provider.dart';
import 'package:beauty_connect/core/providers/auth_provider.dart';
import 'package:beauty_connect/core/providers/booking_provider.dart';
import 'package:beauty_connect/core/providers/chat_provider.dart';
import 'package:beauty_connect/core/providers/favorites_provider.dart';
import 'package:beauty_connect/core/providers/message_provider.dart';
import 'package:beauty_connect/core/providers/notification_provider.dart';
import 'package:beauty_connect/core/providers/profile_provider.dart';
import 'package:beauty_connect/core/providers/review_provider.dart';
import 'package:beauty_connect/core/providers/service_provider.dart';
import 'package:beauty_connect/core/router/app_router.dart';
import 'package:beauty_connect/main.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file/local.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens_test.dart' as fake;

final _stamp = DateTime.now().toUtc().toIso8601String();

Map<String, dynamic> _person(int id, String first, String last, String place,
        String specialty, double? rating) =>
    {
      ...fake.person(id, 'technician'),
      'firstName': first,
      'lastName': last,
      'location': place,
      'specialty': specialty,
      'bio': 'Sur rendez-vous, à domicile ou au salon.',
      'isVerified': id != 5,
      'ratingAvg': rating,
      'reviewsCount': rating == null ? 0 : 10 + id,
    };

final _people = {
  1: _person(1, 'Amina', 'Njoya', 'Douala, Bonapriso', 'Coiffure', 4.8),
  3: _person(3, 'Joël', 'Mbarga', 'Douala, Akwa', 'Barbier', 4.6),
  4: _person(4, 'Sarah', 'Essomba', 'Yaoundé, Bastos', 'Massage', 4.9),
  5: _person(5, 'Nadia', 'Tchoumi', 'Douala, Deïdo', 'Ongles', null),
};

Map<String, dynamic> _service(int id, int who, String name, int price,
        int minutes, String category, String photo) =>
    {
      ...fake.service(),
      'id': id,
      'name': name,
      'description':
          'Matériel fourni. Venez avec les cheveux propres et démêlés.',
      'price': '$price.00',
      'durationMinutes': minutes,
      'category': category,
      'imageUrl': '/uploads/images/$photo.jpg',
      'images': [
        if (who == 1)
          for (final p in ['salon', 'care', 'braids'])
            if (p != photo)
              {
                'id': id * 10,
                'serviceId': id,
                'imageUrl': '/uploads/images/$p.jpg',
                'createdAt': _stamp
              }
      ],
      'technicianId': who,
      'technician': _people[who],
    };

final _services = [
  _service(7, 1, 'Tresses collées', 8000, 120, 'Hair', 'braids'),
  _service(8, 3, 'Coupe et barbe', 5000, 45, 'Barber', 'cut'),
  _service(9, 4, 'Massage relaxant', 12000, 60, 'Massage', 'massage'),
  _service(10, 5, 'Pose gel et nail art', 9000, 90, 'Nails', 'nailart'),
  _service(11, 1, 'Soin hydratant', 5000, 30, 'Hair', 'care'),
];

/// The server of the tests, with a fuller catalogue.
class _Server extends fake.Server {
  /// That many days ahead, at ten in the morning.
  static Duration _at10(Duration at) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + at.inDays, 10)
            .difference(now) +
        const Duration(seconds: 30);
  }

  Map<String, dynamic> _visit(String id, int service, Duration at,
          {String status = 'confirmed', String fee = 'held'}) =>
      {
        ...fake.booking(status: status, fee: fee, at: _at10(at)),
        'id': id,
        'price': _services[service]['price'],
        'service': _services[service],
        'technician': _services[service]['technician'],
      };

  @override
  Future<http.Response> answer(http.Request r) async {
    final path = r.url.path.split('/api').last;
    final mine =
        _services.where((s) => s['technicianId'] == 1).toList(growable: false);
    final visits = [
      _visit('b1', 0, const Duration(hours: 26)),
      _visit('b2', 4, const Duration(days: 3), status: 'pending'),
      if (role == 'customer') _visit('b3', 2, const Duration(days: 6)),
    ];
    final Object? body = switch (path) {
      '/auth/me' when role == 'technician' => {
          ..._people[1]!,
          'isVerified': false
        },
      '/services' => _services,
      '/services/my-services' || '/services/technician/1' => mine,
      '/services/7' => _services.first,
      '/bookings' || '/bookings/technician/1' when r.method == 'GET' => visits,
      '/bookings/b1' => visits.first,
      '/bookings/b4' =>
        _visit('b4', 0, const Duration(hours: 26), status: 'pending', fee: 'unpaid'),
      '/auth/users/1' => _people[1],
      '/verification/status' => {
          'verification': {'status': 'none'}
        },
      '/messages/conversations' => [
          {
            'user': _people[1],
            'lastMessage': fake.message(1, 'Non, tout est compris.'),
            'unreadCount': 2
          },
          {
            'user': _people[3],
            'lastMessage': fake.message(3, 'Merci, à samedi !'),
            'unreadCount': 0
          }
        ],
      '/notifications' => {
          'success': true,
          'data': [
            for (final (i, (type, title, text)) in const [
              (
                'booking',
                'Rendez-vous confirmé',
                'Amina Njoya vous attend demain.'
              ),
              (
                'payment',
                'Paiement reçu',
                '500 CFA pour garder votre place.'
              ),
            ].indexed)
              {
                'id': 'n$i',
                'userId': 2,
                'title': title,
                'message': text,
                'type': type,
                'isRead': i > 0,
                'createdAt': _stamp,
                'updatedAt': _stamp
              }
          ]
        },
      _ => null,
    };
    return body == null
        ? super.answer(r)
        : http.Response.bytes(utf8.encode(jsonEncode(body)), 200,
            headers: {'content-type': 'application/json; charset=utf-8'});
  }
}

/// Answers the app's photo requests with the pictures of this folder.
class _Photos implements BaseCacheManager {
  @override
  Stream<FileResponse> getFileStream(String url,
      {String? key, Map<String, String>? headers, bool? withProgress}) {
    final file = const LocalFileSystem()
        .file('test/screenshots/photos/${url.split('/').last}');
    return Stream.value(FileInfo(file, FileSource.Cache,
        DateTime.now().add(const Duration(days: 1)), url));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The icon and text fonts, which tests replace by squares otherwise.
Future<void> _fonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json'));
  for (final family in manifest as List) {
    final loader = FontLoader(family['family'] as String);
    for (final font in family['fonts'] as List) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

/// The pages of one person; a name ending in « -bas » is photographed scrolled down.
void _tour(String who, List<(String, String)> pages) {
  testWidgets(who, (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    tester.view.padding = const FakeViewPadding(top: 94, bottom: 68);
    tester.view.viewPadding = const FakeViewPadding(top: 94, bottom: 68);
    addTearDown(tester.view.reset);
    debugDisableShadows = false;
    SharedPreferences.setMockInitialValues({
      'has_seen_onboarding': true,
      if (who != 'visiteur') 'auth_token': 't',
    });
    final server = _Server()
      ..role = who == 'prestataire' ? 'technician' : 'customer';
    final frame = GlobalKey();
    final problems = <String>[];
    await http.runWithClient(() async {
      final auth = AuthProvider();
      if (who != 'visiteur') await auth.initialize();
      AppRouter.router.go(pages.first.$1);
      await tester.pumpWidget(RepaintBoundary(
          key: frame,
          child: MultiProvider(providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider(create: (_) => ProfileProvider()),
            ChangeNotifierProvider(create: (_) => ServiceProvider()),
            ChangeNotifierProvider(create: (_) => BookingProvider()),
            ChangeNotifierProvider(create: (_) => ReviewProvider()),
            ChangeNotifierProvider(create: (_) => AnalyticsProvider()),
            ChangeNotifierProvider(create: (_) => ChatProvider()),
            ChangeNotifierProvider(create: (_) => MessageProvider()),
            ChangeNotifierProvider(create: (_) => NotificationProvider()),
            ChangeNotifierProvider(create: (_) => FavoritesProvider()),
          ], child: const MyApp())));
      for (final (path, name) in pages) {
        AppRouter.router.go(path);
        for (var round = 0; round < 6; round++) {
          if (round == 3 && name.endsWith('-bas')) {
            await tester.drag(find.byType(Scrollable).first, const Offset(0, -620));
          }
          for (var i = 0; i < 5; i++) {
            await tester.pump(const Duration(milliseconds: 120));
          }
          // pictures load outside the test clock
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 150));
          });
        }
        // let the photos finish fading in
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        final problem = tester.takeException();
        if (problem != null) problems.add('$name: $problem');
        await tester.runAsync(() async {
          final picture = await (frame.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage(pixelRatio: 2);
          final bytes =
              await picture.toByteData(format: ui.ImageByteFormat.png);
          final file = File('build/screens/$who-$name.png');
          file.createSync(recursive: true);
          file.writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    }, () => MockClient(server.answer));
    debugDisableShadows = true;
    expect(problems, isEmpty);
  });
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr');
    await _fonts();
    CachedNetworkImageProvider.defaultCacheManager = _Photos();
  });
  _tour('visiteur', [
    ('/onboarding', '01-bienvenue'),
    ('/role-selection', '02-choix'),
    ('/login', '03-connexion'),
    ('/register', '04-inscription'),
  ]);
  _tour('client', [
    ('/home', '01-accueil'),
    ('/home', '01b-accueil-bas'),
    ('/services', '02-recherche'),
    ('/service/7', '03-prestation'),
    ('/create-booking/7', '04-reserver'),
    ('/deposit/b4', '05-paiement'),
    ('/bookings', '06-rendez-vous'),
    ('/booking-detail/b1', '07-detail'),
    ('/messages', '08-messages'),
    ('/chat/1', '09-conversation'),
    ('/notifications', '10-notifications'),
    ('/service-catalogue/1', '11-page-prestataire'),
    ('/favorites', '12-favoris'),
    ('/review/b1', '13-avis'),
    ('/profile', '14-profil'),
  ]);
  _tour('prestataire', [
    ('/technician-home', '01-accueil'),
    ('/technician-bookings', '02-agenda'),
    ('/my-services', '03-prestations'),
    ('/add-service', '04-ajouter'),
    ('/availability', '05-horaires'),
    ('/earnings', '06-gains'),
    ('/verification', '07-verification'),
    ('/profile', '08-profil'),
  ]);
}
