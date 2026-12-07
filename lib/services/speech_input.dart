import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

abstract interface class SpeechInput {
  Future<bool> start({
    required ValueChanged<String> onText,
    required ValueChanged<String> onError,
    required ValueChanged<bool> onListening,
  });

  Future<void> stop();
}

class DeviceSpeechInput implements SpeechInput {
  DeviceSpeechInput({SpeechToText? speechToText})
    : _speechToText = speechToText ?? SpeechToText();

  final SpeechToText _speechToText;

  @override
  Future<bool> start({
    required ValueChanged<String> onText,
    required ValueChanged<String> onError,
    required ValueChanged<bool> onListening,
  }) async {
    try {
      final available = await _speechToText.initialize(
        onError: (error) => onError(error.errorMsg),
        onStatus: (status) => onListening(status == 'listening'),
      );
      if (!available) return false;

      await _speechToText.listen(
        onResult: (result) => onText(result.recognizedWords),
        listenOptions: SpeechListenOptions(
          localeId: 'zh_CN',
          listenMode: ListenMode.dictation,
          partialResults: true,
        ),
      );
      return true;
    } on Object catch (error) {
      onError(error.toString());
      return false;
    }
  }

  @override
  Future<void> stop() => _speechToText.stop();
}
