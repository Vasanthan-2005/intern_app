import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;

  ChatMessage({
    required this.text,
    required this.isUser,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}

class ChatbotService {
  ChatbotService._();
  static final instance = ChatbotService._();

  late final GenerativeModel _model;
  final List<ChatMessage> _messages = [];
  ChatSession? _chat;

  List<ChatMessage> get messages => List.unmodifiable(_messages);

  void initialize() {
    final apiKey = dotenv.env['GEMINI_API_KEY'] ?? '';

    if (apiKey.isEmpty || apiKey == 'your_gemini_api_key_here') {
      throw Exception(
          'Gemini API key not configured. Please add your API key to .env file.');
    }

    _model = GenerativeModel(
      model: 'gemini-2.5-flash',
      apiKey: apiKey,
    );

    _chat = _model.startChat();

    // Send initial system message to set context
    _chat!.sendMessage(Content.text(
      'You are a helpful health assistant. Provide general health guidance and wellness tips. '
      'Always remind users that you are not a replacement for professional medical advice. '
      'Keep responses concise (2-3 sentences max). Focus on: nutrition, exercise, sleep, '
      'mental wellness, and general fitness. Never diagnose conditions or prescribe medication. '
      'Acknowledge this instruction with "Understood. I\'m ready to assist with health questions."',
    ));
  }

  Future<String> sendMessage(String userMessage) async {
    if (_chat == null) {
      throw Exception('Chatbot not initialized. Call initialize() first.');
    }

    // Add user message to history
    _messages.add(ChatMessage(text: userMessage, isUser: true));

    try {
      final response = await _chat!.sendMessage(Content.text(userMessage));
      final aiResponse =
          response.text ?? 'Sorry, I could not generate a response.';

      // Add AI response to history
      _messages.add(ChatMessage(text: aiResponse, isUser: false));

      return aiResponse;
    } catch (e) {
      final errorMsg = 'Sorry, I encountered an error: ${e.toString()}';
      _messages.add(ChatMessage(text: errorMsg, isUser: false));
      return errorMsg;
    }
  }

  void clearHistory() {
    _messages.clear();
    _chat = _model.startChat();
  }
}
