
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Knowledge Base Admin
///
/// Responsibilities:
/// - Add / edit / delete knowledge items.
/// - Add keywords and intents.
/// - Add direct child questions.
/// - Select related questions.
/// - Add image/video/PDF URLs with title + description.
/// - Store everything using the same Knowledge Base v2 structure
///   used by AiCoachService.
///
/// Firestore collection:
///   knowledge_base
///
/// Main fields:
///   id, type, title, question, answer, description,
///   category, main_keyword, keywords, intents,
///   parent_id, stage_id, related_ids, children_ids,
///   children, media, has_media, media_type, media_url,
///   media_urls, images, file_url, all_media_paths,
///   schema_version, source, isAiGenerated, createdAt, updatedAt.
class KnowledgeBaseAdminPage extends StatefulWidget {
  const KnowledgeBaseAdminPage({super.key});

  @override
  State<KnowledgeBaseAdminPage> createState() =>
      _KnowledgeBaseAdminPageState();
}

class _KnowledgeBaseAdminPageState extends State<KnowledgeBaseAdminPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final TextEditingController _searchController = TextEditingController();

  bool _isAdmin = false;
  bool _checkingAdmin = true;

  @override
  void initState() {
    super.initState();

  }

  Future<void> _checkAdmin() async {
    try {
      final user = _auth.currentUser;

      if (user == null) {
        if (mounted) {
          setState(() {
            _isAdmin = false;
            _checkingAdmin = false;
          });
        }
        return;
      }

      final snapshot =
      await _firestore.collection('users').doc(user.uid).get();

      final role = snapshot.data()?['role']?.toString().toLowerCase();

      if (mounted) {
        setState(() {
          _isAdmin = role == 'admin';
          _checkingAdmin = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isAdmin = false;
          _checkingAdmin = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openEditor({
    DocumentSnapshot<Map<String, dynamic>>? document,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => KnowledgeEditorPage(
          document: document,
        ),
      ),
    );
  }

  Future<void> _deleteDocument(
      DocumentSnapshot<Map<String, dynamic>> document,
      ) async {
    final title = document.data()?['title']?.toString() ??
        document.data()?['question']?.toString() ??
        'هذا السؤال';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('حذف السؤال'),
          content: Text(
            'هل أنت متأكد من حذف "$title"؟\n\n'
                'سيتم حذف السؤال من قاعدة المعرفة.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('حذف'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      await _firestore
          .collection('knowledge_base')
          .doc(document.id)
          .delete();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم حذف السؤال بنجاح'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل الحذف: $e'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة قاعدة المعرفة'),
        actions: [
          IconButton(
            tooltip: 'إضافة سؤال',
            onPressed: () => _openEditor(),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add),
        label: const Text('إضافة سؤال'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'ابحث في الأسئلة...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                  icon: const Icon(Icons.clear),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _firestore
                  .collection('knowledge_base')
                  .orderBy('updatedAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'حدث خطأ أثناء تحميل قاعدة المعرفة:\n${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                final query =
                _normalize(_searchController.text);

                final docs = snapshot.data?.docs.where((doc) {
                  if (query.isEmpty) return true;

                  final data = doc.data();

                  final text = [
                    data['question'],
                    data['title'],
                    data['answer'],
                    data['description'],
                    data['category'],
                    data['main_keyword'],
                    if (data['keywords'] is List)
                      ...(data['keywords'] as List),
                  ].join(' ');

                  return _normalize(text).contains(query);
                }).toList() ??
                    [];

                if (docs.isEmpty) {
                  return const Center(
                    child: Text(
                      'لا توجد نتائج.',
                      style: TextStyle(fontSize: 16),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    100,
                  ),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) =>
                  const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data();

                    final question =
                        data['question']?.toString().trim() ??
                            data['title']?.toString().trim() ??
                            'بدون سؤال';

                    final answer =
                        data['answer']?.toString().trim() ?? '';

                    final category =
                        data['category']?.toString() ?? 'عام';

                    final childrenCount =
                    data['children_ids'] is List
                        ? (data['children_ids'] as List).length
                        : 0;

                    final relatedCount =
                    data['related_ids'] is List
                        ? (data['related_ids'] as List).length
                        : 0;

                    final mediaCount =
                    data['media'] is List
                        ? (data['media'] as List).length
                        : 0;

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    question,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 17,
                                    ),
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      _openEditor(
                                        document: doc,
                                      );
                                    } else if (value == 'delete') {
                                      _deleteDocument(doc);
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Text('تعديل'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('حذف'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              answer.isEmpty
                                  ? 'لا توجد إجابة'
                                  : answer,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _InfoChip(
                                  icon: Icons.category_outlined,
                                  text: category,
                                ),
                                _InfoChip(
                                  icon: Icons.account_tree_outlined,
                                  text: '$childrenCount فرعي',
                                ),
                                _InfoChip(
                                  icon: Icons.link,
                                  text: '$relatedCount مرتبط',
                                ),
                                _InfoChip(
                                  icon: Icons.perm_media_outlined,
                                  text: '$mediaCount Media',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll(RegExp(r'[إأآا]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoChip({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(
        icon,
        size: 16,
      ),
      label: Text(text),
      visualDensity: VisualDensity.compact,
    );
  }
}

// ============================================================================
// EDITOR
// ============================================================================

class KnowledgeEditorPage extends StatefulWidget {
  final DocumentSnapshot<Map<String, dynamic>>? document;

  const KnowledgeEditorPage({
    super.key,
    this.document,
  });

  @override
  State<KnowledgeEditorPage> createState() =>
      _KnowledgeEditorPageState();
}

class _KnowledgeEditorPageState
    extends State<KnowledgeEditorPage> {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _questionController;
  late final TextEditingController _titleController;
  late final TextEditingController _answerController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _categoryController;
  late final TextEditingController _keywordController;
  late final TextEditingController _stageController;

  final List<String> _keywords = [];
  final List<String> _intents = [];

  final List<Map<String, dynamic>> _children = [];
  final List<Map<String, dynamic>> _media = [];

  List<String> _relatedIds = [];

  bool _saving = false;

  static const List<String> _intentOptions = [
    'general',
    'definition',
    'types',
    'how_to',
    'steps',
    'rules',
    'specifications',
    'errors',
    'training',
    'comparison',
  ];

  bool get _isEditing => widget.document != null;

  @override
  void initState() {
    super.initState();

    final data = widget.document?.data() ?? {};

    _questionController = TextEditingController(
      text: data['question']?.toString() ?? '',
    );

    _titleController = TextEditingController(
      text: data['title']?.toString() ?? '',
    );

    _answerController = TextEditingController(
      text: data['answer']?.toString() ?? '',
    );

    _descriptionController = TextEditingController(
      text: data['description']?.toString() ?? '',
    );

    _categoryController = TextEditingController(
      text: data['category']?.toString() ?? 'عام',
    );

    _keywordController = TextEditingController();

    _stageController = TextEditingController(
      text: data['stage_id']?.toString() ?? '',
    );

    if (data['keywords'] is List) {
      _keywords.addAll(
        (data['keywords'] as List)
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty),
      );
    }

    if (data['intents'] is List) {
      _intents.addAll(
        (data['intents'] as List)
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty),
      );
    }

    if (data['related_ids'] is List) {
      _relatedIds = List<String>.from(
        (data['related_ids'] as List)
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty),
      );
    }

    if (data['children'] is List) {
      for (final raw in data['children'] as List) {
        if (raw is Map) {
          _children.add(
            Map<String, dynamic>.from(raw),
          );
        }
      }
    }

    if (data['media'] is List) {
      for (final raw in data['media'] as List) {
        if (raw is Map) {
          _media.add(
            Map<String, dynamic>.from(raw),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _questionController.dispose();
    _titleController.dispose();
    _answerController.dispose();
    _descriptionController.dispose();
    _categoryController.dispose();
    _keywordController.dispose();
    _stageController.dispose();
    super.dispose();
  }

  void _addKeyword() {
    final value = _keywordController.text.trim();

    if (value.isEmpty) return;

    if (!_keywords.contains(value)) {
      setState(() {
        _keywords.add(value);
        _keywordController.clear();
      });
    }
  }

  Future<void> _addChild() async {
    final result =
    await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _ChildDialog(),
    );

    if (result == null) return;

    setState(() {
      _children.add(result);
    });
  }

  Future<void> _addMedia() async {
    final result =
    await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _MediaDialog(),
    );

    if (result == null) return;

    setState(() {
      _media.add(result);
    });
  }

  Future<void> _selectRelated() async {
    final snapshot = await _firestore
        .collection('knowledge_base')
        .limit(300)
        .get();

    if (!mounted) return;

    final selected = await showDialog<List<String>>(
      context: context,
      builder: (_) => _RelatedQuestionsDialog(
        documents: snapshot.docs,
        selectedIds: _relatedIds,
        currentId: widget.document?.id,
      ),
    );

    if (selected == null) return;

    setState(() {
      _relatedIds = selected;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _saving = true;
    });

    try {
      final question =
      _questionController.text.trim();

      final title =
      _titleController.text.trim().isEmpty
          ? question
          : _titleController.text.trim();

      final category =
      _categoryController.text.trim().isEmpty
          ? 'عام'
          : _categoryController.text.trim();

      final stageId =
      _stageController.text.trim();

      final mainKeyword =
      _keywords.isNotEmpty
          ? _keywords.first
          : _extractFirstKeyword(question);

      final mediaPaths = <String>[];

      for (final media in _media) {
        final url =
            media['url']?.toString().trim() ?? '';

        if (url.isNotEmpty &&
            !mediaPaths.contains(url)) {
          mediaPaths.add(url);
        }
      }

      final parentId =
          widget.document?.id ?? '';

      final childrenIds = <String>[];

      final docRef = _isEditing
          ? _firestore
          .collection('knowledge_base')
          .doc(widget.document!.id)
          : _firestore
          .collection('knowledge_base')
          .doc();

      // Generate child IDs first.
      final normalizedChildren =
      <Map<String, dynamic>>[];

      for (final child in _children) {
        final childId =
        child['id']?.toString().trim().isNotEmpty == true
            ? child['id'].toString()
            : _firestore
            .collection('knowledge_base')
            .doc()
            .id;

        childrenIds.add(childId);

        normalizedChildren.add({
          ...child,
          'id': childId,
          'parent_id': docRef.id,
        });
      }

      final document = <String, dynamic>{
        'id': docRef.id,
        'type': 'knowledge',
        'title': title,
        'question': question,
        'answer': _answerController.text.trim(),
        'description':
        _descriptionController.text.trim(),
        'category': category,
        'main_keyword': mainKeyword,
        'keywords': _keywords,
        'intents': _intents,
        'parent_id': '',
        'stage_id': stageId,
        'related_ids': _relatedIds,
        'children_ids': childrenIds,
        'children': normalizedChildren,
        'media': _media,
        'has_media':
        mediaPaths.isNotEmpty ||
            _media.isNotEmpty,
        'media_type':
        _media.isEmpty
            ? 'text'
            : _media.first['type']?.toString() ??
            'text',
        'media_url':
        _firstMediaOfType('video'),
        'media_urls':
        _media
            .where(
              (m) =>
          m['type']?.toString() ==
              'video',
        )
            .map(
              (m) =>
          m['url']?.toString() ?? '',
        )
            .where((e) => e.isNotEmpty)
            .toList(),
        'images':
        _media
            .where(
              (m) =>
          m['type']?.toString() ==
              'image',
        )
            .map(
              (m) =>
          m['url']?.toString() ?? '',
        )
            .where((e) => e.isNotEmpty)
            .toList(),
        'file_url':
        _firstMediaOfType('pdf'),
        'all_media_paths': mediaPaths,
        'schema_version': '2.0',
        'source': 'admin',
        'isAiGenerated': false,
        'updatedAt':
        FieldValue.serverTimestamp(),
        if (!_isEditing)
          'createdAt':
          FieldValue.serverTimestamp(),
      };

      final batch =
      _firestore.batch();

      batch.set(
        docRef,
        document,
        SetOptions(merge: true),
      );

      // Save children as independent documents.
      for (final child in normalizedChildren) {
        final childRef = _firestore
            .collection('knowledge_base')
            .doc(child['id'].toString());

        final childMedia =
        child['media'] is List
            ? List<Map<String, dynamic>>.from(
          (child['media'] as List)
              .whereType<Map>()
              .map(
                (e) =>
            Map<String, dynamic>.from(e),
          ),
        )
            : <Map<String, dynamic>>[];

        final childData = <String, dynamic>{
          'id': child['id'],
          'type': 'knowledge',
          'title':
          child['title']?.toString() ??
              child['question']?.toString() ??
              '',
          'question':
          child['question']?.toString() ?? '',
          'answer':
          child['answer']?.toString() ?? '',
          'description':
          child['description']?.toString() ?? '',
          'category': category,
          'main_keyword':
          child['main_keyword']?.toString() ??
              '',
          'keywords':
          child['keywords'] is List
              ? List<String>.from(
            (child['keywords'] as List)
                .map((e) => e.toString()),
          )
              : <String>[],
          'intents':
          child['intents'] is List
              ? List<String>.from(
            (child['intents'] as List)
                .map((e) => e.toString()),
          )
              : <String>[],
          'parent_id': docRef.id,
          'stage_id': stageId,
          'related_ids':
          child['related_ids'] is List
              ? List<String>.from(
            (child['related_ids'] as List)
                .map((e) => e.toString()),
          )
              : <String>[],
          'children_ids':
          child['children_ids'] is List
              ? List<String>.from(
            (child['children_ids'] as List)
                .map((e) => e.toString()),
          )
              : <String>[],
          'children':
          child['children'] is List
              ? child['children']
              : <Map<String, dynamic>>[],
          'media': childMedia,
          'has_media': childMedia.isNotEmpty,
          'schema_version': '2.0',
          'source': 'admin',
          'isAiGenerated': false,
          'createdAt':
          FieldValue.serverTimestamp(),
          'updatedAt':
          FieldValue.serverTimestamp(),
        };

        batch.set(
          childRef,
          childData,
          SetOptions(merge: true),
        );
      }

      await batch.commit();

      // Update parent links of selected related questions
      // only through their existing related_ids.
      for (final relatedId in _relatedIds) {
        if (relatedId == docRef.id) continue;

        final relatedRef = _firestore
            .collection('knowledge_base')
            .doc(relatedId);

        await _firestore.runTransaction(
              (transaction) async {
            final snapshot =
            await transaction.get(relatedRef);

            if (!snapshot.exists) return;

            final data = snapshot.data() ?? {};

            final existing =
            data['related_ids'] is List
                ? List<String>.from(
              (data['related_ids'] as List)
                  .map((e) => e.toString()),
            )
                : <String>[];

            if (!existing.contains(docRef.id)) {
              existing.add(docRef.id);
            }

            transaction.update(
              relatedRef,
              {
                'related_ids': existing,
                'updatedAt':
                FieldValue.serverTimestamp(),
              },
            );
          },
        );
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'تم تعديل السؤال بنجاح'
                : 'تمت إضافة السؤال بنجاح',
          ),
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('حدث خطأ أثناء الحفظ: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  String _firstMediaOfType(String type) {
    for (final item in _media) {
      if (item['type']?.toString() == type) {
        final url =
            item['url']?.toString().trim() ?? '';

        if (url.isNotEmpty) return url;
      }
    }

    return '';
  }

  String _extractFirstKeyword(String question) {
    final words = question
        .split(RegExp(r'\s+'))
        .map((e) => e.trim())
        .where((e) => e.length > 2)
        .toList();

    return words.isEmpty ? '' : words.first;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isEditing
              ? 'تعديل السؤال'
              : 'إضافة سؤال جديد',
        ),
        actions: [
          IconButton(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _sectionTitle(
              'المعلومة الأساسية',
              Icons.menu_book_outlined,
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _questionController,
              maxLines: 2,
              decoration: _inputDecoration(
                'السؤال *',
                'مثال: ما هي أنواع القبضات؟',
              ),
              validator: (value) {
                if (value == null ||
                    value.trim().isEmpty) {
                  return 'اكتب السؤال';
                }
                return null;
              },
            ),

            const SizedBox(height: 12),

            TextFormField(
              controller: _titleController,
              decoration: _inputDecoration(
                'العنوان',
                'عنوان مختصر للنتيجة',
              ),
            ),

            const SizedBox(height: 12),

            TextFormField(
              controller: _answerController,
              minLines: 5,
              maxLines: 12,
              decoration: _inputDecoration(
                'الإجابة *',
                'اكتب الإجابة الأساسية هنا...',
              ),
              validator: (value) {
                if (value == null ||
                    value.trim().isEmpty) {
                  return 'اكتب الإجابة';
                }
                return null;
              },
            ),

            const SizedBox(height: 12),

            TextFormField(
              controller: _descriptionController,
              minLines: 2,
              maxLines: 6,
              decoration: _inputDecoration(
                'شرح إضافي',
                'شرح مختصر يساعد البحث والـmedia...',
              ),
            ),

            const SizedBox(height: 22),
            _sectionTitle(
              'التصنيف والبحث',
              Icons.manage_search,
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _categoryController,
              decoration: _inputDecoration(
                'التصنيف',
                'مثال: رمي الرمح',
              ),
            ),

            const SizedBox(height: 12),

            TextFormField(
              controller: _stageController,
              decoration: _inputDecoration(
                'Stage ID',
                'اختياري',
              ),
            ),

            const SizedBox(height: 16),

            const Text(
              'الكلمات المفتاحية',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _keywordController,
                    onSubmitted: (_) => _addKeyword(),
                    decoration: const InputDecoration(
                      hintText: 'اكتب keyword ثم أضف',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _addKeyword,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),

            const SizedBox(height: 8),

            if (_keywords.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final keyword in _keywords)
                    InputChip(
                      label: Text(keyword),
                      onDeleted: () {
                        setState(() {
                          _keywords.remove(keyword);
                        });
                      },
                    ),
                ],
              ),

            const SizedBox(height: 18),

            const Text(
              'نوع السؤال (Intent)',
              style: TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final intent in _intentOptions)
                  FilterChip(
                    label: Text(_intentArabic(intent)),
                    selected:
                    _intents.contains(intent),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          if (!_intents.contains(intent)) {
                            _intents.add(intent);
                          }
                        } else {
                          _intents.remove(intent);
                        }
                      });
                    },
                  ),
              ],
            ),

            const SizedBox(height: 22),
            _sectionTitle(
              'الأسئلة الفرعية',
              Icons.account_tree_outlined,
            ),
            const SizedBox(height: 8),

            if (_children.isEmpty)
              const Text(
                'لا توجد أسئلة فرعية.',
                style: TextStyle(color: Colors.grey),
              ),

            for (int index = 0;
            index < _children.length;
            index++)
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    child: Text('${index + 1}'),
                  ),
                  title: Text(
                    _children[index]['question']
                        ?.toString() ??
                        'بدون سؤال',
                  ),
                  subtitle: Text(
                    _children[index]['answer']
                        ?.toString() ??
                        '',
                    maxLines: 2,
                    overflow:
                    TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    onPressed: () {
                      setState(() {
                        _children.removeAt(index);
                      });
                    },
                    icon: const Icon(
                      Icons.delete_outline,
                    ),
                  ),
                ),
              ),

            OutlinedButton.icon(
              onPressed: _addChild,
              icon: const Icon(Icons.add),
              label: const Text(
                'إضافة سؤال فرعي',
              ),
            ),

            const SizedBox(height: 22),
            _sectionTitle(
              'الأسئلة المرتبطة',
              Icons.link,
            ),
            const SizedBox(height: 8),

            Text(
              _relatedIds.isEmpty
                  ? 'لا توجد نتائج مرتبطة محددة.'
                  : '${_relatedIds.length} سؤال مرتبط',
              style: const TextStyle(
                color: Colors.grey,
              ),
            ),

            const SizedBox(height: 8),

            OutlinedButton.icon(
              onPressed: _selectRelated,
              icon: const Icon(Icons.link),
              label: const Text(
                'اختيار الأسئلة المرتبطة',
              ),
            ),

            const SizedBox(height: 22),
            _sectionTitle(
              'الصور والفيديو والملفات',
              Icons.perm_media_outlined,
            ),
            const SizedBox(height: 8),

            if (_media.isEmpty)
              const Text(
                'لا توجد Media.',
                style: TextStyle(color: Colors.grey),
              ),

            for (int index = 0;
            index < _media.length;
            index++)
              Card(
                child: ListTile(
                  leading: Icon(
                    _media[index]['type']
                        ?.toString() ==
                        'video'
                        ? Icons.video_library
                        : _media[index]['type']
                        ?.toString() ==
                        'image'
                        ? Icons.image
                        : Icons.picture_as_pdf,
                  ),
                  title: Text(
                    _media[index]['title']
                        ?.toString() ??
                        'Media',
                  ),
                  subtitle: Text(
                    _media[index]['description']
                        ?.toString() ??
                        _media[index]['url']
                            ?.toString() ??
                        '',
                    maxLines: 2,
                    overflow:
                    TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    onPressed: () {
                      setState(() {
                        _media.removeAt(index);
                      });
                    },
                    icon: const Icon(
                      Icons.delete_outline,
                    ),
                  ),
                ),
              ),

            OutlinedButton.icon(
              onPressed: _addMedia,
              icon: const Icon(Icons.add_photo_alternate),
              label: const Text(
                'إضافة Media',
              ),
            ),

            const SizedBox(height: 32),

            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                  width: 20,
                  height: 20,
                  child:
                  CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
                    : const Icon(Icons.save),
                label: Text(
                  _saving
                      ? 'جاري الحفظ...'
                      : _isEditing
                      ? 'حفظ التعديلات'
                      : 'إضافة إلى قاعدة المعرفة',
                ),
              ),
            ),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(
      String title,
      IconData icon,
      ) {
    return Row(
      children: [
        Icon(icon),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(
      String label,
      String hint,
      ) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }

  String _intentArabic(String intent) {
    switch (intent) {
      case 'definition':
        return 'تعريف';
      case 'types':
        return 'أنواع';
      case 'how_to':
        return 'كيفية التنفيذ';
      case 'steps':
        return 'خطوات';
      case 'rules':
        return 'قوانين';
      case 'specifications':
        return 'مواصفات';
      case 'errors':
        return 'أخطاء';
      case 'training':
        return 'تدريب';
      case 'comparison':
        return 'مقارنة';
      default:
        return 'عام';
    }
  }
}

// ============================================================================
// CHILD DIALOG
// ============================================================================

class _ChildDialog extends StatefulWidget {
  const _ChildDialog();

  @override
  State<_ChildDialog> createState() =>
      _ChildDialogState();
}

class _ChildDialogState
    extends State<_ChildDialog> {
  final _formKey = GlobalKey<FormState>();

  final _questionController =
  TextEditingController();

  final _answerController =
  TextEditingController();

  final _descriptionController =
  TextEditingController();

  @override
  void dispose() {
    _questionController.dispose();
    _answerController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('إضافة سؤال فرعي'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _questionController,
                decoration: const InputDecoration(
                  labelText: 'السؤال *',
                ),
                validator: (value) =>
                value == null ||
                    value.trim().isEmpty
                    ? 'اكتب السؤال'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _answerController,
                minLines: 3,
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'الإجابة *',
                ),
                validator: (value) =>
                value == null ||
                    value.trim().isEmpty
                    ? 'اكتب الإجابة'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller:
                _descriptionController,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'شرح إضافي',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!
                .validate()) {
              return;
            }

            Navigator.pop(
              context,
              {
                'question':
                _questionController.text
                    .trim(),
                'title':
                _questionController.text
                    .trim(),
                'answer':
                _answerController.text
                    .trim(),
                'description':
                _descriptionController.text
                    .trim(),
                'keywords': <String>[],
                'intents': <String>[],
                'related_ids': <String>[],
                'children_ids': <String>[],
                'media': <Map<String, dynamic>>[],
              },
            );
          },
          child: const Text('إضافة'),
        ),
      ],
    );
  }
}

