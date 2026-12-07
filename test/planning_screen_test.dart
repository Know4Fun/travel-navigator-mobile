import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travel_navigator_app/models/travel_request.dart';
import 'package:travel_navigator_app/screens/planning_screen.dart';
import 'package:travel_navigator_app/services/speech_input.dart';

Future<void> openFilters(WidgetTester tester) async {
  await tester.tap(find.byTooltip('筛选条件'));
  await tester.pumpAndSettle();
}

Future<void> saveFilters(WidgetTester tester) async {
  await tester.tap(find.text('保存筛选'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('speech transcript stays editable and only submits on tap', (
    tester,
  ) async {
    final speechInput = _FakeSpeechInput();
    TravelRequest? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: PlanningScreen(
          onSubmit: (request) => submitted = request,
          speechInput: speechInput,
        ),
      ),
    );

    await tester.tap(find.byTooltip('语音输入'));
    await tester.pump();

    expect(find.text('上海出发，规划五天旅行'), findsOneWidget);
    expect(submitted, isNull);
    await tester.tap(find.byTooltip('开始规划'));
    await tester.pump();

    expect(submitted?.prompt, '上海出发，规划五天旅行');
  });

  testWidgets('unavailable speech keeps text input usable', (tester) async {
    final speechInput = _FakeSpeechInput(available: false);
    await tester.pumpWidget(
      MaterialApp(
        home: PlanningScreen(onSubmit: (_) {}, speechInput: speechInput),
      ),
    );

    await tester.tap(find.byTooltip('语音输入'));
    await tester.pump();

    expect(find.text('语音识别不可用，请检查麦克风权限或使用文字输入。'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('trip-prompt')), '文字仍可用');
    expect(find.text('文字仍可用'), findsOneWidget);
  });

  testWidgets('stops speech recognition when the app leaves foreground', (
    tester,
  ) async {
    final speechInput = _FakeSpeechInput();
    await tester.pumpWidget(
      MaterialApp(
        home: PlanningScreen(onSubmit: (_) {}, speechInput: speechInput),
      ),
    );
    await tester.tap(find.byTooltip('语音输入'));
    await tester.pump();
    expect(speechInput.stopCalls, 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();

    expect(speechInput.stopCalls, 1);
    expect(find.byTooltip('语音输入'), findsOneWidget);
  });

  testWidgets('shows the Chinese planning form and quick themes', (
    tester,
  ) async {
    TravelRequest? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: PlanningScreen(onSubmit: (request) => submitted = request),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('这次想去哪儿玩？'), findsOneWidget);
    expect(find.byKey(const ValueKey('trip-prompt')), findsOneWidget);
    expect(find.text('城市漫游'), findsOneWidget);
    expect(find.text('自然摄影'), findsOneWidget);
    expect(submitted, isNull);
  });

  testWidgets('keeps planning controls reachable on a narrow phone', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(home: PlanningScreen(onSubmit: (_) {})),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byTooltip('查看历史'), findsOneWidget);
    expect(find.byTooltip('执行设置'), findsOneWidget);
    for (final label in ['查看历史', '执行设置', '语音输入']) {
      final action = find.byTooltip(label);
      final size = tester.getSize(action);
      expect(size.width, greaterThanOrEqualTo(48), reason: label);
      expect(size.height, greaterThanOrEqualTo(48), reason: label);
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
    semantics.dispose();
  });

  testWidgets('valid submit returns the selected request', (tester) async {
    TravelRequest? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: PlanningScreen(onSubmit: (request) => submitted = request),
      ),
    );

    await tester.enterText(find.byKey(const ValueKey('trip-prompt')), '去大理');
    await openFilters(tester);
    await tester.enterText(
      find.byKey(const ValueKey('trip-destination')),
      '大理',
    );
    await tester.enterText(find.byKey(const ValueKey('trip-days')), '5');
    await tester.enterText(find.byKey(const ValueKey('trip-budget')), '7500');
    await saveFilters(tester);
    await tester.tap(find.byTooltip('开始规划'));
    await tester.pumpAndSettle();

    expect(submitted?.prompt, '去大理');
    expect(submitted?.destination, '大理');
    expect(submitted?.days, 5);
    expect(submitted?.budgetCny, 7500);
  });

  testWidgets('invalid submit displays feedback without invoking callback', (
    tester,
  ) async {
    var submitted = false;
    await tester.pumpWidget(
      MaterialApp(home: PlanningScreen(onSubmit: (_) => submitted = true)),
    );

    await tester.enterText(find.byKey(const ValueKey('trip-prompt')), '去大理');
    await openFilters(tester);
    await tester.enterText(find.byKey(const ValueKey('trip-days')), '15');
    await saveFilters(tester);
    await tester.tap(find.byTooltip('开始规划'));
    await tester.pumpAndSettle();

    expect(submitted, isFalse);
    expect(find.text('旅行天数需为 1–14 天'), findsOneWidget);
  });
}

class _FakeSpeechInput implements SpeechInput {
  _FakeSpeechInput({this.available = true});

  final bool available;
  int stopCalls = 0;

  @override
  Future<bool> start({
    required ValueChanged<String> onText,
    required ValueChanged<String> onError,
    required ValueChanged<bool> onListening,
  }) async {
    if (!available) {
      onError('recognition unavailable');
      return false;
    }
    onListening(true);
    onText('上海出发，规划五天旅行');
    return true;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }
}
