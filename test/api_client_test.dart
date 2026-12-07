import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:travel_navigator_app/models/travel_request.dart';
import 'package:travel_navigator_app/network/api_client.dart';

void main() {
  test(
    'posts structured request with bearer token and dispatches completion once',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final receivedHeaders = <String, String>{};
      var receivedBody = <String, dynamic>{};
      server.listen((request) async {
        receivedHeaders.addAll({
          'authorization':
              request.headers.value(HttpHeaders.authorizationHeader) ?? '',
          'content-type': request.headers.contentType?.mimeType ?? '',
        });
        receivedBody = jsonDecode(await utf8.decoder.bind(request).join());
        request.response.headers.contentType = ContentType(
          'text',
          'event-stream',
          charset: 'utf-8',
        );
        final frame = utf8.encode(
          'event: optional\ndata: not-json\n\n'
          'event: error\ndata: {"event":"error","data":{"message":"后端提示需要调整"}}\n\n'
          'event: itinerary_ready\ndata: {"event":"itinerary_ready","data":{"title":"大同和北京"}}\n\n'
          'event: itinerary_ready\ndata: {"event":"itinerary_ready","data":{"title":"重复结果"}}\n\n',
        );
        for (var index = 0; index < frame.length; index += 3) {
          request.response.add(
            frame.sublist(index, (index + 3).clamp(0, frame.length)),
          );
          await request.response.flush();
        }
        await request.response.close();
      });
      final client = ApiClient(
        baseUri: Uri(scheme: 'http', host: '127.0.0.1', port: server.port),
        bearerToken: () => 'private-test-code',
      );
      final events = <String>[];
      final completed = <Map<String, dynamic>>[];
      final errors = <String>[];

      final didComplete = await client.streamPlan(
        'session-1',
        TravelRequest.fromForm(
          prompt: '上海出发去北京',
          days: '5',
          executionMode: 'serial',
          modelPreset: 'qwen3-edge',
        ).request!,
        SseHandlers(
          onEvent: (event, _) => events.add(event),
          onComplete: completed.add,
          onError: errors.add,
        ),
      );

      expect(didComplete, isTrue);
      expect(receivedHeaders['authorization'], 'Bearer private-test-code');
      expect(receivedHeaders['content-type'], 'application/json');
      expect(receivedBody['days'], 5);
      expect(receivedBody['execution_mode'], 'serial');
      expect(receivedBody['model_preset'], 'qwen3-edge');
      expect(events, ['error', 'itinerary_ready', 'itinerary_ready']);
      expect(completed, hasLength(1));
      expect(completed.single['title'], '大同和北京');
      expect(errors, ['后端提示需要调整']);

      client.close();
      await server.close(force: true);
    },
  );
}