// ============================================================================
// MEDIA DIALOG
// ============================================================================

class _MediaDialog extends StatefulWidget {
  const _MediaDialog();

  @override
  State<_MediaDialog> createState() =>
      _MediaDialogState();
}

class _MediaDialogState
    extends State<_MediaDialog> {
  final _formKey = GlobalKey<FormState>();

  final _urlController = TextEditingController();
  final _titleController = TextEditingController();
  final _descriptionController =
  TextEditingController();

  String _type = 'image';

  @override
  void dispose() {
    _urlController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('إضافة Media'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: _type,
                decoration:
                const InputDecoration(
                  labelText: 'النوع',
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'image',
                    child: Text('صورة'),
                  ),
                  DropdownMenuItem(
                    value: 'video',
                    child: Text('فيديو'),
                  ),
                  DropdownMenuItem(
                    value: 'pdf',
                    child: Text('PDF / ملف'),
                  ),
                ],
                onChanged: (value) {
                  if (value == null) return;

                  setState(() {
                    _type = value;
                  });
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _urlController,
                decoration:
                const InputDecoration(
                  labelText: 'URL / Firebase Storage URL *',
                ),
                validator: (value) {
                  if (value == null ||
                      value.trim().isEmpty) {
                    return 'أدخل رابط الملف';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleController,
                decoration:
                const InputDecoration(
                  labelText: 'عنوان Media',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller:
                _descriptionController,
                minLines: 2,
                maxLines: 5,
                decoration:
                const InputDecoration(
                  labelText: 'شرح الصورة / الفيديو',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!
                .validate()) {
              return;
            }

            Navigator.pop(
              context,
              {
                'type': _type,
                'url':
                _urlController.text.trim(),
                'title':
                _titleController.text.trim(),
                'description':
                _descriptionController.text
                    .trim(),
              },
            );
          },
          child: const Text('إضافة'),
        ),
      ],
    );
  }
}

