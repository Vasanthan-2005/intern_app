import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

class VoiceService {
  VoiceService._();
  static final instance = VoiceService._();

  final FlutterTts _tts = FlutterTts();

  bool _isListening = false;

  bool get isListening => _isListening;

  Future<void> initialize() async {
    try {
      // Configure TTS
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.5);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);

      debugPrint(
          'Voice service initialized (TTS only - voice input temporarily disabled)');
    } catch (e) {
      debugPrint('Voice service initialization error: $e');
    }
  }

  Future<String?> startListening() async {
    // Voice input temporarily disabled due to speech_to_text build issues
    debugPrint('Voice input temporarily unavailable');
    return null;
  }

  Future<void> stopListening() async {
    _isListening = false;
  }

  Future<void> speak(String text) async {
    try {
      await _tts.speak(text);
    } catch (e) {
      debugPrint('TTS error: $e');
    }
  }

  Future<void> stop() async {
    await _tts.stop();
  }

  void dispose() {
    _tts.stop();
  }
}
