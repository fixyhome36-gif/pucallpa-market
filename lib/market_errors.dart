import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// A message deliberately written for the app's customers.
class MarketUserException implements Exception {
  const MarketUserException(this.message);

  final String message;
}

class OrderConfirmationUnknown implements Exception {
  const OrderConfirmationUnknown(this.cause);

  final Object cause;
}

const _serviceUnavailable =
    'Estamos teniendo problemas en este momento. Inténtalo en unos minutos.';
const _sessionExpired = 'Tu sesión venció. Inicia sesión para continuar.';
const _orderUnconfirmed =
    'No pudimos confirmar si tu pedido se registró. Revisa Mis pedidos antes de intentarlo de nuevo.';

// P0001 alone does not mean the server message is safe to show.
const _marketMessages = {
  'Acceso reservado a administración.',
  'Indica un motivo de 5 a 250 caracteres.',
  'Entrega no disponible.',
  'Solo puedes rechazar una entrega pendiente de aceptación.',
  'Cambio de estado no permitido.',
  'Inicia sesión.',
  'Pedido no disponible.',
  'Todas las entregas ya fueron rechazadas.',
  'El pedido ya está en preparación. Contacta a soporte.',
  'Indica el motivo de cancelación.',
  'Inicia sesión para confirmar tu pedido.',
  'Revisa tu carrito.',
  'Revisa los datos de entrega.',
  'La zona no tiene cobertura.',
  'Un producto o comercio ya no está disponible.',
  'Stock insuficiente. Actualiza tu carrito.',
  'Revisa las indicaciones del producto.',
  'Los precios cambiaron. Actualiza y revisa el total antes de confirmar.',
};

String friendlyError(
  Object error, {
  String fallback = _serviceUnavailable,
  StackTrace? stackTrace,
}) {
  if (stackTrace != null) logMarketError(error, stackTrace);
  if (error is MarketUserException) return error.message;
  if (error is OrderConfirmationUnknown) return _orderUnconfirmed;

  final transportMessage = switch (error) {
    http.ClientException(:final message) => message.toLowerCase(),
    AuthRetryableFetchException(:final message) => message.toLowerCase(),
    _ => '',
  };
  if (transportMessage.contains('network is unreachable') ||
      transportMessage.contains('internet disconnected') ||
      transportMessage.contains('not connected to the internet')) {
    return 'No tienes conexión a internet. Revisa tu Wi-Fi o tus datos móviles.';
  }

  if (error is AuthSessionMissingException) return _sessionExpired;
  if (error is AuthException) {
    return switch (error.code) {
      'invalid_credentials' => 'Correo o contraseña incorrectos.',
      'email_not_confirmed' => 'Confirma tu correo antes de iniciar sesión.',
      'email_address_invalid' => 'Revisa tu correo o usa otra dirección.',
      'email_address_not_authorized' =>
        'No pudimos enviar un correo a esa dirección. Prueba con otra.',
      'over_email_send_rate_limit' =>
        'Espera unos minutos antes de pedir otro correo.',
      'over_request_rate_limit' =>
        'Demasiados intentos. Espera unos minutos antes de reintentar.',
      'otp_expired' => 'El código venció. Solicita uno nuevo.',
      'weak_password' => 'Elige una contraseña más segura.',
      'same_password' => 'Elige una contraseña distinta a la anterior.',
      'session_expired' ||
      'session_not_found' ||
      'refresh_token_not_found' ||
      'refresh_token_already_used' ||
      'bad_jwt' => _sessionExpired,
      _ => fallback,
    };
  }
  if (error is PostgrestException) {
    if (error.code == 'PGRST301' || error.code == 'PGRST303') {
      return _sessionExpired;
    }
    if (error.code == 'P0001' && _marketMessages.contains(error.message)) {
      return error.message;
    }
  }
  return fallback;
}

void logMarketError(Object error, StackTrace stackTrace) {
  if (!kDebugMode) return;
  final cause = error is OrderConfirmationUnknown ? error.cause : error;
  final code = switch (cause) {
    AuthException(:final code) => code,
    PostgrestException(:final code) => code,
    StorageException(:final statusCode) => statusCode,
    _ => null,
  };
  debugPrint(
    '[Pucallpa Market] ${cause.runtimeType}${code == null ? '' : ' ($code)'}',
  );
  debugPrintStack(stackTrace: stackTrace, maxFrames: 8);
}
