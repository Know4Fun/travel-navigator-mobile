import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travel_navigator_app/controllers/app_controller.dart';
import 'package:travel_navigator_app/models/prototype_session.dart';
import 'package:travel_navigator_app/models/travel_request.dart';
import 'package:travel_navigator_app/screens/conversation_screen.dart';
import 'package:travel_navigator_app/screens/history_screen.dart';
import 'package:travel_navigator_app/screens/itinerary_screen.dart';
import 'package:travel_navigator_app/screens/planning_screen.dart';
import 'package:travel_navigator_app/services/itinerary_export_actions.dart';

void main() {
  TravelRequest request(String prompt) => TravelRequest.fromForm(
    prompt: prompt,
    destination: '大同和北京',
    days: '5',
    budget: '7500',
  ).request!;

  test(
    'sample plan emits ordered progress and follow-up reuses its session',
    () async {
      final controller = AppController(stepDelay: Duration.zero);
      final firstRun = controller.plan(request('上海出发，去大同和北京五天'));

      await firstRun;

      final sessionId = controller.activeSession!.id;
      expect(controller.activeSession!.events.map((event) => event.title), [
        '正在理解旅行需求',
        '正在搜索目的地信息',
        '正在安排每日路线',
        '行程规划完成',
      ]);
      expect(controller.activeSession!.assistantMessages, hasLength(1));
      expect(controller.activeSession!.itinerary?.days, hasLength(5));

      await controller.plan(request('餐饮全部改为素食'), sessionId: sessionId);

      expect(controller.activeSession!.id, sessionId);
      expect(controller.activeSession!.userPrompts, hasLength(2));
      expect(controller.activeSession!.assistantMessages, hasLength(2));
      expect(controller.activeSession!.status, SessionStatus.completed);
    },
  );

  testWidgets('conversation shows progress and completed summary', (
    tester,
  ) async {
    final controller = AppController(stepDelay: const Duration(seconds: 1));
    final run = controller.plan(request('上海出发，去大同和北京五天'));
    await tester.pumpWidget(
      MaterialApp(home: ConversationScreen(controller: controller)),
    );
    expect(find.text('正在规划'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await run;
    await tester.pumpAndSettle();

    expect(find.text('规划完成'), findsOneWidget);
    expect(find.textContaining('大同'), findsWidgets);
    expect(find.byTooltip('查看行程'), findsOneWidget);
  });

  testWidgets('conversation renders multi-turn messages in send order', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = AppController(stepDelay: Duration.zero);
    await controller.plan(request('第一轮：上海去北京五天'));
    final session = controller.activeSession!;
    await controller.plan(request('第二轮：餐饮改成素食'), sessionId: session.id);

    await tester.pumpWidget(
      MaterialApp(home: ConversationScreen(controller: controller)),
    );
    await tester.pumpAndSettle();

    final firstPrompt = tester.getTopLeft(find.text('第一轮：上海去北京五天'));
    final firstReplyText = session.messages
        .firstWhere((message) => message.role == 'assistant')
        .content;
    final firstReply = tester.getTopLeft(find.text(firstReplyText).first);
    final secondPrompt = tester.getTopLeft(find.text('第二轮：餐饮改成素食'));
    expect(firstPrompt.dy, lessThan(firstReply.dy));
    expect(firstReply.dy, lessThan(secondPrompt.dy));
    expect(find.text('本次行程摘要'), findsOneWidget);
  });

  testWidgets('results open on itinerary and expose map and AIOS tabs', (
    tester,
  ) async {
    final controller = AppController(stepDelay: Duration.zero);
    await controller.plan(request('上海出发，去大同和北京五天'));
    controller.activeSession!.benchmark = {
      'serial_total_ms': 5400,
      'concurrent_total_ms': 3000,
      'time_reduction_pct': 44.4,
    };
    await tester.pumpWidget(
      MaterialApp(home: ItineraryScreen(session: controller.activeSession!)),
    );

    expect(find.text('行程安排'), findsOneWidget);
    expect(find.text('行程详情'), findsOneWidget);
    expect(find.text('第 1 天'), findsOneWidget);
    final daySelectorTop = tester.getTopLeft(find.text('第 1 天').first).dy;
    await tester.drag(find.byType(ListView).first, const Offset(0, -360));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('第 1 天').first).dy, daySelectorTop);
    await tester.drag(find.byType(ListView).first, const Offset(0, 360));
    await tester.pumpAndSettle();
    await tester.tap(find.text('地图查看').first);
    await tester.pumpAndSettle();
    expect(find.text('路线地图 · 大同'), findsOneWidget);
    expect(find.text('云冈石窟'), findsWidgets);
    await tester.tap(find.text('地图'));
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsOneWidget);
    final tileLayer = tester.widget<TileLayer>(find.byType(TileLayer));
    expect(tileLayer.tileProvider, isA<NetworkTileProvider>());
    expect(
      (tileLayer.tileProvider as NetworkTileProvider).cachingProvider,
      isNotNull,
    );
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    expect(find.text('第 2 天'), findsWidgets);
    await tester.tap(find.text('AIOS'));
    await tester.pumpAndSettle();
    expect(find.text('调度遥测'), findsOneWidget);
    expect(find.text('缓存命中'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('5400 ms'),
      240,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('5400 ms'), findsOneWidget);
    expect(find.text('3000 ms'), findsOneWidget);
    expect(find.text('44.4%'), findsOneWidget);
  });

  testWidgets('AIOS screen opens before itinerary and updates with progress', (
    tester,
  ) async {
    final controller = AppController(stepDelay: Duration.zero);
    final session =
        PrototypeSession(
            id: 'live-aios',
            title: '实时调度',
            destination: '大同',
            createdAt: DateTime(2026),
          )
          ..updatedAt = DateTime(2026)
          ..status = SessionStatus.planning
          ..activeRunId = 'run-live';
    session.events.add(
      const PlanningEvent(
        'AIOS 内核已就绪',
        '运行模式 mock · concurrent',
        runId: 'run-live',
        eventName: 'session_started',
        data: {'run_id': 'run-live', 'aios_runtime_mode': 'mock'},
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBuilder(
          animation: controller,
          builder: (_, _) => ItineraryScreen(session: session, initialTab: 2),
        ),
      ),
    );
    expect(find.text('正在实时调度'), findsOneWidget);
    expect(find.text('运行模式 mock · 执行方式 —'), findsOneWidget);

    session.events.add(
      const PlanningEvent(
        'AttractionScout 已启动',
        '正在搜索大同景点',
        runId: 'run-live',
        eventName: 'agent_start',
      ),
    );
    controller.notifyListeners();
    await tester.pump();
    expect(find.text('AttractionScout 已启动'), findsOneWidget);

    controller.dispose();
  });

  testWidgets('itinerary displays source provenance returned by the API', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 4);
    final session = PrototypeSession(
      id: 'source-session',
      title: '来源测试',
      destination: '北京',
      createdAt: now,
    )..updatedAt = now;
    session.itinerary = PrototypeItinerary(
      title: '来源测试',
      route: '北京',
      days: [
        PrototypeDay(
          index: 1,
          dateLabel: '2026-12-04',
          city: '北京',
          theme: '历史文化',
          weather: '晴',
          activities: [],
        ),
      ],
      totalBudgetCny: 1000,
      estimatedTotalCny: 800,
      budgetBreakdown: const {},
      notices: const [],
      sources: const [
        PrototypeSource(provider: 'osm_nominatim', title: 'OpenStreetMap POI'),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(home: ItineraryScreen(session: session)),
    );

    expect(find.text('信息来源'), findsOneWidget);
    expect(find.text('OpenStreetMap POI · osm_nominatim'), findsOneWidget);
  });

  testWidgets('cancelling a markdown export returns to the itinerary', (
    tester,
  ) async {
    final controller = AppController(stepDelay: Duration.zero);
    await controller.plan(request('上海出发，去大同和北京五天'));
    final actions = _FakeExportActions();
    await tester.pumpWidget(
      MaterialApp(
        home: ItineraryScreen(
          session: controller.activeSession!,
          exportActions: actions,
        ),
      ),
    );

    await tester.tap(find.byTooltip('保存或打印行程'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存 Markdown'));
    await tester.pumpAndSettle();

    expect(actions.markdownCalls, 1);
    expect(find.text('行程安排'), findsOneWidget);
    expect(find.text('已取消保存'), findsOneWidget);
  });

  testWidgets(
    'history search filters records and delete requires confirmation',
    (tester) async {
      final controller = AppController(stepDelay: Duration.zero);
      await controller.plan(request('北京经典路线'));
      final sessionId = controller.activeSession!.id;
      var openedId = '';
      await tester.pumpWidget(
        MaterialApp(
          home: HistoryScreen(
            controller: controller,
            onOpenSession: (session) => openedId = session.id,
          ),
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('history-search')),
        '北京',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('北京'), findsWidgets);
      await tester.enterText(
        find.byKey(const ValueKey('history-search')),
        '无匹配',
      );
      await tester.pumpAndSettle();
      expect(find.text('没有找到相关行程'), findsOneWidget);
      expect(find.text('清除搜索'), findsOneWidget);
      await tester.tap(find.text('清除搜索'));
      await tester.pumpAndSettle();
      expect(find.text('没有找到相关行程'), findsNothing);
      expect(find.text('北京经典路线'), findsOneWidget);
      await tester.tap(find.byTooltip('删除行程'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('北京经典路线'));
      await tester.pumpAndSettle();
      expect(openedId, sessionId);
      await tester.tap(find.byTooltip('删除行程'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('删除行程').last);
      await tester.pumpAndSettle();
      expect(controller.sessions, isEmpty);
    },
  );

  testWidgets('conversation remains usable at 150 percent text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();
    final controller = AppController(stepDelay: Duration.zero);
    await controller.plan(request('上海出发，去大同和北京五天'));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: ConversationScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('发送追问'), findsOneWidget);
    final sendAction = find.byTooltip('发送追问');
    final sendSize = tester.getSize(sendAction);
    expect(sendSize.width, greaterThanOrEqualTo(48));
    expect(sendSize.height, greaterThanOrEqualTo(48));
    expect(find.bySemanticsLabel('发送追问'), findsOneWidget);

    await tester.showKeyboard(
      find.byKey(const ValueKey('conversation-composer')),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('发送追问'), findsOneWidget);
    expect(find.bySemanticsLabel('发送追问'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets(
    'planning and itinerary fit a 360 pixel screen at 150 percent text',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Widget withLargeText(Widget child) => MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: child,
      );

      await tester.pumpWidget(withLargeText(PlanningScreen(onSubmit: (_) {})));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('开始规划'), findsOneWidget);

      final controller = AppController(stepDelay: Duration.zero);
      await controller.plan(request('上海出发，去大同和北京五天'));
      await tester.pumpWidget(
        withLargeText(ItineraryScreen(session: controller.activeSession!)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('行程'), findsOneWidget);

      await tester.tap(find.text('地图'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 13));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.text('地图底图暂时无法加载，行程安排和地点列表仍可使用。'), findsOneWidget);
    },
  );
}

class _FakeExportActions implements ItineraryExportActions {
  int markdownCalls = 0;

  @override
  Future<bool> saveMarkdown(PrototypeItinerary itinerary) async {
    markdownCalls++;
    return false;
  }

  @override
  Future<bool> savePdf(PrototypeItinerary itinerary) async => true;

  @override
  Future<bool> print(PrototypeItinerary itinerary) async => true;
}
