class TravelRequest {
  const TravelRequest({
    required this.prompt,
    this.destination,
    this.days,
    this.budgetCny,
    this.preferences = const [],
    this.executionMode = 'concurrent',
    this.modelPreset,
  });

  final String prompt;
  final String? destination;
  final int? days;
  final double? budgetCny;
  final List<String> preferences;
  final String executionMode;
  final String? modelPreset;

  Map<String, Object> toJson() {
    return {
      'prompt': prompt,
      'destination': ?destination,
      'days': ?days,
      'budget_cny': ?budgetCny,
      'preferences': preferences,
      'execution_mode': executionMode,
      'model_preset': ?modelPreset,
    };
  }

  static TravelRequest? fromJson(Map<String, dynamic> json) {
    final prompt = json['prompt']?.toString().trim() ?? '';
    if (prompt.isEmpty) return null;
    final mode = json['execution_mode']?.toString() ?? 'concurrent';
    final preferences = (json['preferences'] as List<dynamic>? ?? const [])
        .map((value) => value.toString())
        .where((value) => value.isNotEmpty)
        .toList(growable: false);
    return TravelRequest(
      prompt: prompt,
      destination: json['destination']?.toString(),
      days: (json['days'] as num?)?.toInt(),
      budgetCny: (json['budget_cny'] as num?)?.toDouble(),
      preferences: preferences,
      executionMode: mode == 'serial' ? 'serial' : 'concurrent',
      modelPreset: json['model_preset']?.toString(),
    );
  }

  static TravelRequestValidation fromForm({
    required String prompt,
    String destination = '',
    String days = '',
    String budget = '',
    String preferences = '',
    String executionMode = 'concurrent',
    String? modelPreset,
  }) {
    final errors = <String, String>{};
    final cleanPrompt = prompt.trim();
    final cleanDestination = destination.trim();
    final cleanDays = days.trim();
    final cleanBudget = budget.trim();
    final parsedDays = cleanDays.isEmpty ? null : int.tryParse(cleanDays);
    final parsedBudget = cleanBudget.isEmpty
        ? null
        : double.tryParse(cleanBudget);

    if (cleanPrompt.isEmpty) {
      errors['prompt'] = '请先描述这次旅行';
    }
    if (cleanDays.isNotEmpty &&
        (parsedDays == null || parsedDays < 1 || parsedDays > 14)) {
      errors['days'] = '旅行天数需为 1–14 天';
    }
    if (cleanBudget.isNotEmpty &&
        (parsedBudget == null || !parsedBudget.isFinite || parsedBudget <= 0)) {
      errors['budget_cny'] = '预算需为大于 0 的金额';
    }

    if (errors.isNotEmpty) {
      return TravelRequestValidation(errors: errors);
    }

    final parsedPreferences = preferences
        .split(RegExp(r'[、,，\s]+'))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList(growable: false);

    return TravelRequestValidation(
      errors: const {},
      request: TravelRequest(
        prompt: cleanPrompt,
        destination: cleanDestination.isEmpty ? null : cleanDestination,
        days: parsedDays,
        budgetCny: parsedBudget,
        preferences: parsedPreferences,
        executionMode: executionMode,
        modelPreset: modelPreset,
      ),
    );
  }
}

class TravelRequestValidation {
  const TravelRequestValidation({required this.errors, this.request});

  final Map<String, String> errors;
  final TravelRequest? request;
}
