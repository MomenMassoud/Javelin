import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

class ChatService with ChangeNotifier {
  final String apiKey = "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"; // 🔥 Replace with your API Key
  final String apiUrl = "https://api.openai.com/v1/chat/completions";

  Future<String> sendMessage(String message) async {
    try {
      var responsee = await http.post(
          Uri.parse("https://api.openai.com/v1/chat/completions"),
          headers: {
            "Authorization": "Bearer $apiKey",
            "Content-Type": "application/json"
          },
          body: jsonEncode({
            "model": "gpt-3.5-turbo",
            "messages": [
              {"role": "user", "content": message}
            ]
          }));
      var response = await http.post(
        Uri.parse(apiUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $apiKey',
        },
        body: jsonEncode({
          "model": "gpt-3.5-turbo",  // استخدم النموذج المجاني
          "messages": [
            {"role": "system", "content": "أنت مساعد ذكي يساعد المستخدمين."},
            {"role": "user", "content": message}
          ],
        }),
      );

      if (responsee.statusCode == 200) {
        var data = jsonDecode(response.body);
        return data["choices"][0]["message"]["content"];
      } else {
        return "خطأ ${response.statusCode}: ${response.body}";
      }
    } catch (e) {
      return "حدث خطأ أثناء الاتصال: $e";
    }
  }
}