import 'dart:async';
import 'dart:io';
import 'package:chatbot/feature/Auth/view/login_view.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../Core/Utils/vedio_player.dart';
import '../../../Core/ai_generate.dart';
import '../../../model/ChatMessage.dart';
import '../../../model/ChatSession.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  // Analytics & Session State
  DateTime? _sessionStartTime;
  int _messagesSentCount = 0;
  int _geminiQueryCount = 0;

  // Firebase Auth State
  User? _currentUser;
  StreamSubscription<User?>? _authSubscription;

  // App & Chat State
  bool _isWaitingForGemini = false;
  final AiCoachService _coachService = AiCoachService();

  List<ChatMessage> _messages = [];
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<ChatSession> _chatHistory = [];
  String? _currentSessionId;
  Timer? _sessionTimer;
  String userRole = "";

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sessionStartTime = DateTime.now();
    _startSessionTracker();

    _currentUser = FirebaseAuth.instance.currentUser;
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (mounted) {
        setState(() => _currentUser = user);
        if (user != null) {
          _fetchUserChatHistoryFromFirestore();
        } else {
          setState(() => _chatHistory.clear());
        }
      }
    });

    _startNewChat();
  }

  void _startSessionTracker() {
    _currentSessionId = DateTime.now().millisecondsSinceEpoch.toString();
    _sessionTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      _saveCurrentSession();
    });
  }

  @override
  void dispose() {
    _saveSessionAnalyticsToFirestore();
    _saveCurrentSession();
    _sessionTimer?.cancel();
    _authSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ==========================================
  // FIRESTORE SYNC & ANALYTICS
  // ==========================================
  Future<void> _saveSessionAnalyticsToFirestore() async {
    if (_currentUser == null || _sessionStartTime == null) return;
    final sessionEndTime = DateTime.now();
    final durationSeconds = sessionEndTime.difference(_sessionStartTime!).inSeconds;
    if (durationSeconds <= 0) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUser!.uid)
          .collection('user_sessions')
          .add({
        'startTime': _sessionStartTime,
        'endTime': sessionEndTime,
        'durationSeconds': durationSeconds,
        'messagesSentCount': _messagesSentCount,
        'geminiQueryCount': _geminiQueryCount,
        'platform': kIsWeb ? 'Web' : Platform.operatingSystem,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).set({
        'totalTimeSpentInSeconds': FieldValue.increment(durationSeconds),
        'totalSessionsCount': FieldValue.increment(1),
        'lastActiveAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      _messagesSentCount = 0;
      _geminiQueryCount = 0;
      _sessionStartTime = DateTime.now();
    } catch (e) {
      debugPrint("Analytics Save Error: $e");
    }
  }

  Future<void> _saveCurrentSessionToFirestore(ChatSession session) async {
    if (_currentUser == null) return;

    try {
      final sessionRef = FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUser!.uid)
          .collection('chat_sessions')
          .doc(session.id);

      List<Map<String, dynamic>> messagesJson = session.messages.map((m) {
        return {
          'text': m.text,
          'isUser': m.isUser,
          'category': m.category,
          'mediaPaths': m.mediaPaths ?? <String>[],
          'suggestions': m.suggestions ?? <String>[],
          'isError': m.isError,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        };
      }).toList();

      await sessionRef.set({
        'sessionId': session.id,
        'title': session.title,
        'updatedAt': FieldValue.serverTimestamp(),
        'messages': messagesJson,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint("Firestore Save Error: $e");
    }
  }

  Future<void> _fetchUserChatHistoryFromFirestore() async {
    if (_currentUser == null) return;

    try {
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(_currentUser!.uid).get();
      if (userDoc.exists && userDoc.data()!.containsKey('role')) {
        setState(() => userRole = userDoc.get('role'));
      }

      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUser!.uid)
          .collection('chat_sessions')
          .orderBy('updatedAt', descending: true)
          .get();

      List<ChatSession> fetchedHistory = [];

      for (var doc in snapshot.docs) {
        final data = doc.data();
        List<dynamic> rawMsgs = data['messages'] ?? [];

        List<ChatMessage> parsedMsgs = rawMsgs.map((m) {
          return ChatMessage(
            text: m['text'] ?? '',
            isUser: m['isUser'] ?? false,
            category: m['category'],
            mediaPaths: m['mediaPaths'] is Iterable
                ? List<String>.from(m['mediaPaths'].map((value) => value.toString()))
                : null,
            suggestions: m['suggestions'] is Iterable && (m['suggestions'] as Iterable).isNotEmpty
                ? List<String>.from(m['suggestions'].map((value) => value.toString()))
                : null,
            isError: m['isError'] ?? false,
            isAnimated: true,
          );
        }).toList();

        fetchedHistory.add(
          ChatSession(
            id: doc.id,
            title: data['title'] ?? 'محادثة',
            date: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
            messages: parsedMsgs,
          ),
        );
      }

      setState(() => _chatHistory = fetchedHistory);
    } catch (e) {
      debugPrint("Firestore Fetch Error: $e");
    }
  }

  // ==========================================
  // CHAT ACTIONS
  // ==========================================
  void _startNewChat() {
    _coachService.clearConversationContext();
    setState(() {
      _currentSessionId = DateTime.now().millisecondsSinceEpoch.toString();
      _messages = [
        ChatMessage(
          text: "\nاهلا بكي عزيزتي الطالبة في شات الرمح التوليدي الخاص بمسابقة رمي الرمح الذي اعد خصيصا لكي . "
        "  ويمكنك ان تسألي شات الرمح التوليدي  في النقاط التالية \n"
       "\n -	القواعد العامة للمسابقة  ."
       "\n -	الصفات البدنية والجسمية للاعب ."
      " \n -	المراحل الفنية للمسابقة."
      "  \n-	الخطوات التعليمية  للمسابقة ."
      "  \n-	ما هي التدريبات التحسينية والتكميلية ."
      " \n -	الاخطاء الفنيه الشائعة وتصحيحها ."
      "  \n-	الادوات البديلة والمساعدة  ."
      "  \n-	فيديوهات لتدريبات  التدرج التعليمي للمسابقة ."
       "  \n -	فيديوهات للتدريبات التحسينية ",
          isUser: false,
          isAnimated: true,
          suggestions: [
            'ما هو الهدف من مسابقة رمي الرمح؟',
            'المراحل الفنية لمسابقة رمي الرمح',
            'كيف يتم تعليم المسكة الصحيحة للرمح؟',
            'انواع القبضات في رمي الرمح',
            'وزن الرمح القانوني للسيدات',
          ],
        ),
      ];
    });
  }

  void _saveCurrentSession() {
    if (_messages.length <= 1) return;

    String title = 'محادثة جديدة';
    for (var m in _messages) {
      if (m.isUser) {
        title = m.text.length > 25 ? '${m.text.substring(0, 25)}...' : m.text;
        break;
      }
    }

    int existingIndex = _chatHistory.indexWhere((s) => s.id == _currentSessionId);
    ChatSession session = ChatSession(
      id: _currentSessionId!,
      title: title,
      date: DateTime.now(),
      messages: List.from(_messages),
    );

    if (mounted) {
      setState(() {
        if (existingIndex >= 0) {
          _chatHistory[existingIndex] = session;
        } else {
          _chatHistory.insert(0, session);
        }
      });
    }

    _saveCurrentSessionToFirestore(session);
  }

  void _loadSession(ChatSession session) {
    setState(() {
      _currentSessionId = session.id;
      _messages = List.from(session.messages);
      for (var m in _messages) {
        m.isAnimated = true;
      }
    });
    Navigator.pop(context);
  }

  // ==========================================
  // SUBMIT & HANDLE QUESTIONS
  // ==========================================
  void _handleSubmitted(String text) async {
    final question = text.trim();
    if (question.isEmpty || _isWaitingForGemini) return;

    _controller.clear();
    _messagesSentCount++;

    setState(() {
      _messages.add(ChatMessage(
        text: question,
        isUser: true,
        isAnimated: true,
      ));
      _isWaitingForGemini = true;
    });
    _scrollToBottom();

    try {
      final coachResult = await _coachService.askCoach(
        userQuestion: question,
        userId: _currentUser?.uid,
        userName: _currentUser?.displayName ?? 'يا بطل',
      );

      final reply = coachResult['reply']?.toString() ?? '';
      final category = coachResult['category']?.toString() ?? 'المعرفة الفنية';
      final List<String> mediaPaths = List<String>.from(coachResult['media_paths'] ?? []);
      final List<String> suggestions = List<String>.from(coachResult['suggestions'] ?? []);

      if (!mounted) return;
      setState(() {
        _messages.add(ChatMessage(
          text: reply,
          isUser: false,
          category: category,
          mediaPaths: mediaPaths.isNotEmpty ? mediaPaths : null,
          suggestions: suggestions.isNotEmpty ? suggestions : null,
          isAnimated: false,
        ));
      });

    } catch (e, stackTrace) {
      debugPrint('Chat response error: $e\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _messages.add(ChatMessage(
          text: 'عذراً يا بطل، حدث خطأ أثناء جلب البيانات. حاول مرة أخرى.',
          isUser: false,
          isError: true,
          isAnimated: false,
        ));
      });
    } finally {
      if (mounted) setState(() => _isWaitingForGemini = false);
      _scrollToBottom();
      _saveCurrentSession();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ==========================================
  // MEDIA LIST RENDERER
  // ==========================================
  Widget _buildMediaList(List<String> mediaPaths) {
    if (mediaPaths.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: mediaPaths.map((path) {
        return Padding(
          padding: const EdgeInsets.only(top: 10.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: _buildSingleMediaItem(path),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSingleMediaItem(String path) {
    final lowerPath = path.toLowerCase().split('?').first;

    final isVideo = lowerPath.endsWith('.mp4') ||
        lowerPath.endsWith('.mov') ||
        lowerPath.endsWith('.webm') ||
        lowerPath.endsWith('.m4v') ||
        lowerPath.endsWith('.m3u8');
    if (isVideo) {
      return CustomVideoPlayer(videoUrl: path);
    }

    final isImage = lowerPath.endsWith('.jpg') ||
        lowerPath.endsWith('.jpeg') ||
        lowerPath.endsWith('.png') ||
        lowerPath.endsWith('.webp') ||
        lowerPath.endsWith('.gif');
    if (isImage) {
      final isRemote = path.startsWith('https://') || path.startsWith('http://');
      if (isRemote) {
        return Image.network(
          path,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => const Padding(
            padding: EdgeInsets.all(8),
            child: Text('تعذر تحميل الصورة المرتبطة بهذا المحتوى.'),
          ),
        );
      }
      return Image.asset(
        path,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const Padding(
          padding: EdgeInsets.all(8),
          child: Text('تعذر العثور على ملف الصورة ضمن أصول التطبيق.'),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(8),
      child: Text('نوع الوسيط غير مدعوم: $path', style: const TextStyle(fontSize: 11, color: Colors.grey)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeColor = Colors.teal.shade700;

    return Scaffold(
      appBar: AppBar(
        title: const Text('المساعد الذكي - رمي الرمح 🥇'),
        backgroundColor: themeColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: _startNewChat,
          ),
        ],
      ),
      drawer: Drawer(
        child: Column(
          children: [
            UserAccountsDrawerHeader(
              decoration: BoxDecoration(color: themeColor),
              accountName: Text(
                _currentUser != null ? (_currentUser!.displayName ?? 'طالبة / لاعبة') : 'زائر',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              accountEmail: Text(_currentUser?.email ?? 'سجلي الدخول لحفظ المحادثات'),
              currentAccountPicture: const CircleAvatar(
                backgroundColor: Colors.white,
                child: Icon(Icons.person, size: 36, color: Colors.teal),
              ),
            ),
            ListTile(
              leading: Icon(_currentUser == null ? Icons.login : Icons.logout, color: Colors.teal),
              title: Text(_currentUser == null ? 'تسجيل الدخول' : 'تسجيل الخروج'),
              onTap: () async {
                Navigator.pop(context);
                if (_currentUser == null) {
                  await Navigator.push(context, MaterialPageRoute(builder: (context) => LoginView()));
                } else {
                  await FirebaseAuth.instance.signOut();
                }
              },
            ),
            const Divider(),
            Expanded(
              child: ListView.builder(
                itemCount: _chatHistory.length,
                itemBuilder: (context, index) {
                  final session = _chatHistory[index];
                  return ListTile(
                    leading: const Icon(Icons.chat_bubble_outline, color: Colors.teal),
                    title: Text(session.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () => _loadSession(session),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(12),
              itemCount: _messages.length,
              itemBuilder: (context, index) => _buildChatBubble(_messages[index]),
            ),
          ),
          if (_isWaitingForGemini)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 10),
                  Text('جاري إعداد الإجابة والوسائط...', style: TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          _buildInputArea(),
        ],
      ),
    );
  }

  Widget _buildChatBubble(ChatMessage message) {
    return Align(
      alignment: message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(14),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.85),
        decoration: BoxDecoration(
          color: message.isUser
              ? Colors.teal.shade600
              : (message.isError ? Colors.red.shade50 : Colors.grey.shade100),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(message.isUser ? 16 : 0),
            bottomRight: Radius.circular(message.isUser ? 0 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!message.isUser && message.category != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6.0),
                child: Chip(
                  label: Text(message.category!, style: const TextStyle(fontSize: 10, color: Colors.white)),
                  backgroundColor: Colors.teal.shade700,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            Text(
              message.text,
              style: TextStyle(
                color: message.isUser ? Colors.white : Colors.black87,
                fontSize: 15,
                height: 1.4,
              ),
            ),

            if (message.mediaPaths != null && message.mediaPaths!.isNotEmpty)
              _buildMediaList(message.mediaPaths!),

            // استبدل جزء عرض المقترحات في دالة _buildChatBubble في HomeScreen بهذا الجزء:
            if (message.suggestions != null && message.suggestions!.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text(
                'أسئلة مقترحة ذات صلة:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.teal),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: message.suggestions!.map((s) {
                  return ActionChip(
                    avatar: const Icon(Icons.help_outline, size: 14, color: Colors.teal),
                    label: Text(
                      s.toString(),
                      style: const TextStyle(fontSize: 12, color: Colors.teal),
                    ),
                    backgroundColor: Colors.teal.shade50,
                    onPressed: () => _handleSubmitted(s.toString()),
                  );
                }).toList(),
              ),
            ]
          ],
        ),
      ),
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.all(8),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.send,
              onSubmitted: _handleSubmitted,
              decoration: const InputDecoration(
                hintText: 'اسألي عن قوانين، خطوات تعليمية، أو أخطاء رمي الرمح...',
                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
                contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            backgroundColor: Colors.teal.shade700,
            child: IconButton(
              icon: const Icon(Icons.send, color: Colors.white),
              onPressed: () => _handleSubmitted(_controller.text),
            ),
          )
        ],
      ),
    );
  }
}