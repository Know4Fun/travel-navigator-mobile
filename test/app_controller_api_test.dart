import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:travel_navigator_app/controllers/app_controller.dart';
import 'package:travel_navigator_app/models/prototype_session.dart';
import 'package:travel_navigator_app/models/travel_request.dart';
import 'package:travel_navigator_app/network/api_client.dart';

void main() {
  test(
    'streams a saved itinerary and reloads the same remote session',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final seenPaths = <String>[];
      final requestBodies = <String, Map<String, dynamic>>{};
      final planPrompts = <String>[];
      var planNumber = 0;
      final remoteSession = <String, dynamic>{
        'id': 'server-session-1',
        'title': '大同与北京五日游',
        'destination': '大同和北京',
        'created_at': '2026-12-04T00:00:00Z',
        'updated_at': '2026-12-04T00:00:00Z',
        'messages': <Map<String, dynamic>>[],
        'latest_itinerary': _itinerary(),
        'latest_telemetry': {'aios_runtime_mode': 'mock', 'cache_hits': 2},
      };

      server.listen((request) async {
        final bodyText = await utf8.decoder.bind(request).join();
        seenPaths.add(request.uri.path);
        if (request.method == 'POST' &&
            request.uri.path == '/api/v1/sessions') {
          requestBodies[request.uri.path] = jsonDecode(bodyText);
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({'session': remoteSession}));
        } else if (request.method == 'POST' &&
            request.uri.path.endsWith('/plan/stream')) {
          requestBodies[request.uri.path] = jsonDecode(bodyText);
          final prompt = requestBodies[request.uri.path]!['prompt'] as String;
          planPrompts.add(prompt);
          planNumber++;
          final runId = 'run-$planNumber';
          final itinerary = _itinerary(executiveSummary: '已保存：$prompt');
          (remoteSession['messages'] as List<Map<String, dynamic>>).addAll([
            {
              'role': 'user',
              'content': prompt,
              'metadata': {
                'run_id': runId,
                'request': requestBodies[request.uri.path],
              },
            },
            {
              'role': 'assistant',
              'content': '已保存：$prompt',
              'metadata': {'run_id': runId, 'title': itinerary['title']},
            },
          ]);
          remoteSession['latest_itinerary'] = itinerary;
          remoteSession['latest_telemetry'] = {
            'aios_runtime_mode': 'mock',
            'run_id': runId,
            'cache_hits': 2,
            'cached_partitions': ['stays', 'transport'],
          };
          request.response.headers.contentType = ContentType(
            'text',
            'event-stream',
            charset: 'utf-8',
          );
          final events = [
            {
              'event': 'session_started',
              'data': {
                'run_id': runId,
                'aios_runtime_mode': 'mock',
                'execution_mode': 'concurrent',
              },
            },
            {
              'event': 'itinerary_ready',
              'data': {
                'itinerary': itinerary,
                'telemetry': remoteSession['latest_telemetry'],
              },
            },
          ];
          final bytes = utf8.encode(
            events.map((event) => 'data: ${jsonEncode(event)}\n\n').join(),
          );
          for (var offset = 0; offset < bytes.length; offset += 7) {
            request.response.add(
              bytes.sublist(offset, (offset + 7).clamp(0, bytes.length)),
            );
            await request.response.flush();
          }
        } else if (request.method == 'GET' &&
            request.uri.path == '/api/v1/sessions/server-session-1') {
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({'session': remoteSession}));
        } else if (request.method == 'GET' &&
            request.uri.path == '/api/v1/sessions') {
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            jsonEncode({
              'sessions': [remoteSession],
            }),
          );
        } else if (request.method == 'POST' &&
            request.uri.path == '/api/v1/benchmark') {
          requestBodies[request.uri.path] = jsonDecode(bodyText);
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            jsonEncode({
              'benchmark': {
                'provider_mode': 'mock',
                'serial_total_ms': 5400,
                'concurrent_total_ms': 3000,
                'time_reduction_pct': 44.4,
                'speedup_ratio': 1.8,
              },
            }),
          );
        } else {
          request.response.statusCode = HttpStatus.notFound;
          request.response.write('not found');
        }
        await request.response.close();
      });

      final client = ApiClient(
        baseUri: Uri(scheme: 'http', host: '127.0.0.1', port: server.port),
      );
      final controller = AppController(apiClient: client);
      final request = TravelRequest.fromForm(
        prompt: '上海出发，大同和北京五天',
        destination: '大同和北京',
        days: '5',
        budget: '7500',
        preferences: '历史文化',
        executionMode: 'serial',
        modelPreset: 'qwen3-edge',
      ).request!;

      await controller.plan(request);

      final session = controller.activeSession!;
      expect(session.id, 'server-session-1');
      expect(session.status, SessionStatus.completed);
      expect(session.itinerary?.days, hasLength(5));
      expect(session.itinerary?.estimatedTotalCny, 6000);
      expect(session.itinerary?.markdownReport, '# 大同与北京五日游');
      expect(session.itinerary?.sources.single.title, 'OpenStreetMap POI');
      expect(session.telemetry?['cache_hits'], 2);
      expect(session.events.map((event) => event.title), [
        'AIOS 内核已就绪',
        '行程规划完成',
      ]);
      expect(requestBodies['/api/v1/sessions/server-session-1/plan/stream'], {
        'prompt': '上海出发，大同和北京五天',
        'destination': '大同和北京',
        'days': 5,
        'budget_cny': 7500,
        'preferences': ['历史文化'],
        'execution_mode': 'serial',
        'model_preset': 'qwen3-edge',
      });

      await controller.plan(
        TravelRequest.fromForm(
          prompt: '餐饮全部改为素食',
          days: '5',
          budget: '7500',
        ).request!,
        sessionId: session.id,
      );
      expect(planPrompts, ['上海出发，大同和北京五天', '餐饮全部改为素食']);
      expect(session.id, 'server-session-1');
      expect(session.itinerary?.days, hasLength(5));
      expect(session.assistantMessages, hasLength(2));
      expect(session.telemetry?['cached_partitions'], ['stays', 'transport']);

      final benchmark = await controller.runBenchmark(request);
      expect(benchmark['serial_total_ms'], 5400);
      expect(benchmark['concurrent_total_ms'], 3000);
      expect(session.benchmark?['time_reduction_pct'], 44.4);
      expect(requestBodies['/api/v1/benchmark'], request.toJson());

      controller.clearSessionCache();
      await controller.refreshSessions();
      final reopened = await controller.openSession('server-session-1');
      expect(reopened.id, session.id);
      expect(reopened.userPrompts, ['上海出发，大同和北京五天', '餐饮全部改为素食']);
      expect(reopened.assistantMessages, ['已保存：上海出发，大同和北京五天', '已保存：餐饮全部改为素食']);
      expect(reopened.itinerary?.days, hasLength(5));
      expect(planPrompts, hasLength(2));
      expect(seenPaths, contains('/api/v1/sessions/server-session-1'));

      controller.dispose();
      client.close();
      await server.close(force: true);
    },
  );

  test(
    'keeps a failed prompt and retries only after another plan call',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      var planCalls = 0;
      final remoteSession = <String, dynamic>{
        'id': 'retry-session',
        'title': '重试测试',
        'destination': '北京',
        'created_at': '2026-12-04T00:00:00Z',
        'updated_at': '2026-12-04T00:00:00Z',
        'messages': <Map<String, dynamic>>[],
        'latest_itinerary': null,
        'latest_telemetry': null,
      };
      server.listen((request) async {
        final bodyText = await utf8.decoder.bind(request).join();
        if (request.method == 'POST' &&
            request.uri.path == '/api/v1/sessions') {
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({'session': remoteSession}));
        } else if (request.method == 'POST' &&
            request.uri.path.endsWith('/plan/stream')) {
          planCalls++;
          final prompt =
              (jsonDecode(bodyText) as Map<String, dynamic>)['prompt']
                  as String;
          (remoteSession['messages'] as List<Map<String, dynamic>>).add({
            'role': 'user',
            'content': prompt,
            'metadata': {
              'run_id': planCalls == 1 ? 'failed-run' : 'retry-run',
              'request': jsonDecode(bodyText),
            },
          });
          if (planCalls == 1) {
            request.response.statusCode = HttpStatus.serviceUnavailable;
            request.response.headers.contentType = ContentType.json;
            request.response.write(jsonEncode({'detail': 'mock 暂时不可用'}));
          } else {
            final itinerary = _itinerary(executiveSummary: '重试后完成');
            (remoteSession['messages'] as List<Map<String, dynamic>>).add({
              'role': 'assistant',
              'content': '重试后完成',
              'metadata': {'run_id': 'retry-run'},
            });
            remoteSession['latest_itinerary'] = itinerary;
            remoteSession['latest_telemetry'] = {
              'aios_runtime_mode': 'mock',
              'run_id': 'retry-run',
            };
            request.response.headers.contentType = ContentType(
              'text',
              'event-stream',
              charset: 'utf-8',
            );
            request.response.write(
              'data: ${jsonEncode({
                'event': 'session_started',
                'data': {'run_id': 'retry-run', 'aios_runtime_mode': 'mock'},
              })}\n\n'
              'data: ${jsonEncode({
                'event': 'itinerary_ready',
                'data': {'itinerary': itinerary, 'telemetry': remoteSession['latest_telemetry']},
              })}\n\n',
            );
          }
        } else if (request.method == 'GET' &&
            request.uri.path == '/api/v1/sessions/retry-session') {
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({'session': remoteSession}));
        } else {
          request.response.statusCode = HttpStatus.notFound;
          request.response.write('not found');
        }
        await request.response.close();
      });

      final client = ApiClient(
        baseUri: Uri(scheme: 'http', host: '127.0.0.1', port: server.port),
      );
      final controller = AppController(apiClient: client);
      final request = TravelRequest.fromForm(
        prompt: '上海出发去北京五天',
        days: '5',
      ).request!;

      await controller.plan(request);
      final session = controller.activeSession!;
      expect(planCalls, 1);
      expect(session.status, SessionStatus.failed);
      expect(session.errorMessage, contains('mock 暂时不可用'));
      expect(session.userPrompts, ['上海出发去北京五天']);

      await controller.plan(request, sessionId: session.id);
      expect(planCalls, 2);
      expect(session.status, SessionStatus.completed);
      expect(session.itinerary?.days, hasLength(5));

      controller.dispose();
      client.close();
      await server.close(force: true);
    },
  );

  test('reloads a committed result after the SSE stream disconnects', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    var planCalls = 0;
    final itinerary = _itinerary();
    final remoteSession = <String, dynamic>{
      'id': 'committed-session',
      'title': '已提交行程',
      'destination': '大同和北京',
      'created_at': '2026-12-04T00:00:00Z',
      'updated_at': '2026-12-04T00:00:00Z',
      'messages': <Map<String, dynamic>>[],
      'latest_itinerary': null,
      'latest_telemetry': null,
    };
    server.listen((request) async {
      final bodyText = await utf8.decoder.bind(request).join();
      if (request.method == 'POST' && request.uri.path == '/api/v1/sessions') {
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'session': remoteSession}));
      } else if (request.method == 'POST' &&
          request.uri.path.endsWith('/plan/stream')) {
        planCalls++;
        final prompt =
            (jsonDecode(bodyText) as Map<String, dynamic>)['prompt'] as String;
        final runId = planCalls == 1 ? 'disconnect-run' : 'uncommitted-run';
        if (planCalls == 1) {
          remoteSession
            ..['messages'] = [
              {
                'role': 'user',
                'content': prompt,
                'metadata': {
                  'run_id': runId,
                  'request': jsonDecode(bodyText),
                },
              },
              {
                'role': 'assistant',
                'content': itinerary['executive_summary'],
                'metadata': {'run_id': runId},
              },
            ]
            ..['latest_itinerary'] = itinerary
            ..['latest_telemetry'] = {
              'aios_runtime_mode': 'mock',
              'run_id': runId,
            };
        } else {
          (remoteSession['messages'] as List<Map<String, dynamic>>).add({
            'role': 'user',
            'content': prompt,
            'metadata': {
              'run_id': runId,
              'request': jsonDecode(bodyText),
            },
          });
        }
        request.response.headers.contentType = ContentType(
          'text',
          'event-stream',
          charset: 'utf-8',
        );
        request.response.write(
          'data: ${jsonEncode({
            'event': 'session_started',
            'data': {'aios_runtime_mode': 'mock', 'run_id': runId},
          })}\n\n',
        );
      } else if (request.method == 'GET' &&
          request.uri.path == '/api/v1/sessions/committed-session') {
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'session': remoteSession}));
      } else {
        request.response.statusCode = HttpStatus.notFound;
        request.response.write('not found');
      }
      await request.response.close();
    });

    final client = ApiClient(
      baseUri: Uri(scheme: 'http', host: '127.0.0.1', port: server.port),
    );
    final controller = AppController(apiClient: client);
    final request = TravelRequest.fromForm(
      prompt: '上海出发，大同和北京五天',
      days: '5',
    ).request!;

    await controller.plan(request);
    final session = controller.activeSession!;
    expect(planCalls, 1);
    expect(session.status, SessionStatus.completed);
    expect(session.itinerary?.days, hasLength(5));
    expect(session.assistantMessages, [itinerary['executive_summary']]);

    await controller.plan(
      TravelRequest.fromForm(prompt: '把餐饮改成素食', days: '5').request!,
      sessionId: session.id,
    );
    expect(planCalls, 2);
    expect(session.status, SessionStatus.failed);
    expect(session.itineraryRunId, 'disconnect-run');
    expect(session.userPrompts, ['上海出发，大同和北京五天', '把餐饮改成素食']);
    expect(session.assistantMessages, [itinerary['executive_summary']]);

    controller.clearSessionCache();
    final reopened = await controller.openSession('committed-session');
    expect(reopened.status, SessionStatus.failed);
    expect(reopened.lastRequest?.prompt, '把餐饮改成素食');
    expect(reopened.itineraryRunId, 'disconnect-run');

    controller.dispose();
    client.close();
    await server.close(force: true);
  });
}

