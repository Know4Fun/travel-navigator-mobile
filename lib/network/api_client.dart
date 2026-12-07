import 'dart:convert';
import 'dart:io';

import '../models/travel_request.dart';
import 'sse_parser.dart';

typedef JsonObject = Map<String, dynamic>;

class SseHandlers {
  const SseHandlers({
    required this.onEvent,
    required this.onComplete,
    required this.onError,
  });

  final void Function(String event, JsonObject data) onEvent;
  final void Function(JsonObject result) onComplete;
  final void Function(String message) onError;
}

class ApiHttpException implements Exception {
  const ApiHttpException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({
    required this.baseUri,
    String? Function()? bearerToken,
    this.onUnauthorized,
    HttpClient? httpClient,
  }) : _bearerToken = bearerToken ?? _noToken,
       _httpClient = httpClient ?? HttpClient(),
       _ownsHttpClient = httpClient == null;

  final Uri baseUri;
  final String? Function() _bearerToken;
  final void Function()? onUnauthorized;
  final HttpClient _httpClient;
  final bool _ownsHttpClient;

  static String? _noToken() => null;

  void close() {
    if (_ownsHttpClient) _httpClient.close(force: true);
  }

  Future<JsonObject> fetchHealth() async {
    final response = await _request('GET', '/health');
    return _decodeObject(await _readBody(response));
  }

  Future<void> validateCode(String code) async {
    final response = await _request(
      'POST',
      '/auth/validate',
      body: {'code': code},
      includeBearer: false,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiHttpException(response.statusCode, '内测码无效或已失效');
    }
    await _readBody(response);
  }

  Future<List<JsonObject>> listSessions({String query = ''}) async {
    final uri = _apiUri('/sessions').replace(
      queryParameters: query.trim().isEmpty ? null : {'q': query.trim()},
    );
    final response = await _requestUri('GET', uri);
    final body = _decodeObject(await _readBody(response));
    return (body['sessions'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((value) => Map<String, dynamic>.from(value))
        .toList(growable: false);
  }

  Future<JsonObject> createSession({String title = '新旅行规划'}) async {
    final response = await _request(
      'POST',
      '/sessions',
      body: {'title': title},
    );
    final result = _decodeObject(await _readBody(response));
    return Map<String, dynamic>.from(result['session'] as Map);
  }

  Future<JsonObject> fetchSession(String sessionId) async {
    final response = await _request('GET', '/sessions/$sessionId');
    final result = _decodeObject(await _readBody(response));
    return Map<String, dynamic>.from(result['session'] as Map);
  }

  Future<void> deleteSession(String sessionId) async {
    final response = await _request('DELETE', '/sessions/$sessionId');
    await _readBody(response);
  }

  Future<JsonObject> runBenchmark(TravelRequest request) async {
    final response = await _request(
      'POST',
      '/benchmark',
      body: request.toJson(),
    );
    final result = _decodeObject(await _readBody(response));
    return Map<String, dynamic>.from(result['benchmark'] as Map);
  }

  Future<bool> streamPlan(
    String sessionId,
    TravelRequest request,
    SseHandlers handlers,
  ) async {
    try {
      final response = await _request(
        'POST',
        '/sessions/$sessionId/plan/stream',
        body: request.toJson(),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = await _readBody(response);
        handlers.onError(message.isEmpty ? '规划请求失败' : message);
        return false;
      }

      var completed = false;
      var receivedError = false;
      await const SseParser().parse(response, (frame) {
        JsonObject payload;
        try {
          payload = _decodeObject(frame.data);
        } on FormatException {
          return;
        }
        final eventName = payload['event'] is String
            ? payload['event'] as String
            : frame.event;
        final data = payload['data'] is Map
            ? Map<String, dynamic>.from(payload['data'] as Map)
            : payload;
        handlers.onEvent(eventName, data);
        if (eventName == 'error') {
          receivedError = true;
          handlers.onError(data['message']?.toString() ?? '规划执行失败');
        } else if (eventName == 'itinerary_ready' && !completed) {
          completed = true;
          handlers.onComplete(data);
        }
      });
      if (!completed && !receivedError) {
        handlers.onError('连接已中断，请重新载入行程后再决定是否重试。');
      }
      return completed;
    } on ApiHttpException catch (error) {
      handlers.onError(error.message);
      return false;
    } on SocketException {
      handlers.onError('无法连接规划服务，请检查网络后重试。');
      return false;
    } on HttpException {
      handlers.onError('规划连接中断，请重新载入行程后再决定是否重试。');
      return false;
    }
  }

  Future<HttpClientResponse> _request(
    String method,
    String path, {
    JsonObject? body,
    bool includeBearer = true,
  }) => _requestUri(
    method,
    _apiUri(path),
    body: body,
    includeBearer: includeBearer,
  );

  Future<HttpClientResponse> _requestUri(
    String method,
    Uri uri, {
    JsonObject? body,
    bool includeBearer = true,
  }) async {
    final request = await _httpClient.openUrl(method, uri);
    request.headers.set(
      HttpHeaders.acceptHeader,
      'application/json, text/event-stream',
    );
    if (includeBearer) {
      final token = _bearerToken();
      if (token != null && token.isNotEmpty) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
    }
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(jsonEncode(body)));
    }
    final response = await request.close();
    if (response.statusCode == HttpStatus.unauthorized &&
        includeBearer &&
        _bearerToken() != null) {
      onUnauthorized?.call();
    }
    if (response.statusCode >= 400 &&
        response.statusCode != HttpStatus.unauthorized) {
      final message = await _readBody(response);
      throw ApiHttpException(response.statusCode, message);
    }
    return response;
  }

  Uri _apiUri(String path) => baseUri.resolve('/api/v1$path');

  Future<String> _readBody(HttpClientResponse response) async {
    final text = await utf8.decoder.bind(response).join();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiHttpException(response.statusCode, _errorMessage(text));
    }
    return text;
  }

  String _errorMessage(String body) {
    try {
      final value = _decodeObject(body);
      return value['detail']?.toString() ?? '服务请求失败';
    } on FormatException {
      return body.isEmpty ? '服务请求失败' : body;
    }
  }

  JsonObject _decodeObject(String value) {
    final decoded = jsonDecode(value);
    if (decoded is! Map) throw const FormatException('Expected a JSON object');
    return Map<String, dynamic>.from(decoded);
  }
}
