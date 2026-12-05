import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'QuizResultScreen.dart';

class QuizScreen extends StatefulWidget {
  final List<Map<String, dynamic>> questions;

  const QuizScreen({
    Key? key,
    required this.questions,
  }) : super(key: key);

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  int currentIndex = 0;
  final TextEditingController _answerController = TextEditingController();
  final List<Map<String, dynamic>> _userAnswers = [];
  bool isLoading = false;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ============================================================
  // 1. التصحيح المحلي
  // ============================================================

  Map<String, dynamic> _evaluateAnswerLocally({
    required String modelAnswer,
    required String studentAnswer,
  }) {
    final stopWords = {
      'في',
      'من',
      'على',
      'عن',
      'أن',
      'هو',
      'هي',
      'إلى',
      'مع',
      'أو',
      'ما',
      'لا',
      'تم',
      'التي',
      'الذي',
      'ان',
    };

    List<String> getCleanWords(String text) {
      return text
          .replaceAll(
        RegExp(r'[^\w\s\u0600-\u06FF]'),
        ' ',
      )
          .toLowerCase()
          .split(RegExp(r'\s+'))
          .where(
            (w) =>
        w.length > 1 &&
            !stopWords.contains(w),
      )
          .toList();
    }

    final modelWords = getCleanWords(modelAnswer).toSet();
    final studentWords = getCleanWords(studentAnswer).toSet();

    if (studentWords.isEmpty) {
      return {
        'score': 0,
        'matchRatio': 0.0,
        'feedback': 'لم يتم كتابة إجابة تقريباً.',
      };
    }

    final commonWords =
    studentWords.intersection(modelWords);

    final double matchRatio = modelWords.isNotEmpty
        ? commonWords.length / modelWords.length
        : 0.0;

    int score;
    String feedback;

    if (matchRatio >= 0.70) {
      score = 10;
      feedback =
      'إجابة ممتازة وشاملة! غطت النقاط الرئيسية بشكل كامل.';
    } else if (matchRatio >= 0.50) {
      score = 8;
      feedback =
      'إجابة جيدة جداً، استوفت معظم عناصر الإجابة المطلوبة.';
    } else if (matchRatio >= 0.30) {
      score = 6;
      feedback =
      'إجابة متوسطة، تم احتساب درجة جزئية لذكر بعض النقاط الصحيحة.';
    } else if (matchRatio >= 0.15 ||
        commonWords.isNotEmpty) {
      score = 4;
      feedback =
      'إجابة ناقصة، تم احتساب جزء من الدرجة لوجود تفاصيل صحيحة بسيطة.';
    } else {
      score = 1;
      feedback =
      'الإجابة غير مكتملة أو بعيدة عن المطلوب، يرجى مراجعة النموذج.';
    }

    return {
      'score': score,
      'matchRatio': matchRatio,
      'feedback': feedback,
    };
  }

  // ============================================================
  // 2. Normalize للسؤال
  // ============================================================

