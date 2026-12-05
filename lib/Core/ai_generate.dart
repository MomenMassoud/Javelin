import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';
import '../../../Core/Utils/app.images.dart';

class AiCoachService {
  List<_IndexedKnowledge> _knowledgeIndex = [];
  bool _isInitializing = false;
  Completer<void>? _initCompleter;

  static const double _minimumScore = 4.0;
  int _requestId = 0;
  final Random _random = Random();

  void clearConversationContext() {}

  // ============================================================
  // 1. تحميل وقراءة قاعدة البيانات JSON
  // ============================================================
  Future<List<_IndexedKnowledge>> _loadKnowledgeBase() async {
    if (_knowledgeIndex.isNotEmpty) return _knowledgeIndex;

    if (_isInitializing) {
      await _initCompleter?.future;
      return _knowledgeIndex;
    }

    _isInitializing = true;
    _initCompleter = Completer<void>();

    try {
      final jsonString = await rootBundle.loadString(AppImages.appjs);
      final dynamic decoded = json.decode(jsonString);
      final List<Map<String, dynamic>> rawDocuments = [];

      void collect(dynamic node, {String category = 'عام'}) {
        if (node is List) {
          for (final child in node) collect(child, category: category);
          return;
        }

        if (node is! Map) return;
        final map = Map<String, dynamic>.from(node);
        final currentCategory = map['category']?.toString() ?? category;

        // لازم يكون فيه سؤال أو عنوان (عشان نتجنب وصف الـ dataset الرئيسي)
        final hasContent = map['question'] != null || map['title'] != null;

        if (hasContent) {
          final doc = <String, dynamic>{
            'id': map['id']?.toString() ?? '',
            'category': currentCategory,
            'main_keyword': map['main_keyword']?.toString() ?? '',
            'question': map['question']?.toString() ?? map['title']?.toString() ?? '',
            'title': map['title']?.toString() ?? map['question']?.toString() ?? '',
            'description': map['description']?.toString() ?? '',
            'answer': map['answer']?.toString() ?? map['description']?.toString() ?? '',
            'type': map['type']?.toString() ?? 'knowledge',
            'content_role': map['content_role']?.toString() ?? '',
            'keywords': _stringList(map['keywords']),
            'related_ids': _stringList(map['related_ids'] ?? map['relatedIds']),
          };

          final Set<String> mediaPaths = {};
          if (map['media_url'] != null && map['media_url'].toString().isNotEmpty) {
            mediaPaths.add(map['media_url'].toString());
          }
          if (map['media_urls'] is List) {
            for (var u in map['media_urls']) {
              if (u.toString().isNotEmpty) mediaPaths.add(u.toString());
            }
          }
          if (map['images'] is List) {
            for (var img in map['images']) {
              if (img.toString().isNotEmpty) mediaPaths.add(img.toString());
            }
          }
          if (map['all_media_paths'] is List) {
            for (var p in map['all_media_paths']) {
              if (p.toString().isNotEmpty) mediaPaths.add(p.toString());
            }
          }

          doc['media_paths'] = mediaPaths.toList();
          rawDocuments.add(doc);
        }

        for (final key in ['items', 'topics', 'children', 'sub_answers']) {
          if (map[key] is List) {
            for (final child in map[key]) collect(child, category: currentCategory);
          }
        }
      }

      collect(decoded);
      _knowledgeIndex = rawDocuments.map(_buildIndexEntry).toList(growable: false);
      _buildVocabulary(_knowledgeIndex);
      _prepareLearningPath(_knowledgeIndex);
      _initCompleter?.complete();
    } catch (e) {
      _initCompleter?.completeError(e);
    } finally {
      _isInitializing = false;
    }

    return _knowledgeIndex;
  }

  static List<String> _stringList(dynamic value) {
    if (value is! Iterable) return <String>[];
    return value.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toSet().toList();
  }