// ============================================================================
// RELATED QUESTIONS
// ============================================================================

class _RelatedQuestionsDialog
    extends StatefulWidget {
  final List<
      QueryDocumentSnapshot<
          Map<String, dynamic>>> documents;

  final List<String> selectedIds;
  final String? currentId;

  const _RelatedQuestionsDialog({
    required this.documents,
    required this.selectedIds,
    required this.currentId,
  });

  @override
  State<_RelatedQuestionsDialog> createState() =>
      _RelatedQuestionsDialogState();
}

class _RelatedQuestionsDialogState
    extends State<_RelatedQuestionsDialog> {
  late Set<String> _selected;

  String _search = '';

  @override
  void initState() {
    super.initState();
    _selected =
        widget.selectedIds.toSet();
  }

  @override
  Widget build(BuildContext context) {
    final documents =
    widget.documents.where((doc) {
      if (widget.currentId != null &&
          doc.id == widget.currentId) {
        return false;
      }

      if (_search.trim().isEmpty) {
        return true;
      }

      final data = doc.data();

      final text = [
        data['question'],
        data['title'],
        data['category'],
      ].join(' ').toLowerCase();

      return text.contains(
        _search.toLowerCase().trim(),
      );
    }).toList();

    return AlertDialog(
      title: const Text(
        'اختيار الأسئلة المرتبطة',
      ),
      content: SizedBox(
        width: 600,
        height: 500,
        child: Column(
          children: [
            TextField(
              onChanged: (value) {
                setState(() {
                  _search = value;
                });
              },
              decoration:
              const InputDecoration(
                prefixIcon:
                Icon(Icons.search),
                hintText:
                'ابحث عن سؤال...',
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: documents.isEmpty
                  ? const Center(
                child:
                Text('لا توجد نتائج'),
              )
                  : ListView.builder(
                itemCount:
                documents.length,
                itemBuilder:
                    (context, index) {
                  final doc =
                  documents[index];

                  final data =
                  doc.data();

                  final title =
                      data['question']
                          ?.toString() ??
                          data['title']
                              ?.toString() ??
                          'بدون عنوان';

                  return CheckboxListTile(
                    value: _selected
                        .contains(doc.id),
                    title: Text(
                      title,
                    ),
                    subtitle: Text(
                      data['category']
                          ?.toString() ??
                          '',
                    ),
                    onChanged:
                        (selected) {
                      setState(() {
                        if (selected ==
                            true) {
                          _selected.add(
                            doc.id,
                          );
                        } else {
                          _selected
                              .remove(
                            doc.id,
                          );
                        }
                      });
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(
                context,
                _selected.toList(),
              ),
          child: Text(
            'حفظ (${_selected.length})',
          ),
        ),
      ],
    );
  }
}
