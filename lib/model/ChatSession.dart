import 'ChatMessage.dart';

class ChatSession {
  final String id;
  final String title;
  final DateTime date;
  final List<ChatMessage> messages;

  ChatSession({
    required this.id,
    required this.title,
    required this.date,
    required this.messages,
  });
}