  // ============================================================
  // 2. معالجة النصوص والفهرسة
  // ============================================================
  String _normalizeText(String text) {
    var value = text.toLowerCase().trim();
    // حذف التشكيل والتطويل
    value = value.replaceAll(RegExp(r'[ً-ٰٟۖ-ۭـ]'), '');
    value = value
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll('ء', '');
    // الأرقام العربية -> إنجليزية
    const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < arabicDigits.length; i++) {
      value = value.replaceAll(arabicDigits[i], i.toString());
    }
    // تكرار الحرف 3 مرات أو أكتر (الرمممح -> الرمح)
    value = value.replaceAllMapped(RegExp(r'(.)\1{2,}'), (m) => m[1]!);
    // ✅ علامات الترقيم العربية (؟ ، ؛) كانت بتفضل ملزقة في الكلمة وبتبوّظ المطابقة
    value = value.replaceAll(RegExp(r'[؟،؛٪-٭]'), ' ');
    return value
        .replaceAll(RegExp(r'[^\w\s؀-ۿ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  // كلمات الوصل (فصحى + مصري) — بتتعمل لها normalize بنفس طريقة النص
  late final Set<String> _stopWords = (
      'في من على الى عن مع هذا هذه تم هل كيف ما ماذا لماذا منذ كان يكون ان او ام '
          'ايه اي ايش هي هو دي ده دا يعني ممكن لو عايز عايزه عاوز قولي اشرح اشرحلي وضح '
          'هما بتاع بتاعه هى ازاي'
  ).split(' ').map(_normalizeText).toSet();

  // جمع -> مفرد لكلمات مهمة (مراحل = مرحلة ... إلخ)
  static const Map<String, String> _synonyms = {
    'مراحل': 'مرحله',
    'خطوات': 'خطوه',
    'اخطاء': 'خطا',
    'قبضات': 'قبضه',
    'مسكات': 'مسكه',
  };

  String _stripPrefix(String w) {
    for (final p in const ['وال', 'بال', 'لل', 'ال']) {
      if (w.startsWith(p) && w.length - p.length >= 3) return w.substring(p.length);
    }
    return w;
  }

  String _stem(String word) {
    var w = _synonyms[word] ?? word;
    w = _stripPrefix(w);
    w = _synonyms[w] ?? w;
    if (w.endsWith('ات') && w.length > 4) {
      w = w.substring(0, w.length - 2);
    } else if (w.endsWith('ه') && w.length > 3) {
      w = w.substring(0, w.length - 1);
    }
    return w;
  }

  /// كلمات مُجذّرة (stemmed) بدون كلمات الوصل
  Set<String> _getWords(String text, [Set<String> skip = const <String>{}]) {
    final norm = _normalizeText(text);
    if (norm.isEmpty) return {};
    final result = <String>{};
    for (final w in norm.split(' ')) {
      if (w.length < 2 || _stopWords.contains(w) || skip.contains(w)) continue;
      final s = _stem(w);
      if (!_stopWords.contains(s)) result.add(s);
    }
    return result;
  }

  /// كلمات بدون "ال" فقط (بتفرّق بين مراحل / مرحلة)
  Set<String> _getRawWords(String text, [Set<String> skip = const <String>{}]) {
    final norm = _normalizeText(text);
    if (norm.isEmpty) return {};
    return norm
        .split(' ')
        .where((w) => w.length >= 2 && !_stopWords.contains(w) && !skip.contains(w))
        .map(_stripPrefix)
        .toSet();
  }

  double _roleWeight(String role) {
    switch (role) {
      case 'primary_knowledge':
        return 1.0;
      case 'supporting_knowledge':
        return 0.8;
      case 'expanded_theory':
        return 0.5;
      default:
        return 0.3;
    }
  }

  _IndexedKnowledge _buildIndexEntry(Map<String, dynamic> item) {
    final q = item['question']?.toString() ?? '';
    final t = item['title']?.toString() ?? '';
    final k = item['main_keyword']?.toString() ?? '';
    final a = item['answer']?.toString() ?? '';
    final d = item['description']?.toString() ?? '';
    final customKeywords = (item['keywords'] as List<String>? ?? []).join(' ');

    final nQuestion = _normalizeText(q.isNotEmpty ? q : t);
    final nTitle = _normalizeText(t);
    final nAnswer = _normalizeText(a.isNotEmpty ? a : d);
    final media = List<String>.from(item['media_paths'] ?? const <String>[]);
    // عنصر "ميديا بس": الإجابة مجرد عنوان/وصف قصير (زي فيديوهات التمرينات)
    final longestTitle = nTitle.length > nQuestion.length ? nTitle.length : nQuestion.length;
    final pureMedia = media.isNotEmpty && nAnswer.length <= longestTitle + 15;

    return _IndexedKnowledge(
      data: item,
      normalizedQuestion: nQuestion,
      normalizedTitle: nTitle,
      mediaPaths: media,
      isMediaType: item['type']?.toString() == 'media',
      isPureMedia: pureMedia,
      hasVideo: media.any(_isVideoPath),
      hasImage: media.any((p) => !_isVideoPath(p)),
      questionWords: _getWords('$q $t'),
      rawQuestionWords: _getRawWords('$q $t'),
      keywordWords: _getWords('$k $customKeywords'),
      answerWords: _getWords('$a $d'),
      roleWeight: _roleWeight(item['content_role']?.toString() ?? ''),
    );
  }

  // ============================================================
  // تصحيح الأخطاء الإملائية (Fuzzy matching على مفردات قاعدة المعرفة)
  // ============================================================
  Map<String, int> _vocab = {};
  final Map<String, String> _correctionCache = {};

  void _buildVocabulary(List<_IndexedKnowledge> entries) {
    final vocab = <String, int>{};
    for (final e in entries) {
      for (final w in e.questionWords) {
        vocab[w] = (vocab[w] ?? 0) + 1;
      }
      for (final w in e.keywordWords) {
        vocab[w] = (vocab[w] ?? 0) + 1;
      }
      for (final w in e.answerWords) {
        vocab[w] = (vocab[w] ?? 0) + 1;
      }
    }
    _vocab = vocab;
    _correctionCache.clear();
  }

  /// مسافة التحرير (Damerau-Levenshtein) مع حد أقصى للتوقف المبكر
  int _editDistance(String a, String b, int maxDist) {
    final la = a.length;
    final lb = b.length;
    if ((la - lb).abs() > maxDist) return maxDist + 1;

    var prev2 = List<int>.filled(lb + 1, 0);
    var prev = List<int>.generate(lb + 1, (j) => j);

    for (var i = 1; i <= la; i++) {
      final cur = List<int>.filled(lb + 1, 0);
      cur[0] = i;
      for (var j = 1; j <= lb; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        var v = min(min(prev[j] + 1, cur[j - 1] + 1), prev[j - 1] + cost);
        if (i > 1 &&
            j > 1 &&
            a.codeUnitAt(i - 1) == b.codeUnitAt(j - 2) &&
            a.codeUnitAt(i - 2) == b.codeUnitAt(j - 1)) {
          v = min(v, prev2[j - 2] + 1); // حرفين مقلوبين (الرمج / الرجم)
        }
        cur[j] = v;
      }
      prev2 = prev;
      prev = cur;
    }
    return prev[lb];
  }

  /// بيحاول يصلّح الكلمة لو مش موجودة في مفردات الدليل
  String _correctWord(String w) {
    if (w.length < 3 || _vocab.containsKey(w)) return w;
    final cached = _correctionCache[w];
    if (cached != null) return cached;

    var result = w;

    // 1) حرف عطف/جر لازق في الكلمة (والرمح، بالرمح، فالرمح)
    if (w.length > 3 && 'وبلفك'.contains(w[0]) && _vocab.containsKey(w.substring(1))) {
      result = w.substring(1);
    }
    // 2) كتابة التاء المربوطة "ت" بدل "ه/ة" (مرحلت / وقفت)
    else if (w.endsWith('ت') &&
        _vocab.containsKey(_stem('${w.substring(0, w.length - 1)}ه'))) {
      result = _stem('${w.substring(0, w.length - 1)}ه');
    }
    // 3) أقرب كلمة في المفردات (حرف زيادة / ناقص / غلط / مقلوب)
    else if (w.length >= 4) {
      final maxDist = w.length <= 5 ? 1 : 2;
      var bestDist = maxDist + 1;
      var bestFreq = 0;
      for (final entry in _vocab.entries) {
        final d = _editDistance(w, entry.key, maxDist);
        if (d <= maxDist && (d < bestDist || (d == bestDist && entry.value > bestFreq))) {
          bestDist = d;
          bestFreq = entry.value;
          result = entry.key;
        }
      }
    }

    _correctionCache[w] = result;
    return result;
  }

  Set<String> _correctWords(Set<String> words) => words.map(_correctWord).toSet();

  // ============================================================
  // مسار التدرج التعليمي (بيتستخدم لاقتراح 5 أسئلة بعد كل إجابة)
  // كل سؤال لازم يكون موجود بنصه في ملف الـ JSON
  // ============================================================
  static const List<String> _learningPath = [
    // 0-4: الهدف والقوانين
    'ما هو الهدف من مسابقة رمي الرمح؟',
    'كيفية احتساب عدد محاولات رمي الرمح للسيدات',
    'متى تحتسب المحاولة صحيحة في رمي الرمح',
    'متى تحتسب المحاولة فاشلة والأخطاء القانونية في رمي الرمح',
    'كيفية قياس المسافة في مسابقة رمي الرمح',
    // 5-9: مواصفات الرمح والملعب
    'مواصفات الرمح الأجزاء والخامات',
    'وزن الرمح القانوني للسيدات',
    'طول الرمح القانوني للسيدات',
    'طول طريق الاقتراب في مسابقة رمي الرمح',
    'مواصفات مقطع الرمي',
    // 10-11: الإعداد البدني
    'ما أهم المقاييس الجسمية للاعب رمي الرمح؟',
    'ما أهم الصفات البدنية المطلوبة في رمي الرمح؟',
    // 12: القبضات
    'انواع القبضات في رمي الرمح',
    // 13-20: المراحل الفنية
    'المراحل الفنية لمسابقة رمي الرمح',
    'ما هي مرحلة مسك وحمل الأداة؟',
    'ما هي مرحلة وقفة الاستعداد؟',
    'ما هي مرحلة الاقتراب الأمامي؟',
    'ما هي مرحلة الخطوات الجانبية؟',
    'ما هي مرحلة وضع الرمي؟',
    'ما هي مرحلة الرمي؟',
    'ما هي مرحلة التخلص والاتزان؟',
    // 21-27: التدرج التعليمي
    'كيف يتم تعليم المسكة الصحيحة للرمح؟',
    'كيف يتم تعليم وقفة الاستعداد؟',
    'كيف يتم تعليم الرمي من الثبات؟',
    'كيف يتم تعليم مرحلة وضع الرمي بدون أداة؟',
    'كيف يتم تعليم الخطوات الجانبية؟',
    'كيف يتم الربط بين الجري الأمامي والخطوات الجانبية؟',
    'كيف يتم أداء مسابقة رمي الرمح كاملة؟',
    // 28-32: الأخطاء الشائعة
    'ما هي الأخطاء الشائعة في رمي الرمح وكيف أصححها نظريًا وعمليًا؟',
    'أخطاء مرحلة الاقتراب وتصحيحها',
    'أخطاء مرحلة الخطوات الجانبية وتصحيحها',
    'أخطاء مرحلة وضع الرمي وتصحيحها',
    'أخطاء مرحلة الرمي وتصحيحها',
    // 33-35: التمرينات والأدوات والتاريخ
    'التمرينات التحسينية والتكميلية',
    'الادوات البديلة والمساعدة',
    'التطور التاريخي للرمح',
  ];

  // لو العنصر مش في المسار بنحدد مكانه تقريباً من الـ category
  static const Map<String, int> _categoryStart = {
    'قوانين': 1,
    'مواصفات': 5,
    'إعداد': 10,
    'مراحل': 13,
    'المراحل': 13,
    'تدرج': 21,
    'أخطاء': 28,
    'تمرينات': 33,
    'تدريب': 33,
    'تاريخ': 35,
  };

  final Map<String, int> _answerToStep = {};
  final List<Set<String>> _stepWords = [];

  void _prepareLearningPath(List<_IndexedKnowledge> entries) {
    _answerToStep.clear();
    _stepWords.clear();

    final byQuestion = <String, _IndexedKnowledge>{};
    for (final e in entries) {
      byQuestion.putIfAbsent(e.normalizedQuestion, () => e);
    }

    for (var i = 0; i < _learningPath.length; i++) {
      final q = _learningPath[i];
      _stepWords.add(_getWords(q));
      final e = byQuestion[_normalizeText(q)];
      if (e != null) {
        final a = _normalizeText(e.data['answer']?.toString() ?? '');
        if (a.isNotEmpty) _answerToStep.putIfAbsent(a, () => i);
      }
    }
  }

  /// بيحدد العنصر اللي جاوبنا بيه واقف فين في مسار التدرج (-1 = مش معروف)
  int _classifyStep(Map<String, dynamic> match) {
    // 1) نفس الإجابة بالظبط (الأسئلة الموسّعة بتشارك إجابة السؤال الأصلي)
    final answer = _normalizeText(match['answer']?.toString() ?? '');
    final byAnswer = _answerToStep[answer];
    if (byAnswer != null) return byAnswer;

    // 2) أقرب سؤال في المسار من حيث الكلمات
    final qWords = _getWords('${match['question']} ${match['title']}');
    var bestScore = 0.0;
    var bestStep = -1;
    if (qWords.isNotEmpty) {
      for (var i = 0; i < _stepWords.length; i++) {
        final sw = _stepWords[i];
        if (sw.isEmpty) continue;
        final hits = qWords.where(sw.contains).length;
        final dice = 2 * hits / (qWords.length + sw.length);
        if (dice > bestScore) {
          bestScore = dice;
          bestStep = i;
        }
      }
    }
    if (bestScore >= 0.5) return bestStep;

    // 3) من الـ category
    final cat = match['category']?.toString() ?? '';
    for (final e in _categoryStart.entries) {
      if (cat.contains(e.key)) return e.value;
    }
    return -1;
  }

  /// 5 أسئلة مقترحة = الخطوات التالية في مسار التدرج بعد موضوع الإجابة الحالية
  List<String> _buildLearningSuggestions({Map<String, dynamic>? currentMatch, int count = 5}) {
    final total = _learningPath.length;
    final current = currentMatch == null ? -1 : _classifyStep(currentMatch);
    final result = <String>[];

    for (var j = 1; j <= total && result.length < count; j++) {
      final idx = current >= 0 ? (current + j) % total : j - 1;
      if (idx == current) continue;
      result.add(_learningPath[idx]);
    }
    return result;
  }

  // ============================================================
  // تقييم تطابق سؤال المستخدم مع عنصر في قاعدة المعرفة
  // (تغطية الكلمات + Dice على كلمات السؤال + مطابقة العبارة + أولوية الدور)
  // ============================================================
  double _scoreEntry(
      _IndexedKnowledge e,
      Set<String> userWords,
      Set<String> userRaw,
      String normalizedUser,
      ) {
    if (userWords.isEmpty) return 0;

    final q = e.questionWords;
    int hitQ = 0, hitK = 0, hitA = 0;
    for (final w in userWords) {
      if (q.contains(w)) {
        hitQ++;
      } else if (e.keywordWords.contains(w)) {
        hitK++;
      } else if (e.answerWords.contains(w)) {
        hitA++;
      }
    }

    final coverage = (hitQ + 0.5 * hitK + 0.2 * hitA) / userWords.length;
    final dice = q.isEmpty ? 0.0 : (2 * hitQ) / (userWords.length + q.length);

    var score = coverage * 6 + dice * 10;

    final nq = e.normalizedQuestion;
    final nt = e.normalizedTitle;
    // مطابقة تامة للسؤال أو للعنوان
    if (normalizedUser == nq || (nt.isNotEmpty && normalizedUser == nt)) score += 20;
    if (userWords.length >= 2 &&
        ((nq.isNotEmpty && (nq.contains(normalizedUser) || normalizedUser.contains(nq))) ||
            (nt.isNotEmpty && (nt.contains(normalizedUser) || normalizedUser.contains(nt))))) {
      score += 4; // السؤال/العنوان جزء من الآخر
    }
    if (userRaw.isNotEmpty) {
      final rawHits = userRaw.where(e.rawQuestionWords.contains).length;
      score += 2 * rawHits / userRaw.length; // يفرّق بين الجمع والمفرد
    }

    return score + e.roleWeight;
  }

  String _getRandomCoachIntro(String title) {
    final intros = [
      'سؤال ذكي جدًا بخصوص ($title)! تعالي أشرح لكِ التفاصيل الفنية خطوة بخطوة:',
      'أنا معكِ دائمًا لتحسين أداءكِ 💪.. بخصوص ($title)، إليك الشرح والتوضيح:',
      'خطوة ممتازة لرفع مستواكِ! التفاصيل النظرية الخاصة بـ ($title) كالتالي:',
      'يسعدني جدًا اهتمامكِ بالتكنيك الصحيح! بخصوص ($title):',
      'عاش يا كابتن! تركيزكِ على التكنيك هو ما يصنع الفرق. إليك التفاصيل حول ($title):',
      'سؤال في محلّه تمامًا! دعيني أوضح لكِ المفهوم الفني لـ ($title):',
    ];
    return intros[_random.nextInt(intros.length)];
  }

  // ============================================================
  // نية السؤال: نظري / ميديا / الاتنين
  //  - كلمات ميديا فقط (صور، فيديو، وريني...)      -> ميديا
  //  - كلمات نظري فقط (نظري، شرح، مكتوب...)        -> نظري بدون ميديا
  //  - الاتنين مع بعض (نظريًا وعمليًا / X وصور ...)  -> نظري + ميديا
  //  - مفيش كلمات نية                              -> زي الأول (الإجابة + ميديا الموضوع لو موجودة)
  //  - السؤال مطابق تمامًا لسؤال/عنوان في الدليل    -> بنرجّع الإجابة المرتبطة بيه زي ما هي
  // عدّلي القوائم دي لو عايزة تضيفي كلمات جديدة
  // ============================================================
  static const String _mediaWordsRaw =
      'صورة صور صورها فيديو فيديوهات فديو ميديا مرئي مرئية وريني ورني اعرض اعرضلي فرجني ريني عملي عمليا تطبيقي تطبيقيا';
  static const String _mediaNounsRaw = 'صورة صور فيديو فيديوهات ميديا';
  static const String _videoWordsRaw = 'فيديو فيديوهات فديو';
  static const String _imageWordsRaw = 'صورة صور صورها';
  static const String _theoryWordsRaw = 'نظري نظريا نظرية شرح بالشرح شرحا مكتوب كتابيا نصي نصا';
  static const String _bothMarkersRaw = 'معها معاها ومعها ومعاها';
  static const String _questionStartersRaw =
      'ما ماذا كيف متى لماذا هل اين ايه ايش كم ازاي عرف عرفني اذكر اشرح وضح قولي ليه وريني ورني اعرض اعرضلي';
  static const String _conjunctionsRaw = 'و وكمان كمان بعدين وبعدين ثم كذلك وايضا ايضا';

  static const double _compoundMinScore = 8.0;
  static const int _maxCompoundParts = 4;

  late final Set<String> _mediaWords = _mediaWordsRaw.split(' ').map(_normalizeText).toSet();
  late final Set<String> _mediaNouns = _mediaNounsRaw.split(' ').map(_normalizeText).toSet();
  late final Set<String> _videoWords = _videoWordsRaw.split(' ').map(_normalizeText).toSet();
  late final Set<String> _imageWords = _imageWordsRaw.split(' ').map(_normalizeText).toSet();
  late final Set<String> _theoryWords = _theoryWordsRaw.split(' ').map(_normalizeText).toSet();
  late final Set<String> _bothMarkers = _bothMarkersRaw.split(' ').map(_normalizeText).toSet();
  late final Set<String> _questionStarters = _questionStartersRaw.split(' ').map(_normalizeText).toSet();
  late final Set<String> _conjunctions = _conjunctionsRaw.split(' ').map(_normalizeText).toSet();

  /// الكلمة موجودة في المجموعة (مع مراعاة ال التعريف وحروف الواو والباء والفاء اللازقة)
  bool _tokenIn(Set<String> set, String tok) {
    if (set.contains(tok)) return true;
    if (set.contains(_stripPrefix(tok))) return true;
    if (tok.length > 3 && 'وبف'.contains(tok[0])) {
      final rest = tok.substring(1);
      if (set.contains(rest) || set.contains(_stripPrefix(rest))) return true;
    }
    return false;
  }

  _IntentInfo _detectIntent(String normalizedText) {
    final tokens = normalizedText.split(' ').where((t) => t.isNotEmpty).toList();
    var media = false;
    var theory = false;
    var both = false;
    var wantsVideo = false;
    var wantsImage = false;
    final skip = <String>{};

    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      // "... مع صور" / "... مع فيديو" => الاتنين
      if (t == 'مع' && i + 1 < tokens.length && _tokenIn(_mediaWords, tokens[i + 1])) both = true;
      if (_tokenIn(_mediaWords, t)) {
        media = true;
        skip.add(t);
        if (_tokenIn(_videoWords, t)) wantsVideo = true;
        if (_tokenIn(_imageWords, t)) wantsImage = true;
        // "المقاييس وصور" / "الأدوات والفيديو" => عايز الاتنين
        if (i > 0 && t.length > 2 && t.startsWith('و') && _tokenIn(_mediaNouns, t)) both = true;
      } else if (_tokenIn(_theoryWords, t)) {
        theory = true;
        skip.add(t);
      } else if (_bothMarkers.contains(t)) {
        both = true;
        skip.add(t);
      }
    }

    var intent = _Intent.auto;
    if (media && theory) {
      intent = _Intent.both;
    } else if (media) {
      intent = both ? _Intent.both : _Intent.media;
    } else if (theory) {
      intent = _Intent.theory;
    }
    return _IntentInfo(intent, skip, wantsVideo, wantsImage);
  }

  /// لو المستخدم قال "صور" نرجّع الصور بس، ولو قال "فيديو" نرجّع الفيديوهات بس (لو الموضوع فيه منهم)
  List<String> _pickKind(List<String> media, _IntentInfo info) {
    if (info.wantsVideo && !info.wantsImage && media.any(_isVideoPath)) {
      return media.where(_isVideoPath).toList();
    }
    if (info.wantsImage && !info.wantsVideo && media.any((p) => !_isVideoPath(p))) {
      return media.where((p) => !_isVideoPath(p)).toList();
    }
    return media;
  }

  // ============================================================
  // تقسيم السؤال المركب (سؤالين جوه بعض) لأسئلة منفصلة
  // ============================================================
  bool _isQuestionStarter(String tok) {
    if (_questionStarters.contains(tok)) return true;
    return tok.length > 2 && tok.startsWith('و') && _questionStarters.contains(tok.substring(1));
  }

  List<String> _splitQuestions(String text) {
    final rough = text.split(RegExp(r'[؟?!؛;\n]'));
    final segments = <String>[];

    for (final piece in rough) {
      final tokens = _normalizeText(piece).split(' ').where((t) => t.isNotEmpty).toList();
      if (tokens.isEmpty) continue;

      var current = <String>[];
      for (var i = 0; i < tokens.length; i++) {
        final t = tokens[i];
        if (current.isNotEmpty) {
          // "... وما هي ..." / "... و كيف ..." / "... وكمان ايه ..."
          if (_conjunctions.contains(t) && i + 1 < tokens.length && _isQuestionStarter(tokens[i + 1])) {
            segments.add(current.join(' '));
            current = <String>[];
            continue;
          }
          if (t.length > 2 && t.startsWith('و') && _questionStarters.contains(t.substring(1))) {
            segments.add(current.join(' '));
            current = <String>[t.substring(1)];
            continue;
          }
        }
        current.add(t);
      }
      if (current.isNotEmpty) segments.add(current.join(' '));
    }

    // جزء قصير جدًا (مثلاً "وما أمثلتها") بياخد سياق الجزء اللي قبله
    final result = <String>[];
    String? previous;
    for (final seg in segments) {
      var s = seg;
      if (previous != null && _getWords(s).length < 2) s = '$previous $s';
      result.add(s);
      previous = seg;
    }
    return result;
  }

  // ============================================================
  // اختيار أفضل إجابة لسؤال واحد حسب النية (نظري / ميديا / الاتنين)
  // ============================================================
  _Resolved? _resolve(String text, List<_IndexedKnowledge> knowledge) {
    final normalizedUser = _normalizeText(text);
    if (normalizedUser.isEmpty) return null;

    final info = _detectIntent(normalizedUser);
    var userWords = _correctWords(_getWords(text, info.skip));
    var userRaw = _getRawWords(text, info.skip);
    if (userWords.isEmpty) {
      // السؤال كله كلمات نية (مثلاً "صور") -> نبحث بيها زي ما هي
      userWords = _correctWords(_getWords(text));
      userRaw = _getRawWords(text);
    }
    if (userWords.isEmpty) return null;

    final wantsMedia = info.intent == _Intent.media || info.intent == _Intent.both;

    _IndexedKnowledge? bestAll;
    _IndexedKnowledge? bestText; // أفضل إجابة نظرية (بدون عناصر الميديا الصرفة)
    _IndexedKnowledge? bestMedia; // أفضل عنصر عنده ميديا
    _IndexedKnowledge? bestExact;
    var sAll = 0.0;
    var sText = 0.0;
    var sMedia = 0.0;
    var sMediaBoosted = 0.0;
    final kindVideo = info.wantsVideo && !info.wantsImage;
    final kindImage = info.wantsImage && !info.wantsVideo;
    _IndexedKnowledge? bestKind;
    var sKind = 0.0;
    var sKindBoosted = 0.0;
    var sExact = 0.0;

    for (final entry in knowledge) {
      // لازم كلمة واحدة على الأقل تتطابق مع السؤال/الكلمات المفتاحية
      final hasRealHit = userWords.any(
            (w) => entry.questionWords.contains(w) || entry.keywordWords.contains(w),
      );
      if (!hasRealHit) continue;

      final score = _scoreEntry(entry, userWords, userRaw, normalizedUser);

      if (normalizedUser == entry.normalizedQuestion ||
          (entry.normalizedTitle.isNotEmpty && normalizedUser == entry.normalizedTitle)) {
        if (score > sExact) {
          sExact = score;
          bestExact = entry;
        }
      }
      if (score > sAll) {
        sAll = score;
        bestAll = entry;
      }
      if (!entry.isPureMedia && score > sText) {
        sText = score;
        bestText = entry;
      }
      if (entry.mediaPaths.isNotEmpty) {
        // لو المستخدم طالب ميديا نفضّل عناصر الميديا المخصصة
        var boosted = score + (wantsMedia && entry.isMediaType ? 5.0 : 0.0);
        if (info.wantsVideo && entry.hasVideo) boosted += 4.0;
        if (info.wantsImage && entry.hasImage) boosted += 4.0;
        if (boosted > sMediaBoosted) {
          sMediaBoosted = boosted;
          sMedia = score;
          bestMedia = entry;
        }
        // المستخدم حدد نوع الميديا (فيديو فقط أو صور فقط) -> أفضل عنصر من النوع ده
        if ((kindVideo && entry.hasVideo) || (kindImage && entry.hasImage)) {
          final kb = score + (entry.isMediaType ? 5.0 : 0.0);
          if (kb > sKindBoosted) {
            sKindBoosted = kb;
            sKind = score;
            bestKind = entry;
          }
        }
      }
    }

    final exact = bestExact;
    final all = bestAll;
    final txt = bestText;
    var med = bestMedia;
    if (bestKind != null && sKind >= _minimumScore && sKind >= 0.4 * sMedia) {
      med = bestKind;
      sMedia = sKind;
    }

    // سؤال مطابق تمامًا لسؤال/عنوان -> الإجابة المرتبطة بيه زي ما هي
    if (exact != null) {
      return _Resolved(
          entry: exact.data,
          media: exact.mediaPaths,
          score: sExact,
          exact: true,
          mediaOnly: exact.isPureMedia);
    }

    if (info.intent == _Intent.theory) {
      if (txt == null || sText < _minimumScore) return null;
      return _Resolved(entry: txt.data, media: const <String>[], score: sText);
    }

    if (info.intent == _Intent.media) {
      if (med != null && sMedia >= _minimumScore) {
        return _Resolved(entry: med.data, media: _pickKind(med.mediaPaths, info), score: sMedia, mediaOnly: true);
      }
      // مفيش ميديا للموضوع ده -> نرجّع النظري ونوضّح
      if (txt != null && sText >= _minimumScore) {
        return _Resolved(entry: txt.data, media: const <String>[], score: sText, mediaMissing: true);
      }
      return null;
    }

    if (info.intent == _Intent.both) {
      if (txt != null && sText >= _minimumScore) {
        var media = txt.mediaPaths;
        if (med != null && sMedia >= _minimumScore && sMedia >= (media.isEmpty ? 0.5 : 0.7) * sText) {
          media = med.mediaPaths;
        }
        return _Resolved(entry: txt.data, media: _pickKind(media, info), score: sText);
      }
      if (med != null && sMedia >= _minimumScore) {
        return _Resolved(entry: med.data, media: _pickKind(med.mediaPaths, info), score: sMedia, mediaOnly: true);
      }
      return null;
    }

    // auto: نفس السلوك القديم
    if (all == null || sAll < _minimumScore) return null;
    return _Resolved(entry: all.data, media: all.mediaPaths, score: sAll, mediaOnly: all.isPureMedia);
  }

  // ============================================================
  // بناء الرد
  // ============================================================
  String _textBody(Map<String, dynamic> data) {
    final answer = data['answer']?.toString().trim() ?? '';
    final description = data['description']?.toString().trim() ?? '';
    var body = answer.isNotEmpty ? answer : description;
    if (description.isNotEmpty && answer.isNotEmpty && answer != description) {
      body += '\n\n📖 **التفاصيل والشرح النظري المكمل:**\n$description';
    }
    return body;
  }

  bool _isVideoPath(String p) {
    final l = p.toLowerCase();
    return l.endsWith('.mp4') || l.endsWith('.mov') || l.endsWith('.m4v') || l.endsWith('.webm');
  }

  String _mediaLabel(List<String> media) {
    final hasVideo = media.any(_isVideoPath);
    final hasImage = media.any((p) => !_isVideoPath(p));
    if (hasVideo && hasImage) return 'الصور والفيديو';
    if (hasVideo) return media.length > 1 ? 'الفيديوهات' : 'الفيديو';
    return media.length > 1 ? 'الصور' : 'الصورة';
  }

  static const String _mediaMissingNote =
      'لا توجد صور أو فيديو متاحة لهذه الجزئية في دليلي حاليًا، وهذه هي الإجابة النظرية:\n\n';

  String _modeOf(_Resolved r) {
    if (r.mediaOnly) return 'media';
    return r.media.isNotEmpty ? 'theory_and_media' : 'theory';
  }

  Map<String, dynamic> _singleResponse(_Resolved r, int requestId) {
    final data = r.entry;
    final title = data['title']?.toString().trim() ?? '';

    final String reply;
    if (r.mediaOnly) {
      reply = 'تفضلي، هذه ${_mediaLabel(r.media)} الخاصة بـ ($title) 👇';
    } else {
      final note = r.mediaMissing ? _mediaMissingNote : '';
      reply = '${_getRandomCoachIntro(title)}\n\n$note${_textBody(data)}';
    }

    return {
      'reply': reply,
      'category': data['category'] ?? 'المعرفة الفنية',
      'media_paths': List<String>.from(r.media),
      'mode': _modeOf(r),
      // 5 أسئلة مقترحة بتدرج تعليمي بعد موضوع الإجابة
      'suggestions': _buildLearningSuggestions(currentMatch: data),
      'requestId': requestId,
    };
  }

  Map<String, dynamic> _compoundResponse(List<_Resolved> parts, int requestId) {
    final buffer = StringBuffer('سؤالكِ فيه ${parts.length} أسئلة، وهذه إجابة كل واحد منهم بالترتيب:');
    final media = <String>[];
    final partsOut = <Map<String, dynamic>>[];

    for (var i = 0; i < parts.length; i++) {
      final p = parts[i];
      final title = p.entry['title']?.toString().trim() ?? '';
      buffer.write('\n\n**${i + 1}) $title**\n');

      String body;
      if (p.mediaOnly) {
        body = '${_mediaLabel(p.media)} الخاصة بهذا الجزء بالأسفل 👇';
      } else {
        body = '${p.mediaMissing ? _mediaMissingNote : ''}${_textBody(p.entry)}';
      }
      buffer.write(body);

      for (final m in p.media) {
        if (!media.contains(m)) media.add(m);
      }
      partsOut.add({
        'title': title,
        'reply': body,
        'media_paths': List<String>.from(p.media),
        'mode': _modeOf(p),
      });
    }

    return {
      'reply': buffer.toString(),
      'category': parts.first.entry['category'] ?? 'المعرفة الفنية',
      'media_paths': media,
      'mode': 'compound',
      'parts': partsOut,
      'suggestions': _buildLearningSuggestions(currentMatch: parts.last.entry),
      'requestId': requestId,
    };
  }

  // ============================================================
  // 4. دالة الاستجابة
  // ============================================================
  Future<Map<String, dynamic>> askCoach({
    required String userQuestion,
    required String? userId,
    required String userName,
  }) async {
    final currentRequestId = ++_requestId;
    final knowledge = await _loadKnowledgeBase();

    if (_getWords(userQuestion).isEmpty) {
      return {
        'reply': 'أهلاً بكِ! أنا مدربكِ الشخصي والصديق الداعم لكِ في مسيرتكِ برياضة رمي الرمح.',
        'suggestions': _buildLearningSuggestions(),
        'requestId': currentRequestId,
      };
    }

    // 1) السؤال كما هو (لو مطابق تمامًا لسؤال في الدليل نرد عليه مباشرة)
    final whole = _resolve(userQuestion, knowledge);
    if (whole != null && whole.exact) {
      return _singleResponse(whole, currentRequestId);
    }

    // 2) سؤال مركب (سؤالين أو أكتر جوه بعض) -> نجاوب كل جزء لوحده
    final segments = _splitQuestions(userQuestion);
    if (segments.length > 1) {
      final parts = <_Resolved>[];
      final seen = <String>{};
      for (final seg in segments) {
        if (parts.length >= _maxCompoundParts) break;
        final r = _resolve(seg, knowledge);
        if (r == null || r.score < _compoundMinScore) continue;
        final key = '${r.entry['id']}|${r.mediaOnly}|${r.media.length}';
        if (!seen.add(key)) continue;
        parts.add(r);
      }
      if (parts.length >= 2) return _compoundResponse(parts, currentRequestId);
      if (whole == null && parts.length == 1) return _singleResponse(parts.first, currentRequestId);
    }

    // 3) سؤال واحد عادي
    if (whole == null) {
      return {
        'reply': 'سؤال مهم جدًا! لكن هذه الجزئية ليست واضحة تمامًا في دليلي الحالي. يمكنكِ الاستفسار عن الموضوعات التالية:',
        'suggestions': _buildLearningSuggestions(),
        'requestId': currentRequestId,
      };
    }
    return _singleResponse(whole, currentRequestId);
  }

  bool isCurrentRequest(int requestId) => requestId == _requestId;
}

class _IndexedKnowledge {
  final Map<String, dynamic> data;
  final String normalizedQuestion;
  final String normalizedTitle;
  final List<String> mediaPaths;
  final bool isMediaType;
  final bool isPureMedia;
  final bool hasVideo;
  final bool hasImage;
  final Set<String> questionWords;
  final Set<String> rawQuestionWords;
  final Set<String> keywordWords;
  final Set<String> answerWords;
  final double roleWeight;

  const _IndexedKnowledge({
    required this.data,
    required this.normalizedQuestion,
    required this.normalizedTitle,
    required this.mediaPaths,
    required this.isMediaType,
    required this.isPureMedia,
    required this.hasVideo,
    required this.hasImage,
    required this.questionWords,
    required this.rawQuestionWords,
    required this.keywordWords,
    required this.answerWords,
    required this.roleWeight,
  });
}

enum _Intent { auto, theory, media, both }

class _IntentInfo {
  final _Intent intent;
  final Set<String> skip; // كلمات النية (صور/نظري/...) بتتشال من البحث
  final bool wantsVideo;
  final bool wantsImage;
  const _IntentInfo(this.intent, this.skip, this.wantsVideo, this.wantsImage);
}

class _Resolved {
  final Map<String, dynamic> entry;
  final List<String> media;
  final double score;
  final bool exact; // السؤال مطابق تمامًا لسؤال/عنوان موجود
  final bool mediaOnly; // المستخدم طلب ميديا فقط
  final bool mediaMissing; // طلب ميديا ومفيش ميديا للموضوع
  const _Resolved({
    required this.entry,
    required this.media,
    required this.score,
    this.exact = false,
    this.mediaOnly = false,
    this.mediaMissing = false,
  });
}