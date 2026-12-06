import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pucallpa_market/native_google.dart';
import 'package:pucallpa_market/market_errors.dart';
import 'backend_client_test.dart' as backend;

class AccountPicker extends GoogleSignInPlatform {
  InitParameters? initialized;
  String? nextToken = 'google-id-token-from-native-picker';
  bool canceled = false;
  @override
  Future<void> init(InitParameters params) async {
    initialized = params;
  }

  @override
  bool supportsAuthenticate() => true;
  @override
  Future<AuthenticationResults> authenticate(
    AuthenticateParameters params,
  ) async {
    if (canceled) {
      throw const GoogleSignInException(
        code: GoogleSignInExceptionCode.canceled,
      );
    }
    return AuthenticationResults(
      user: const GoogleSignInUserData(
        email: 'buyer@example.invalid',
        id: 'google-subject',
      ),
      authenticationTokens: AuthenticationTokenData(idToken: nextToken),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const webClientId = '123-test.apps.googleusercontent.com';
  final picker = AccountPicker();
  setUpAll(() {
    GoogleSignInPlatform.instance = picker;
  });
  setUp(() {
    picker.nextToken = 'google-id-token-from-native-picker';
    picker.canceled = false;
  });
  SupabaseClient connect(
    List<http.Request> requests, {
    int status = 200,
    bool emptySession = false,
  }) {
    final client = SupabaseClient(
      'https://market.example.invalid',
      'public-test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        requests.add(request);
        expect(request.url.path, '/auth/v1/token');
        expect(request.url.queryParameters['grant_type'], 'id_token');
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        expect(payload['provider'], 'google');
        expect(payload['id_token'], picker.nextToken);
        return http.Response(
          jsonEncode(
            status == 401
                ? {'msg': 'Invalid ID token', 'error_code': 'bad_jwt'}
                : emptySession
                ? {}
                : jsonDecode(backend.session(backend.firstUser)),
          ),
          status,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    return client;
  }

  test(
    'Native account token is sent to Supabase and opens a Supabase session',
    () async {
      final requests = <http.Request>[];
      final client = connect(requests);
      expect(
        await signInWithNativeGoogle(client, webClientId: webClientId),
        true,
      );
      expect(picker.initialized?.serverClientId, webClientId);
      expect(client.auth.currentSession, isNotNull);
      expect(client.auth.currentUser?.id, backend.firstUser);
      expect(requests, hasLength(1));
    },
  );
  test('Canceling the native picker does not send a login request', () async {
    picker.canceled = true;
    final requests = <http.Request>[];
    final client = connect(requests);
    expect(
      await signInWithNativeGoogle(client, webClientId: webClientId),
      false,
    );
    expect(requests, isEmpty);
    expect(client.auth.currentSession, isNull);
  });
  test('A Google account without an ID token cannot start a session', () async {
    picker.nextToken = null;
    final requests = <http.Request>[];
    final client = connect(requests);
    await expectLater(
      signInWithNativeGoogle(client, webClientId: webClientId),
      throwsA(
        isA<MarketUserException>().having(
          (error) => error.message,
          'message',
          'Google no pudo verificar la cuenta.',
        ),
      ),
    );
    expect(requests, isEmpty);
    expect(client.auth.currentSession, isNull);
  });
  test(
    'A rejected Google token cannot authenticate using local profile data',
    () async {
      final client = connect([], status: 401);
      await expectLater(
        signInWithNativeGoogle(client, webClientId: webClientId),
        throwsA(isA<AuthException>()),
      );
      expect(client.auth.currentSession, isNull);
    },
  );
  test('A token exchange without a session does not report success', () async {
    final client = connect([], emptySession: true);
    await expectLater(
      signInWithNativeGoogle(client, webClientId: webClientId),
      throwsA(isA<AuthException>()),
    );
    expect(client.auth.currentSession, isNull);
  });
}
