import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:pucallpa_market/market_state.dart';
import 'package:pucallpa_market/market_errors.dart';
import 'backend_client_test.dart' as backend;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Google metadata initializes a profile; edited name and removed photo take precedence',
    () async {
      final client = backend.ApiFixture().client();
      final data =
          jsonDecode(backend.session(backend.firstUser))
              as Map<String, dynamic>;
      data['user']['user_metadata'] = {
        'full_name': 'David Gonzales',
        'avatar_url': 'https://example.invalid/google.jpg',
      };
      await client.auth.setInitialSession(jsonEncode(data));
      final market = MarketState(persist: false, client: client);
      addTearDown(() async {
        market.dispose();
        await client.dispose();
      });
      await market.load(refreshCatalog: false);
      expect(market.displayName, 'David Gonzales');
      expect(market.firstName, 'David');
      expect(market.avatarUrl, 'https://example.invalid/google.jpg');
      await market.saveProfile('David del barrio', '');
      expect(market.displayName, 'David del barrio');
      market.avatarRemoved = true;
      expect(market.avatarUrl, isNull);
      await expectLater(
        market.setProfilePhoto(Uint8List(2097153)),
        throwsA(isA<MarketUserException>()),
      );
      await expectLater(
        market.setProfilePhoto(Uint8List(20)),
        throwsA(isA<MarketUserException>()),
      );
      await client.auth.signOut();
      await Future<void>.delayed(Duration.zero);
      expect(market.displayName, isEmpty);
      expect(market.avatarUrl, isNull);
    },
  );
}
