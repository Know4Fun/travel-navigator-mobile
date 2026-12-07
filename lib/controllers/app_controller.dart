import 'package:flutter/foundation.dart';
import 'dart:math' as math;

import '../models/prototype_session.dart';
import '../models/travel_request.dart';
import '../network/api_client.dart';

class AppController extends ChangeNotifier {
  AppController({
    this.stepDelay = const Duration(milliseconds: 450),
    this.apiClient,
  });

  final Duration stepDelay;
  final ApiClient? apiClient;
  bool get usesApi => apiClient != null;
  final List<PrototypeSession> _sessions = [];
  int _nextId = 1;
  int _nextRunId = 1;
  String? _activeSessionId;

  List<PrototypeSession> get sessions => List.unmodifiable(_sessions);

  PrototypeSession? get activeSession => findSession(_activeSessionId);

  PrototypeSession? findSession(String? id) {
    if (id == null) return null;
    for (final session in _sessions) {
      if (session.id == id) return session;
    }
    return null;
  }

  List<PrototypeSession> searchSessions(String query) {
    final normalized = query.trim().toLowerCase();
    final results = _sessions.where((session) {
      if (normalized.isEmpty) return true;
      return session.searchableText.any(
        (value) => value.toLowerCase().contains(normalized),
      );
    }).toList();
    results.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return results;
  }

  void selectSession(String sessionId) {
    if (findSession(sessionId) == null) return;
    _activeSessionId = sessionId;
    notifyListeners();
  }

  void clearSessionCache() {
    _sessions.clear();
    _activeSessionId = null;
    notifyListeners();
  }

  Future<void> plan(TravelRequest request, {String? sessionId}) async {
    PrototypeSession? session = findSession(sessionId);
    if (session?.status == SessionStatus.planning) return;
    final isNewSession = session == null;

    if (session == null) {
      final now = DateTime.now();
      final destination =
          request.destination ?? _destinationFromPrompt(request.prompt);
      session = PrototypeSession(
        id: 'sample-${_nextId++}',
        title: request.prompt.length > 28
            ? '${request.prompt.substring(0, 28)}…'
            : request.prompt,
        destination: destination,
        createdAt: now,
      )..updatedAt = now;
      _sessions.add(session);
    }

    _activeSessionId = session.id;
    final now = DateTime.now();
    final localRunId = apiClient == null ? 'sample-run-${_nextRunId++}' : null;
    final userMessage = ConversationMessage(
      role: 'user',
      content: request.prompt,
      runId: localRunId,
      createdAt: now,
      metadata: request.toJson(),
    );
    session
      ..status = SessionStatus.planning
      ..lastRequest = request
      ..errorMessage = null
      ..activeRunId = localRunId
      ..messages.add(userMessage)
      ..updatedAt = now;
    notifyListeners();

    if (apiClient != null) {
      await _planWithApi(
        session,
        request,
        userMessage: userMessage,
        createRemoteSession: isNewSession || session.id.startsWith('sample-'),
      );
      return;
    }

    const events = [
      PlanningEvent('正在理解旅行需求', '提取出发地、目的地、天数与偏好'),
      PlanningEvent('正在搜索目的地信息', '整理交通、景点、餐饮与住宿线索'),
      PlanningEvent('正在安排每日路线', '校验行程节奏并核对预算'),
    ];
    for (final event in events) {
      if (stepDelay > Duration.zero) await Future<void>.delayed(stepDelay);
      session.events.add(
        PlanningEvent(event.title, event.detail, runId: localRunId),
      );
      notifyListeners();
    }

    final itinerary = _makeItinerary(request);
    session
      ..itinerary = itinerary
      ..itineraryRunId = localRunId
      ..status = SessionStatus.completed
      ..updatedAt = DateTime.now()
      ..messages.add(
        ConversationMessage(
          role: 'assistant',
          content:
              '已为你安排 ${itinerary.days.length} 天的${itinerary.route}行程，预算约 ¥${itinerary.estimatedTotalCny.toStringAsFixed(0)}。路线、每日安排和预算分项已整理完成。',
          runId: localRunId,
          createdAt: DateTime.now(),
        ),
      )
      ..events.add(
        PlanningEvent('行程规划完成', '路线、预算与注意事项已整理完成', runId: localRunId),
      );
    notifyListeners();
  }

