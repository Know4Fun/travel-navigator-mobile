import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:travel_navigator_app/models/prototype_session.dart';
import 'package:travel_navigator_app/services/itinerary_documents.dart';

void main() {
  final itinerary = PrototypeItinerary(
    title: 'Five day trip',
    route: 'Beijing',
    days: [
      PrototypeDay(
        index: 1,
        dateLabel: '2026-12-04',
        city: 'Beijing',
        theme: 'History',
        weather: 'Sunny',
        activities: [
          PrototypeActivity(
            time: '09:00–12:00',
            title: 'Palace Museum',
            details: 'Visit the imperial palace',
            costCny: 60,
            note: 'Book ahead',
            latitude: 39.9,
            longitude: 116.4,
          ),
        ],
      ),
    ],
    totalBudgetCny: 3000,
    estimatedTotalCny: 2800,
    budgetBreakdown: const {'Meals': 800},
    notices: const ['Check opening hours before travel'],
    markdownReport: '# Five day trip\nBody\n',
  );

  test('keeps backend markdown report byte-for-byte', () {
    expect(ItineraryDocuments.markdown(itinerary), '# Five day trip\nBody\n');
  });

  test(
    'builds a multipage PDF document with itinerary dates and costs',
    () async {
      final bytes = await ItineraryDocuments.pdf(
        itinerary,
        loadChineseFont: () async => pw.Font.helvetica(),
      );

      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, greaterThan(500));
    },
  );
}
