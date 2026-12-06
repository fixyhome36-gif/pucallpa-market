import 'package:http/http.dart' as http;

// Bound every Auth/PostgREST request, including streamed response bodies.
class MarketHttpClient extends http.BaseClient {
  MarketHttpClient({http.Client? inner}) : _inner = inner ?? http.Client();
  final http.Client _inner;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner
        .send(request)
        .timeout(const Duration(seconds: 15));
    return http.StreamedResponse(
      response.stream.timeout(const Duration(seconds: 15)),
      response.statusCode,
      contentLength: response.contentLength,
      request: response.request,
      headers: response.headers,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
      reasonPhrase: response.reasonPhrase,
    );
  }

  @override
  void close() => _inner.close();
}
