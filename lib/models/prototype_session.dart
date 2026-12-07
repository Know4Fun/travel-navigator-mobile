import 'travel_request.dart';

enum SessionStatus { planning, completed, failed }

class PlanningEvent {
  const PlanningEvent(
    this.title,
    this.detail, {
    this.runId,
    this.eventName,
    this.data = const {},
  });

  final String title;
  final String detail;
  final String? runId;
  final String? eventName;
  final Map<String, dynamic> data;
}

class ConversationMessage {
  ConversationMessage({
    required this.role,
    required this.content,
    this.runId,
    this.createdAt,
    this.metadata = const {},
  });

  final String role;
  final String content;
  String? runId;
  final DateTime? createdAt;
  final Map<String, dynamic> metadata;
}

class PrototypeSession {
  PrototypeSession({
    required this.id,
    required this.title,
    required this.destination,
    required this.createdAt,
  });

  String id;
  String title;
  String destination;
  final DateTime createdAt;
  late DateTime updatedAt;
  SessionStatus status = SessionStatus.planning;
  final List<ConversationMessage> messages = [];
  final List<PlanningEvent> events = [];
  String? activeRunId;
  String? itineraryRunId;
  TravelRequest? lastRequest;
  PrototypeItinerary? itinerary;
  Map<String, dynamic>? rawItinerary;
  Map<String, dynamic>? telemetry;
  Map<String, dynamic>? benchmark;
  String? errorMessage;

  List<String> get userPrompts => messages
      .where((message) => message.role == 'user')
      .map((message) => message.content)
      .toList(growable: false);

  List<String> get assistantMessages => messages
      .where((message) => message.role == 'assistant')
      .map((message) => message.content)
      .toList(growable: false);

  List<String> get searchableText => [title, destination, ...userPrompts];
}

class PrototypeItinerary {
  PrototypeItinerary({
    required this.title,
    required this.route,
    required this.days,
    required this.totalBudgetCny,
    required this.estimatedTotalCny,
    required this.budgetBreakdown,
    required this.notices,
    this.sources = const [],
    this.executiveSummary = '',
    this.markdownReport = '',
  });

  final String title;
  final String route;
  final List<PrototypeDay> days;
  final double totalBudgetCny;
  final double estimatedTotalCny;
  final Map<String, double> budgetBreakdown;
  final List<String> notices;
  final List<PrototypeSource> sources;
  final String executiveSummary;
  final String markdownReport;
}

class PrototypeSource {
  const PrototypeSource({
    required this.provider,
    required this.title,
    this.url,
  });

  final String provider;
  final String title;
  final String? url;
}

class PrototypeDay {
  PrototypeDay({
    required this.index,
    required this.dateLabel,
    required this.city,
    required this.theme,
    required this.weather,
    required this.activities,
  });

  final int index;
  final String dateLabel;
  final String city;
  final String theme;
  final String weather;
  final List<PrototypeActivity> activities;
}

class PrototypeActivity {
  PrototypeActivity({
    required this.time,
    required this.title,
    required this.details,
    required this.costCny,
    required this.note,
    required this.latitude,
    required this.longitude,
  });

  final String time;
  final String title;
  final String details;
  final double costCny;
  final String note;
  final double latitude;
  final double longitude;
}