  String _normalizeQuestion(String text) {
    return text
        .trim()
        .toLowerCase()
        .replaceAll(
      RegExp(r'[^\w\s\u0600-\u06FF]'),
      ' ',
    )
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  // ============================================================
  // 3. تحويل List بأمان
  // ============================================================

  List<String> _stringList(dynamic value) {
    if (value is! List) {
      return <String>[];
    }

    return value
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  // ============================================================
  // 4. البحث عن السؤال الموجود بالفعل
  //
  // ملاحظة:
  // هذه النسخة تقارن normalized_question محلياً.
  // ============================================================

  Future<QueryDocumentSnapshot<Map<String, dynamic>>?>
  _findExistingKnowledgeQuestion(
      String question,
      ) async {
    final normalizedTarget =
    _normalizeQuestion(question);

    if (normalizedTarget.isEmpty) {
      return null;
    }

    final snapshot = await _firestore
        .collection('knowledge_base')
        .limit(500)
        .get();

    for (final doc in snapshot.docs) {
      final data = doc.data();

      final existingQuestion =
          data['question']?.toString() ??
              data['title']?.toString() ??
              '';

      final existingNormalized =
          data['normalized_question']?.toString() ??
              _normalizeQuestion(existingQuestion);

      if (existingNormalized == normalizedTarget) {
        return doc;
      }
    }

    return null;
  }

  // ============================================================
  // 5. حفظ الأسئلة في نفس Knowledge Base
  // ============================================================

  Future<void> _saveQuestionsToKnowledgeBase(
      List<Map<String, dynamic>> results,
      ) async {
    try {
      int createdCount = 0;
      int updatedCount = 0;
      int variantsAdded = 0;

      final collectionRef =
      _firestore.collection('knowledge_base');

      for (final item in results) {
        final String questionText =
            item['question']?.toString() ??
                item['questionText']?.toString() ??
                '';

        final String modelAnswerText =
            item['modelAnswer']?.toString() ??
                item['answer']?.toString() ??
                '';

        final String studentAnswerText =
            item['studentAnswer']?.toString() ??
                '';

        final double matchRatio =
            (item['matchRatio'] as num?)?.toDouble() ??
                0.0;

        final int score =
            (item['score'] as num?)?.toInt() ?? 0;

        final String feedback =
            item['feedback']?.toString() ?? '';

        if (questionText.trim().isEmpty ||
            modelAnswerText.trim().isEmpty) {
          debugPrint(
            '⚠️ تم تجاهل عنصر بدون سؤال أو إجابة نموذجية.',
          );
          continue;
        }

        final bool passed = matchRatio >= 0.70;

        final String normalizedQuestion =
        _normalizeQuestion(questionText);

        // ----------------------------------------------------------
        // البحث عن السؤال
        // ----------------------------------------------------------

        final existingDoc =
        await _findExistingKnowledgeQuestion(
          questionText,
        );

        // ==========================================================
        // السؤال موجود
        // ==========================================================

        if (existingDoc != null) {
          final data = existingDoc.data();

          final Map<String, dynamic> updateData = {
            'normalized_question':
            normalizedQuestion,
            'updatedAt':
            FieldValue.serverTimestamp(),
          };

          // لا نستبدل الإجابة النموذجية الموجودة
          // إلا إذا كانت فارغة.
          final existingAnswer =
              data['answer']?.toString().trim() ?? '';

          if (existingAnswer.isEmpty) {
            updateData['answer'] =
                modelAnswerText;
            updateData['description'] =
                modelAnswerText;
          }

          // --------------------------------------------------------
          // الطالب نجح >= 70%
          // --------------------------------------------------------

          if (passed &&
              studentAnswerText.trim().isNotEmpty) {
            final List<dynamic> variants =
            data['answer_variants'] is List
                ? List<dynamic>.from(
              data['answer_variants'],
            )
                : <dynamic>[];

            final normalizedStudent =
            _normalizeQuestion(
              studentAnswerText,
            );

            bool alreadyExists = false;

            for (final variant in variants) {
              if (variant is Map) {
                final oldText =
                    variant['text']?.toString() ?? '';

                if (_normalizeQuestion(oldText) ==
                    normalizedStudent) {
                  alreadyExists = true;
                  break;
                }
              }
            }

            if (!alreadyExists) {
              variants.add({
                'text': studentAnswerText,
                'match_ratio': matchRatio,
                'match_percentage':
                (matchRatio * 100).round(),
                'score': score,
                'source': 'student',
                'source_type': 'quiz',
                'createdAt': Timestamp.now(),
              });

              updateData['answer_variants'] =
                  variants;

              updateData['has_answer_variants'] =
              true;

              updateData[
              'answer_variants_count'] =
                  variants.length;

              variantsAdded++;
            }
          }

          await existingDoc.reference.update(
            updateData,
          );

          updatedCount++;

          continue;
        }

        // ==========================================================
        // السؤال جديد
        // ==========================================================

        final docRef = collectionRef.doc();

        final List<dynamic> answerVariants =
        passed &&
            studentAnswerText
                .trim()
                .isNotEmpty
            ? [
          {
            'text': studentAnswerText,
            'match_ratio': matchRatio,
            'match_percentage':
            (matchRatio * 100).round(),
            'score': score,
            'source': 'student',
            'source_type': 'quiz',
            'createdAt': Timestamp.now(),
          }
        ]
            : <dynamic>[];

        final Map<String, dynamic>
        newDocument = {
          // ========================================================
          // Basic Knowledge Base
          // ========================================================

          'question': questionText,
          'title': questionText,

          // الإجابة الأساسية دائماً النموذجية
          'answer': modelAnswerText,
          'description': modelAnswerText,

          'normalized_question':
          normalizedQuestion,

          // ========================================================
          // Source
          // ========================================================

          'source': 'quiz',

          'source_type': passed
              ? 'quiz_with_student_answer'
              : 'quiz_model_answer',

          'saved_reason': passed
              ? 'passed_by_student'
              : 'model_answer_only',

          'isAiGenerated':
          item['isGenerated'] ?? false,

          // ========================================================
          // Evaluation
          // ========================================================

          'score': score,
          'match_ratio': matchRatio,
          'match_percentage':
          (matchRatio * 100).round(),
          'feedback': feedback,

          // ========================================================
          // Search / AI
          // ========================================================

          'category':
          item['category']?.toString() ??
              'quiz',

          'main_keyword':
          item['main_keyword']?.toString() ??
              '',

          'keywords':
          _stringList(item['keywords']),

          'intents':
          _stringList(item['intents']),

          // ========================================================
          // Relations
          // ========================================================

          'parent_id':
          item['parent_id']?.toString() ??
              '',

          'children_ids':
          _stringList(
            item['children_ids'],
          ),

          'related_ids':
          _stringList(
            item['related_ids'],
          ),

          // ========================================================
          // Media
          // ========================================================

          'has_media':
          item['has_media'] ?? false,

          'media_type':
          item['media_type']?.toString() ??
              'text',

          'media_url':
          item['media_url']?.toString() ??
              '',

          'media_urls':
          _stringList(
            item['media_urls'],
          ),

          'images':
          _stringList(
            item['images'],
          ),

          'file_url':
          item['file_url']?.toString() ??
              '',

          'all_media_paths':
          _stringList(
            item['all_media_paths'],
          ),

          'media':
          item['media'] is List
              ? List<dynamic>.from(
            item['media'],
          )
              : <dynamic>[],

          // ========================================================
          // Student Answer Variants
          // ========================================================

          'has_answer_variants':
          answerVariants.isNotEmpty,

          'answer_variants_count':
          answerVariants.length,

          'answer_variants':
          answerVariants,

          // ========================================================
          // Version
          // ========================================================

          'schema_version': '2.0',

          'createdAt':
          FieldValue.serverTimestamp(),

          'updatedAt':
          FieldValue.serverTimestamp(),
        };

        await docRef.set(newDocument);

        createdCount++;

        if (answerVariants.isNotEmpty) {
          variantsAdded++;
        }
      }

      debugPrint(
        '======================================',
      );
      debugPrint(
        '🎉 تم تحديث Knowledge Base بنجاح!',
      );
      debugPrint(
        '🆕 أسئلة جديدة: $createdCount',
      );
      debugPrint(
        '♻️ أسئلة موجودة تم تحديثها: $updatedCount',
      );
      debugPrint(
        '📝 إجابات طلاب ناجحة مضافة: $variantsAdded',
      );
      debugPrint(
        '🔥 Collection: knowledge_base',
      );
      debugPrint(
        '======================================',
      );
    } catch (e, stackTrace) {
      debugPrint(
        '❌ خطأ أثناء حفظ Quiz في Knowledge Base: $e',
      );
      debugPrint(
        '📌 Details: $stackTrace',
      );

      rethrow;
    }
  }

  // ============================================================
  // 6. تقييم الاختبار وإنهاؤه
  // ============================================================

  Future<void> _submitAndEvaluateQuiz() async {
    setState(() {
      isLoading = true;
    });

    try {
      final List<Map<String, dynamic>> results = [];
      int totalScore = 0;

      for (final item in _userAnswers) {
        final eval = _evaluateAnswerLocally(
          modelAnswer:
          item['modelAnswer']?.toString() ??
              '',
          studentAnswer:
          item['studentAnswer']?.toString() ??
              '',
        );

        final int score =
        (eval['score'] as num).toInt();

        final double matchRatio =
        (eval['matchRatio'] as num)
            .toDouble();

        totalScore += score;

        results.add({
          ...item,
          'score': score,
          'matchRatio': matchRatio,
          'feedback':
          eval['feedback']?.toString() ?? '',
        });
      }

      // ==========================================================
      // الحفظ في نفس Knowledge Base
      // ==========================================================

      await _saveQuestionsToKnowledgeBase(
        results,
      );

      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => QuizResultScreen(
            results: results,
            totalScore: totalScore,
            maxScore:
            widget.questions.length * 10,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'حدث خطأ أثناء حفظ نتائج الاختبار: $e',
          ),
        ),
      );
    }
  }

