import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:travel_navigator_app/network/sse_parser.dart';

void main() {
  test(
    'decodes Chinese split across byte chunks and keeps event order',
    () async {
      final bytes = utf8.encode(
        'event: agent_start\ndata: {"name":"北京向导"}\n\n'
        'event: itinerary_ready\ndata: {"title":"大同和北京"}\n\n',
      );
      final chunks = <List<int>>[];
      for (var index = 0; index < bytes.length; index += 2) {
        chunks.add(bytes.sublist(index, (index + 2).clamp(0, bytes.length)));
      }
      final events = <SseEvent>[];
      await SseParser().parse(Stream.fromIterable(chunks), events.add);

      expect(events.map((event) => event.event), [
        'agent_start',
        'itinerary_ready',
      ]);
      expect(jsonDecode(events.first.data)['name'], '北京向导');
      expect(jsonDecode(events.last.data)['title'], '大同和北京');
    },
  );

  test('flushes a final event without a trailing blank line', () async {
    final events = <SseEvent>[];
    await SseParser().parse(
      Stream.value(utf8.encode('event: error\ndata: {"message":"断线"}')),
      events.add,
    );

    expect(events, hasLength(1));
    expect(events.single.event, 'error');
    expect(jsonDecode(events.single.data)['message'], '断线');
  });

  test(
    'joins multiline data and ignores comments and malformed empty frames',
    () async {
      final events = <SseEvent>[];
      await SseParser().parse(
        Stream.value(
          utf8.encode(
            ': heartbeat\n\nevent: progress\ndata: 第一行\ndata: 第二行\n\n',
          ),
        ),
        events.add,
      );

      expect(events, hasLength(1));
      expect(events.single.data, '第一行\n第二行');
    },
  );
}