  Future<void> _planWithApi(
    PrototypeSession session,
    TravelRequest request, {
    required ConversationMessage userMessage,
    required bool createRemoteSession,
  }) async {
    try {
      if (createRemoteSession) {
        final remote = await apiClient!.createSession(title: session.title);
        session.id = remote['id'] as String;
        _activeSessionId = session.id;
        session.title = remote['title'] as String? ?? session.title;
        notifyListeners();
      }

      final completed = await apiClient!.streamPlan(
        session.id,
        request,
        SseHandlers(
          onEvent: (event, data) {
            if (event == 'session_started') {
              final runId = data['run_id']?.toString();
              if (runId != null && runId.isNotEmpty) {
                session.activeRunId = runId;
                userMessage.runId = runId;
              }
            }
            session.events.add(
              PlanningEvent(
                _eventTitle(event, data),
                _eventDetail(event, data),
                runId: session.activeRunId,
                eventName: event,
                data: Map.unmodifiable(data),
              ),
            );
            session.updatedAt = DateTime.now();
            notifyListeners();
          },
          onComplete: (result) {
            final itinerary = _object(result['itinerary']);
            final telemetry = _object(result['telemetry']);
            if (itinerary == null) return;
            final resultRunId = telemetry?['run_id']?.toString();
            if (session.activeRunId == null ||
                resultRunId != session.activeRunId) {
              session
                ..status = SessionStatus.failed
                ..errorMessage = '收到的行程与当前请求不匹配，请重新载入会话。';
              notifyListeners();
              return;
            }
            _applyRemoteResult(
              session,
              itinerary,
              telemetry,
              runId: resultRunId,
            );
          },
          onError: (message) {
            session.errorMessage = message;
            session.status = SessionStatus.failed;
            notifyListeners();
          },
        ),
      );
      if (completed &&
          session.status == SessionStatus.completed &&
          session.itineraryRunId == session.activeRunId) {
        return;
      }

      session
        ..status = SessionStatus.failed
        ..errorMessage ??= '规划未完成。行程输入已保留，可由你决定是否重试。';
      await _reloadCommittedResult(
        session,
        expectedRunId: session.activeRunId,
        requestInFlight: true,
      );
      notifyListeners();
    } catch (error) {
      session
        ..status = SessionStatus.failed
        ..errorMessage = error.toString();
      notifyListeners();
    }
  }