  // ============================================================
  // 7. الانتقال للسؤال التالي
  // ============================================================

  void _nextQuestion() {
    if (_answerController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'يرجى كتابة إجابة قبل الانتقال للسؤال التالي',
          ),
        ),
      );
      return;
    }

    final currentQuestion =
    widget.questions[currentIndex];

    _userAnswers.add({
      'question':
      currentQuestion['question'] ??
          currentQuestion['questionText'] ??
          '',

      'modelAnswer':
      currentQuestion['answer'] ??
          currentQuestion['modelAnswer'] ??
          '',

      'studentAnswer':
      _answerController.text.trim(),

      'isGenerated':
      currentQuestion['isGenerated'] ?? false,

      // ==========================================================
      // Knowledge Base Metadata
      // ==========================================================

      'category':
      currentQuestion['category'] ??
          'quiz',

      'main_keyword':
      currentQuestion['main_keyword'] ??
          currentQuestion['mainKeyword'] ??
          '',

      'keywords':
      currentQuestion['keywords'] ?? [],

      'intents':
      currentQuestion['intents'] ?? [],

      'parent_id':
      currentQuestion['parent_id'] ??
          currentQuestion['parentId'] ??
          '',

      'children_ids':
      currentQuestion['children_ids'] ??
          currentQuestion['childrenIds'] ??
          [],

      'related_ids':
      currentQuestion['related_ids'] ??
          currentQuestion['relatedIds'] ??
          [],

      // ==========================================================
      // Media
      // ==========================================================

      'has_media':
      currentQuestion['has_media'] ??
          false,

      'media_type':
      currentQuestion['media_type'] ??
          'text',

      'media_url':
      currentQuestion['media_url'] ?? '',

      'media_urls':
      currentQuestion['media_urls'] ?? [],

      'images':
      currentQuestion['images'] ?? [],

      'file_url':
      currentQuestion['file_url'] ?? '',

      'all_media_paths':
      currentQuestion['all_media_paths'] ?? [],

      'media':
      currentQuestion['media'] ?? [],
    });

    _answerController.clear();

    if (currentIndex <
        widget.questions.length - 1) {
      setState(() {
        currentIndex++;
      });
    } else {
      _submitAndEvaluateQuiz();
    }
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  // ============================================================
  // 8. UI
  // ============================================================

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment:
            MainAxisAlignment.center,
            children: const [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text(
                'جاري تقييم الإجابات ومزامنة البيانات مع قاعدة المعرفة...',
              ),
            ],
          ),
        ),
      );
    }

    if (widget.questions.isEmpty) {
      return const Scaffold(
        body: Center(
          child: Text(
            'لا توجد أسئلة متاحة.',
          ),
        ),
      );
    }

    final currentQ =
    widget.questions[currentIndex];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'سؤال ${currentIndex + 1} من ${widget.questions.length}',
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(
              value:
              (currentIndex + 1) /
                  widget.questions.length,
            ),

            const SizedBox(height: 24),

            Text(
              currentQ['question'] ??
                  currentQ['questionText'] ??
                  '',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
              textDirection:
              TextDirection.rtl,
            ),

            const SizedBox(height: 16),

            TextField(
              controller:
              _answerController,
              maxLines: 4,
              textDirection:
              TextDirection.rtl,
              decoration:
              const InputDecoration(
                hintText:
                'اكتب إجابتك هنا بالتفصيل...',
                border:
                OutlineInputBorder(),
              ),
            ),

            const Spacer(),

            ElevatedButton(
              onPressed: _nextQuestion,
              style:
              ElevatedButton.styleFrom(
                padding:
                const EdgeInsets.all(16),
              ),
              child: Text(
                currentIndex ==
                    widget.questions.length -
                        1
                    ? 'إنهاء الاختبار وإرسال'
                    : 'السؤال التالي',
                style:
                const TextStyle(
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
