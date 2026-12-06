import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'market_errors.dart';

/// Only this public OAuth client ID belongs in the Android build.
const googleWebClientId = String.fromEnvironment(
  'GOOGLE_WEB_CLIENT_ID',
  defaultValue:
      '340077075821-r4d955b8j37fdkoc4d6qbp6t2fcp50f3.apps.googleusercontent.com',
);
bool get nativeGooglePlatform =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
bool get googleReady =>
    nativeGooglePlatform &&
    googleWebClientId.endsWith('.apps.googleusercontent.com');
Future<void>? _initialization;
Future<bool> signInWithNativeGoogle(
  SupabaseClient client, {
  String webClientId = googleWebClientId,
}) async {
  if (!nativeGooglePlatform ||
      !webClientId.endsWith('.apps.googleusercontent.com')) {
    throw const MarketUserException('Google todavía no está disponible.');
  }
  final sdk = GoogleSignIn.instance;
  try {
    await (_initialization ??= sdk.initialize(serverClientId: webClientId));
  } catch (_) {
    _initialization = null;
    rethrow;
  }
  try {
    final account = await sdk.authenticate();
    final token = account.authentication.idToken;
    if (token == null) {
      throw const MarketUserException('Google no pudo verificar la cuenta.');
    }
    final response = await client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: token,
    );
    if (response.session == null) {
      throw const MarketUserException(
        'No se pudo completar el acceso con Google. Inténtalo de nuevo.',
      );
    }
    return true;
  } on GoogleSignInException catch (e, stackTrace) {
    if (e.code == GoogleSignInExceptionCode.canceled) return false;
    logMarketError(e, stackTrace);
    throw const MarketUserException(
      'No se pudo entrar con Google. Inténtalo de nuevo o usa tu correo.',
    );
  }
}