Map<String, dynamic> _itinerary({
  String executiveSummary = '已为你安排五天的大同和北京行程。',
}) => {
  'title': '大同与北京五日游',
  'city_route_summary': '大同 → 北京',
  'executive_summary': executiveSummary,
  'markdown_report': '# 大同与北京五日游',
  'provenance_summary': [
    {
      'provider': 'osm_nominatim',
      'source_title': 'OpenStreetMap POI',
      'source_url': 'https://nominatim.openstreetmap.org/',
    },
  ],
  'solved_plan': {
    'city_sequence': [
      {'city': '大同'},
      {'city': '北京'},
    ],
    'days': [
      for (var day = 1; day <= 5; day++)
        {
          'day_index': day,
          'date_label': '第 $day 天',
          'city': day < 3 ? '大同' : '北京',
          'theme': '古建与人文',
          'weather': '晴',
          'slots': [
            {
              'time_range': '09:00–12:00',
              'poi_name': '云冈石窟',
              'details': '世界文化遗产',
              'cost_cny': 100,
              'notes': '提前预约',
              'geo': {'lat': 40.1, 'lng': 113.3},
            },
          ],
        },
    ],
    'budget_ledger': {
      'total_budget_cny': 7500,
      'estimated_total_cny': 6000,
      'transport_cny': 1200,
      'accommodation_cny': 1800,
      'dining_cny': 1200,
      'tickets_cny': 900,
      'local_transit_cny': 900,
    },
  },
  'unverified_notices': [],
};
