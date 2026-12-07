import 'dart:convert';

class SseEvent {
  const SseEvent({required this.event, required this.data});

  final String event;
  final String data;
}

class SseParser {
  const SseParser();

  Future<void> parse(
    Stream<List<int>> chunks,
    void Function(SseEvent event) onEvent,
  ) async {
    var buffer = '';
    final boundary = RegExp(r'\r\n\r\n|\n\n|\r\r');
    await for (final decoded in const Utf8Decoder(
      allowMalformed: true,
    ).bind(chunks)) {
      buffer += decoded;
      while (true) {
        final match = boundary.firstMatch(buffer);
        if (match == null) break;
        _dispatch(buffer.substring(0, match.start), onEvent);
        buffer = buffer.substring(match.end);
      }
    }
    if (buffer.trim().isNotEmpty) _dispatch(buffer, onEvent);
  }

  void _dispatch(String block, void Function(SseEvent event) onEvent) {
    var eventName = 'message';
    final data = <String>[];
    for (final line in block.split(RegExp(r'\r\n|\n|\r'))) {
      if (line.isEmpty || line.startsWith(':')) continue;
      final colon = line.indexOf(':');
      final field = colon < 0 ? line : line.substring(0, colon);
      var value = colon < 0 ? '' : line.substring(colon + 1);
      if (value.startsWith(' ')) value = value.substring(1);
      if (field == 'event') eventName = value;
      if (field == 'data') data.add(value);
    }
    if (data.isEmpty) return;
    onEvent(SseEvent(event: eventName, data: data.join('\n')));
  }
}
