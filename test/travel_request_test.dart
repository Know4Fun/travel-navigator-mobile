import 'package:flutter_test/flutter_test.dart';
import 'package:travel_navigator_app/models/travel_request.dart';

void main() {
  group('TravelRequest.fromForm', () {
    test('rejects an empty trip description', () {
      final result = TravelRequest.fromForm(prompt: '   ');

      expect(result.request, isNull);
      expect(result.errors['prompt'], '请先描述这次旅行');
    });

    test('rejects day counts outside one through fourteen', () {
      for (final days in ['0', '15', 'one']) {
        final result = TravelRequest.fromForm(prompt: '去大理', days: days);

        expect(result.request, isNull, reason: 'days=$days');
        expect(result.errors['days'], '旅行天数需为 1–14 天');
      }
    });

    test('rejects non-positive and non-finite budgets', () {
      for (final budget in ['0', '-1', 'NaN', 'Infinity']) {
        final result = TravelRequest.fromForm(prompt: '去大理', budget: budget);

        expect(result.request, isNull, reason: 'budget=$budget');
        expect(result.errors['budget_cny'], '预算需为大于 0 的金额');
      }
    });

    test('preserves every valid structured request field', () {
      final result = TravelRequest.fromForm(
        prompt: '  两个人去大理  ',
        destination: ' 大理 ',
        days: '5',
        budget: '7500.50',
        preferences: '自然风光、 摄影，美食',
        executionMode: 'serial',
        modelPreset: 'qwen3-edge',
      );

      expect(result.errors, isEmpty);
      expect(result.request!.toJson(), {
        'prompt': '两个人去大理',
        'destination': '大理',
        'days': 5,
        'budget_cny': 7500.5,
        'preferences': ['自然风光', '摄影', '美食'],
        'execution_mode': 'serial',
        'model_preset': 'qwen3-edge',
      });
    });
  });
}