  Future<void> _reloadCommittedResult(
    PrototypeSession session, {
    String? expectedRunId,
    bool requestInFlight = false,
  }) async {
    try {
      final detail = await apiClient!.fetchSession(session.id);
      final itinerary = _object(detail['latest_itinerary']);
      final telemetry = _object(detail['latest_telemetry']);
      final messages = (detail['messages'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((message) => Map<String, dynamic>.from(message))
          .toList();
      final pendingMessages = session.messages
          .where(
            (message) =>
                message.role == 'user' &&
                (message.runId == null || message.runId == expectedRunId),
          )
          .toList(growable: false);
      _replaceMessages(session, messages);
      for (final pending in pendingMessages) {
        final alreadyPersisted = session.messages.any(
          (message) =>
              message.role == 'user' &&
              message.content == pending.content &&
              (pending.runId == null || message.runId == pending.runId),
        );
        if (!alreadyPersisted) session.messages.add(pending);
      }
      if (itinerary != null) {
        final resultRunId = telemetry?['run_id']?.toString();
        _applyRemoteResult(
          session,
          itinerary,
          telemetry,
          runId: resultRunId,
          completeCurrentRun:
              !requestInFlight ||
              (expectedRunId != null && resultRunId == expectedRunId),
        );
      }
    } on Object {
      // Keep the stream failure visible; the next reload can try this read again.
    }
  }

  void _applyRemoteResult(
    PrototypeSession session,
    Map<String, dynamic> rawItinerary,
    Map<String, dynamic>? telemetry, {
    String? runId,
    bool completeCurrentRun = true,
  }) {
    final itinerary = _parseRemoteItinerary(rawItinerary);
    session
      ..rawItinerary = rawItinerary
      ..telemetry = telemetry
      ..itinerary = itinerary
      ..itineraryRunId = runId
      ..updatedAt = DateTime.now();
    if (completeCurrentRun &&
        (session.status != SessionStatus.planning ||
            session.activeRunId == runId)) {
      session
        ..status = SessionStatus.completed
        ..errorMessage = null;
    }
    final summary = itinerary.executiveSummary;
    final alreadyStored = session.messages.any(
      (message) =>
          message.role == 'assistant' &&
          message.runId == runId &&
          message.content == summary,
    );
    if (!alreadyStored && summary.isNotEmpty) {
      session.messages.add(
        ConversationMessage(
          role: 'assistant',
          content: summary,
          runId: runId,
          createdAt: DateTime.now(),
        ),
      );
    }
    notifyListeners();
  }

  void _replaceMessages(
    PrototypeSession session,
    List<Map<String, dynamic>> messages,
  ) {
    session.messages
      ..clear()
      ..addAll(
        messages.map((message) {
          final metadata = _object(message['metadata']) ?? const {};
          return ConversationMessage(
            role: message['role']?.toString() ?? '',
            content: message['content']?.toString() ?? '',
            runId: metadata['run_id']?.toString(),
            createdAt: DateTime.tryParse(
              message['created_at']?.toString() ?? '',
            ),
            metadata: metadata,
          );
        }),
      );
  }

  Future<void> refreshSessions({String query = ''}) async {
    if (apiClient == null) return;
    final remoteSessions = await apiClient!.listSessions(query: query);
    for (final remote in remoteSessions) {
      final id = remote['id']?.toString();
      if (id == null) continue;
      final updatedAt =
          DateTime.tryParse(remote['updated_at']?.toString() ?? '') ??
          DateTime.now();
      final createdAt =
          DateTime.tryParse(remote['created_at']?.toString() ?? '') ??
          updatedAt;
      var session = findSession(id);
      if (session == null) {
        session = PrototypeSession(
          id: id,
          title: remote['title']?.toString() ?? '旅行规划',
          destination: remote['destination']?.toString() ?? '',
          createdAt: createdAt,
        )..updatedAt = updatedAt;
        _sessions.add(session);
      } else {
        session
          ..title = remote['title']?.toString() ?? session.title
          ..destination =
              remote['destination']?.toString() ?? session.destination
          ..updatedAt = updatedAt;
      }
    }
    final remoteIds = remoteSessions
        .map((item) => item['id'].toString())
        .toSet();
    _sessions.removeWhere(
      (session) =>
          !session.id.startsWith('sample-') &&
          !remoteIds.contains(session.id) &&
          (query.isEmpty ||
              session.searchableText.any(
                (value) => value.toLowerCase().contains(query.toLowerCase()),
              )),
    );
    notifyListeners();
  }

  Future<PrototypeSession> openSession(String sessionId) async {
    final existing = findSession(sessionId);
    if (apiClient == null) {
      if (existing == null) throw StateError('行程会话已不存在');
      selectSession(sessionId);
      return existing;
    }
    final detail = await apiClient!.fetchSession(sessionId);
    final updatedAt =
        DateTime.tryParse(detail['updated_at']?.toString() ?? '') ??
        DateTime.now();
    final createdAt =
        DateTime.tryParse(detail['created_at']?.toString() ?? '') ?? updatedAt;
    final session =
        existing ??
        PrototypeSession(
          id: sessionId,
          title: detail['title']?.toString() ?? '旅行规划',
          destination: detail['destination']?.toString() ?? '',
          createdAt: createdAt,
        );
    session
      ..title = detail['title']?.toString() ?? session.title
      ..destination = detail['destination']?.toString() ?? session.destination
      ..updatedAt = updatedAt
      ..messages.clear();
    final messages = (detail['messages'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((message) => Map<String, dynamic>.from(message));
    for (final message in messages) {
      final content = message['content']?.toString() ?? '';
      final metadata = _object(message['metadata']) ?? const {};
      if (message['role'] == 'user' || message['role'] == 'assistant') {
        session.messages.add(
          ConversationMessage(
            role: message['role']?.toString() ?? '',
            content: content,
            runId: metadata['run_id']?.toString(),
            createdAt: DateTime.tryParse(
              message['created_at']?.toString() ?? '',
            ),
            metadata: metadata,
          ),
        );
      }
    }
    final lastMessage = session.messages.isEmpty ? null : session.messages.last;
    final lastUserMessage = session.messages.lastWhere(
      (message) => message.role == 'user',
      orElse: () => ConversationMessage(role: '', content: ''),
    );
    final requestMetadata =
        _object(lastUserMessage.metadata['request']) ??
        lastUserMessage.metadata;
    session.lastRequest = lastUserMessage.role == 'user'
        ? TravelRequest.fromJson(requestMetadata)
        : null;
    final itinerary = _object(detail['latest_itinerary']);
    final telemetry = _object(detail['latest_telemetry']);
    if (itinerary != null) {
      session
        ..rawItinerary = itinerary
        ..itinerary = _parseRemoteItinerary(itinerary)
        ..telemetry = telemetry
        ..activeRunId = telemetry?['run_id']?.toString()
        ..itineraryRunId = telemetry?['run_id']?.toString()
        ..status = SessionStatus.completed;
    }
    if (lastMessage != null && lastMessage.role == 'user') {
      session
        ..activeRunId = lastMessage.runId
        ..status = SessionStatus.failed
        ..errorMessage = '上一轮未完成。输入已保留，可由你决定是否重试。';
    } else if (itinerary == null) {
      session
        ..activeRunId = null
        ..status = SessionStatus.completed
        ..errorMessage = null;
    }
    if (existing == null) _sessions.add(session);
    _activeSessionId = sessionId;
    notifyListeners();
    return session;
  }

  Future<void> deleteSession(String sessionId) async {
    if (apiClient != null && !sessionId.startsWith('sample-')) {
      await apiClient!.deleteSession(sessionId);
    }
    _sessions.removeWhere((session) => session.id == sessionId);
    if (_activeSessionId == sessionId) _activeSessionId = null;
    notifyListeners();
  }

  Future<Map<String, dynamic>> runBenchmark(TravelRequest request) async {
    final result = apiClient == null
        ? <String, dynamic>{
            'prompt': request.prompt,
            'provider_mode': 'mock',
            'serial_total_ms': 5600,
            'concurrent_total_ms': 3200,
            'speedup_ratio': 1.75,
            'time_reduction_pct': 42.9,
            'meets_competition_target': true,
          }
        : await apiClient!.runBenchmark(request);
    final session = activeSession;
    if (session != null) session.benchmark = result;
    notifyListeners();
    return result;
  }

  PrototypeItinerary _makeItinerary(TravelRequest request) {
    final requestedDays = request.days ?? 5;
    final hasDatong =
        request.prompt.contains('大同') ||
        (request.destination?.contains('大同') ?? false);
    final cities = hasDatong
        ? ['大同', '大同', '北京', '北京', '北京']
        : ['北京', '北京', '北京', '北京', '北京'];
    const activityNames = [
      ['云冈石窟', '华严寺', '古城晚餐'],
      ['恒山悬空寺', '大同古城', '特色刀削面'],
      ['天安门广场', '故宫博物院', '王府井晚餐'],
      ['八达岭长城', '奥林匹克公园', '胡同漫步'],
      ['颐和园', '圆明园', '返程交通'],
    ];
    final days = List.generate(requestedDays, (i) {
      final city = i < cities.length ? cities[i] : cities.last;
      final items = activityNames[i % activityNames.length];
      return PrototypeDay(
        index: i + 1,
        dateLabel: '第 ${i + 1} 天',
        city: city,
        theme: i < 2 && hasDatong ? '古建与人文' : '城市探索',
        weather: i % 2 == 0 ? '晴间多云 · 12–21°C' : '多云 · 10–19°C',
        activities: List.generate(3, (j) {
          final cost = j == 1 ? 160.0 : 85.0;
          return PrototypeActivity(
            time: const ['09:00–11:30', '13:00–15:30', '17:30–19:00'][j],
            title: items[j],
            details: '建议预留充足游览时间，可根据现场情况灵活调整。',
            costCny: cost,
            note: j == 0 ? '提前查看预约与开放时间' : '步行与公共交通均可到达',
            latitude: city == '北京' ? 39.9 + (i * .008) : 40.1 + (i * .008),
            longitude: city == '北京' ? 116.4 + (j * .02) : 113.3 + (j * .02),
          );
        }),
      );
    });
    final budget = request.budgetCny ?? 7500;
    final estimated = budget * .88;
    return PrototypeItinerary(
      title: '${cities.first}与${cities[math.min(requestedDays - 1, 4)]}漫游',
      route: cities.take(requestedDays).toSet().join(' → '),
      days: days,
      totalBudgetCny: budget,
      estimatedTotalCny: estimated,
      budgetBreakdown: {
        '城际交通': estimated * .28,
        '住宿': estimated * .34,
        '餐饮': estimated * .20,
        '门票与市内交通': estimated * .18,
      },
      notices: const ['价格和开放时间以出行前官方信息为准。', '长城等热门景点请提前预约。'],
      executiveSummary:
          '已为你安排 ${days.length} 天的${cities.take(requestedDays).toSet().join('、')}行程。',
    );
  }

  PrototypeItinerary _parseRemoteItinerary(Map<String, dynamic> raw) {
    final solved = _object(raw['solved_plan']) ?? const <String, dynamic>{};
    final dayValues = (solved['days'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((day) => Map<String, dynamic>.from(day));
    final days = dayValues
        .map((day) {
          final index = (day['day_index'] as num?)?.toInt() ?? 1;
          final city = day['city']?.toString() ?? '待确认';
          final slots = (day['slots'] as List<dynamic>? ?? const [])
              .whereType<Map>()
              .map((slot) => Map<String, dynamic>.from(slot));
          return PrototypeDay(
            index: index,
            dateLabel: day['date_label']?.toString() ?? '第 $index 天',
            city: city,
            theme: day['theme']?.toString() ?? '城市探索',
            weather: day['weather']?.toString() ?? '天气以出行前预报为准',
            activities: slots
                .map((slot) {
                  final geo = _object(slot['geo']) ?? const <String, dynamic>{};
                  return PrototypeActivity(
                    time: slot['time_range']?.toString() ?? '',
                    title:
                        slot['poi_name']?.toString() ??
                        slot['title']?.toString() ??
                        '',
                    details: slot['details']?.toString() ?? '',
                    costCny: (slot['cost_cny'] as num?)?.toDouble() ?? 0,
                    note: slot['notes']?.toString() ?? '',
                    latitude:
                        (geo['lat'] as num?)?.toDouble() ??
                        (city == '北京' ? 39.9 : 40.1),
                    longitude:
                        (geo['lng'] as num?)?.toDouble() ??
                        (city == '北京' ? 116.4 : 113.3),
                  );
                })
                .toList(growable: false),
          );
        })
        .toList(growable: false);
    final ledger =
        _object(solved['budget_ledger']) ?? const <String, dynamic>{};
    final citySequence = (solved['city_sequence'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((value) => Map<String, dynamic>.from(value))
        .map((value) => value['city']?.toString() ?? '')
        .where((value) => value.isNotEmpty)
        .toSet();
    final notices = (raw['unverified_notices'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((value) => Map<String, dynamic>.from(value))
        .map((value) => value['message']?.toString() ?? '')
        .where((value) => value.isNotEmpty)
        .toList(growable: false);
    final sources = (raw['provenance_summary'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((value) => Map<String, dynamic>.from(value))
        .map(
          (value) => PrototypeSource(
            provider: value['provider']?.toString() ?? '',
            title: value['source_title']?.toString() ?? '',
            url: value['source_url']?.toString(),
          ),
        )
        .where(
          (source) => source.title.isNotEmpty || source.provider.isNotEmpty,
        )
        .toList(growable: false);
    final budget = (ledger['total_budget_cny'] as num?)?.toDouble() ?? 0;
    final estimated = (ledger['estimated_total_cny'] as num?)?.toDouble() ?? 0;
    return PrototypeItinerary(
      title: raw['title']?.toString() ?? '旅行行程',
      route: raw['city_route_summary']?.toString() ?? citySequence.join(' → '),
      days: days,
      totalBudgetCny: budget,
      estimatedTotalCny: estimated,
      budgetBreakdown: {
        '城际交通': (ledger['transport_cny'] as num?)?.toDouble() ?? 0,
        '住宿': (ledger['accommodation_cny'] as num?)?.toDouble() ?? 0,
        '餐饮': (ledger['dining_cny'] as num?)?.toDouble() ?? 0,
        '门票': (ledger['tickets_cny'] as num?)?.toDouble() ?? 0,
        '市内交通': (ledger['local_transit_cny'] as num?)?.toDouble() ?? 0,
      },
      notices: notices,
      sources: sources,
      executiveSummary: raw['executive_summary']?.toString() ?? '',
      markdownReport: raw['markdown_report']?.toString() ?? '',
    );
  }

  String _eventTitle(String event, Map<String, dynamic> data) =>
      switch (event) {
        'session_started' => 'AIOS 内核已就绪',
        'agent_start' => '${data['agent_name'] ?? '调度智能体'} 已启动',
        'tool_call' => '${data['tool_name'] ?? '规划工具'} 正在检索',
        'agent_done' => '${data['agent_name'] ?? '智能体'} 已完成',
        'solver_result' => '路线与预算已求解',
        'conflict_ticket' => '发现待处理冲突',
        'critic_result' => '行程质量审查完成',
        'blackboard_update' => '共享黑板分区已更新',
        'itinerary_ready' => '行程规划完成',
        'error' => '规划遇到问题',
        _ => event,
      };

  String _eventDetail(
    String event,
    Map<String, dynamic> data,
  ) => switch (event) {
    'session_started' =>
      '运行模式 ${data['aios_runtime_mode'] ?? 'standalone'} · ${data['execution_mode'] ?? 'concurrent'}',
    'tool_call' => '${data['provider'] ?? ''} · ${data['city'] ?? ''}',
    'solver_result' => '预算校验与每日时段安排完成',
    'conflict_ticket' => data['reason']?.toString() ?? '需要人工确认',
    'critic_result' => '评分 ${data['score'] ?? '—'}',
    'error' => data['message']?.toString() ?? '请稍后再试',
    _ => data['note']?.toString() ?? '已收到服务端进度',
  };

  Map<String, dynamic>? _object(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : null;

  String _destinationFromPrompt(String prompt) {
    for (final candidate in ['大理', '大同', '北京', '上海', '杭州', '成都']) {
      if (prompt.contains(candidate)) return candidate;
    }
    return '待确定目的地';
  }
}
