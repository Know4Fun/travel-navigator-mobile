import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:travel_navigator_app/main.dart';
import 'package:travel_navigator_app/network/api_client.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('plans five days over REST and SSE, then reloads history', (
    tester,
  ) async {
    const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
    expect(apiBaseUrl, isNotEmpty, reason: 'Pass --dart-define=API_BASE_URL');

    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('执行设置'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('串行'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Qwen3 Edge').last);
    await tester.pumpAndSettle();
    expect(find.text('Qwen3 Edge'), findsOneWidget);
    expect(
      tester
          .widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>))
          .selected,
      {'serial'},
    );
    await tester.tapAt(const Offset(20, 100));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('trip-prompt')),
      '上海出发，大同和北京五天，总预算 7500 元',
    );
    await tester.tap(find.byTooltip('筛选条件'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('trip-destination')),
      '大同和北京',
    );
    await tester.enterText(find.byKey(const ValueKey('trip-days')), '5');
    await tester.enterText(find.byKey(const ValueKey('trip-budget')), '7500');
    await tester.tap(find.text('保存筛选'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('开始规划'));

    var completed = false;
    for (var second = 0; second < 180; second++) {
      await tester.pump(const Duration(seconds: 1));
      if (find.text('规划完成').evaluate().isNotEmpty) {
        completed = true;
        break;
      }
    }
    expect(
      completed,
      isTrue,
      reason: 'The mock planner should finish in 3 minutes',
    );
    expect(find.textContaining('五天'), findsWidgets);

    final itineraryAction = find.text('查看行程');
    await tester.scrollUntilVisible(
      itineraryAction,
      280,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(itineraryAction);
    await tester.pumpAndSettle();
    await tester.tap(itineraryAction);
    await tester.pumpAndSettle();
    expect(find.text('行程安排'), findsOneWidget);
    expect(find.textContaining('¥3575 / ¥7500'), findsOneWidget);

    final settingsClient = ApiClient(baseUri: Uri.parse(apiBaseUrl));
    try {
      final rows = await settingsClient.listSessions(query: '大同和北京');
      expect(rows, isNotEmpty);
      final saved = await settingsClient.fetchSession(
        rows.first['id'] as String,
      );
      final telemetry = Map<String, dynamic>.from(
        saved['latest_telemetry'] as Map,
      );
      expect(telemetry['execution_mode'], 'serial');
      final metrics = (telemetry['agent_metrics'] as List).whereType<Map>();
      expect(
        metrics.any(
          (metric) =>
              metric['model_used']?.toString().startsWith('qwen3-') ?? false,
        ),
        isTrue,
      );
    } finally {
      settingsClient.close();
    }

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const MainApp(key: ValueKey('fresh-client')));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('查看历史'));
    await tester.pumpAndSettle();
    expect(find.textContaining('大同和北京'), findsWidgets);
    await tester.tap(find.textContaining('大同和北京').last);
    await tester.pumpAndSettle();
    expect(find.text('本次行程摘要'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('conversation-composer')),
      '餐饮全部改为素食',
    );
    await tester.tap(find.byTooltip('发送追问'));
    final followupClient = ApiClient(baseUri: Uri.parse(apiBaseUrl));
    Map<String, dynamic>? persistedFollowup;
    try {
      for (var second = 0; second < 180; second++) {
        await tester.pump(const Duration(seconds: 1));
        final sessions = await followupClient.listSessions(
          query: '大同和北京',
        );
        if (sessions.isEmpty) continue;
        final detail = await followupClient.fetchSession(
          sessions.first['id'] as String,
        );
        final messages = detail['messages'] as List<dynamic>;
        if (messages.length >= 4 && messages.last['role'] == 'assistant') {
          persistedFollowup = detail;
          break;
        }
      }
      expect(persistedFollowup, isNotNull);
      final messages = persistedFollowup!['messages'] as List<dynamic>;
      expect(
        messages.where((message) => message['role'] == 'user'),
        hasLength(2),
      );
      expect(
        messages.where((message) => message['role'] == 'assistant'),
        hasLength(2),
      );
      final itinerary = Map<String, dynamic>.from(
        persistedFollowup['latest_itinerary'] as Map,
      );
      final solvedPlan = Map<String, dynamic>.from(
        itinerary['solved_plan'] as Map,
      );
      final days = solvedPlan['days'] as List<dynamic>;
      expect(days, hasLength(5));
      final diningText = days
          .whereType<Map>()
          .expand((day) => day['slots'] as List<dynamic>)
          .whereType<Map>()
          .where((slot) => slot['activity_type'] == '用餐')
          .map((slot) => slot['title']?.toString() ?? '')
          .join(' ');
      expect(diningText, contains('素斋'));
      expect(diningText, isNot(contains('烤鸭')));
      expect(diningText, isNot(contains('羊肉')));
      final telemetry = Map<String, dynamic>.from(
        persistedFollowup['latest_telemetry'] as Map,
      );
      expect(telemetry['cache_hits'] as num, greaterThanOrEqualTo(2));
      final cachedPartitions = (telemetry['partitions'] as List<dynamic>)
          .whereType<Map>()
          .where((partition) => partition['state'] == 'cached');
      expect(cachedPartitions.length, greaterThanOrEqualTo(2));
    } finally {
      followupClient.close();
    }

    await tester.pumpAndSettle(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('查看 AIOS 调度'));
    await tester.pumpAndSettle();
    expect(find.text('当前规划返回的调度数据'), findsOneWidget);
    expect(find.textContaining('cached'), findsAtLeastNWidgets(2));
    final benchmarkAction = find.text('运行串并行对比');
    await tester.scrollUntilVisible(
      benchmarkAction,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(benchmarkAction);
    var benchmarkCompleted = false;
    for (var second = 0; second < 180; second++) {
      await tester.pump(const Duration(seconds: 1));
      if (find.text('耗时缩减').evaluate().isNotEmpty) {
        benchmarkCompleted = true;
        break;
      }
    }
    expect(benchmarkCompleted, isTrue);
    expect(find.text('并行模式'), findsOneWidget);
    expect(find.text('串行模式'), findsOneWidget);
    expect(find.textContaining(' ms'), findsAtLeastNWidgets(2));
  });
}
