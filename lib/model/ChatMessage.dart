class ChatMessage {
  final String text;
  final bool isUser;
  final String? category;
  final String? videoPath;
  final String? imageUrl;
  final List<String>? mediaPaths; // إضافة قائمة الوسائط المتعددة (صور وفيديوهات)
  final List<String>? webLinks;
  final bool isGeminiResponse;
  final bool isLoading;
  final bool isError;
  final List<String>? suggestions;
  bool isAnimated;

  ChatMessage({
    required this.text,
    required this.isUser,
    this.category,
    this.videoPath,
    this.imageUrl,
    this.mediaPaths,
    this.webLinks,
    this.isGeminiResponse = false,
    this.isLoading = false,
    this.isError = false,
    this.suggestions,
    this.isAnimated = false,
  });

  // تحويل الكائن إلى Map لحفظه في Firestore أو Local Storage
  Map<String, dynamic> toJson() {
    return {
      'text': text,
      'isUser': isUser,
      'category': category,
      'videoPath': videoPath,
      'imageUrl': imageUrl,
      'mediaPaths': mediaPaths,
      'webLinks': webLinks,
      'isGeminiResponse': isGeminiResponse,
      'isLoading': isLoading,
      'isError': isError,
      'suggestions': suggestions,
      'isAnimated': isAnimated,
    };
  }

  // إنشـاء كائن من Map بعد جلب البيانات من Firestore
  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      text: json['text'] ?? '',
      isUser: json['isUser'] ?? false,
      category: json['category'],
      videoPath: json['videoPath'],
      imageUrl: json['imageUrl'],
      mediaPaths: json['mediaPaths'] != null ? List<String>.from(json['mediaPaths']) : null,
      webLinks: json['webLinks'] != null ? List<String>.from(json['webLinks']) : null,
      isGeminiResponse: json['isGeminiResponse'] ?? false,
      isLoading: json['isLoading'] ?? false,
      isError: json['isError'] ?? false,
      suggestions: json['suggestions'] != null ? List<String>.from(json['suggestions']) : null,
      isAnimated: json['isAnimated'] ?? true,
    );
  }
}