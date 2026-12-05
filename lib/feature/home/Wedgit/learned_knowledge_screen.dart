import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class LearnedKnowledgeScreen extends StatelessWidget {
  const LearnedKnowledgeScreen({Key? key}) : super(key: key);

  // ============================================================
  // Helpers
  // ============================================================

  String _formatDate(dynamic value) {
    if (value is Timestamp) {
      final date = value.toDate();
      return '${date.day}/${date.month}/${date.year} '
          '${date.hour.toString().padLeft(2, '0')}:'
          '${date.minute.toString().padLeft(2, '0')}';
    }

    return 'تاريخ غير معروف';
  }

  String _sourceTypeText(String value) {
    switch (value) {
      case 'quiz_with_student_answer':
        return 'سؤال من اختبار + إجابة طالب ناجحة';
      case 'quiz_model_answer':
        return 'سؤال من اختبار';
      default:
        return 'تم اكتسابه من الاختبارات';
    }
  }

  // ============================================================
  // حذف إجابة طالب معينة من answer_variants
  // ============================================================

  Future<void> _deleteVariant({
    required BuildContext context,
    required DocumentSnapshot document,
    required int variantIndex,
  }) async {
    try {
      final data =
          document.data() as Map<String, dynamic>? ?? {};

      final variants = data['answer_variants'] is List
          ? List<dynamic>.from(data['answer_variants'])
          : <dynamic>[];

      if (variantIndex < 0 ||
          variantIndex >= variants.length) {
        return;
      }

      variants.removeAt(variantIndex);

      await document.reference.update({
        'answer_variants': variants,
        'answer_variants_count': variants.length,
        'has_answer_variants': variants.isNotEmpty,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم حذف إجابة الطالب بنجاح'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('حدث خطأ أثناء الحذف: $e'),
          ),
        );
      }
    }
  }

  // ============================================================
  // حذف سؤال Quiz بالكامل
  // ============================================================

  Future<void> _deleteKnowledgeDocument({
    required BuildContext context,
    required DocumentSnapshot document,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('حذف السؤال'),
          content: const Text(
            'هل أنت متأكد من حذف هذا السؤال وكل إجابات الطلاب المرتبطة به؟',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('حذف'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      await document.reference.delete();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم حذف السؤال من قاعدة المعرفة'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('حدث خطأ أثناء حذف السؤال: $e'),
          ),
        );
      }
    }
  }

  // ============================================================
  // Card للإحصائيات
  // ============================================================

  Widget _statCard({
    required IconData icon,
    required String title,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor:
              color.withOpacity(0.10),
              child: Icon(
                icon,
                color: color,
                size: 21,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10,
                color: Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // عرض إجابات الطلاب
  // ============================================================

  Widget _buildVariants({
    required BuildContext context,
    required DocumentSnapshot document,
    required List<dynamic> variants,
    required Color themeColor,
  }) {
    if (variants.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Text(
          'لا توجد إجابات طلاب ناجحة لهذا السؤال.',
          style: TextStyle(
            color: Colors.grey,
            fontSize: 12,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.school_outlined,
              color: themeColor,
              size: 19,
            ),
            const SizedBox(width: 6),
            Text(
              'إجابات الطلاب الناجحة (${variants.length})',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: themeColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...List.generate(
          variants.length,
              (index) {
            final variant = variants[index];

            if (variant is! Map) {
              return const SizedBox.shrink();
            }

            final text =
                variant['text']?.toString() ?? '';

            final percentage =
                (variant['match_percentage'] as num?)
                    ?.toInt() ??
                    (((variant['match_ratio'] as num?)
                        ?.toDouble() ??
                        0) *
                        100)
                        .round();

            final score =
                (variant['score'] as num?)
                    ?.toInt() ??
                    0;

            return Container(
              width: double.infinity,
              margin:
              const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius:
                BorderRadius.circular(9),
                border: Border.all(
                  color: Colors.green.shade100,
                ),
              ),
              child: Row(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 15,
                    backgroundColor:
                    Colors.green.shade100,
                    child: Icon(
                      Icons.check,
                      size: 16,
                      color: Colors.green.shade700,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        SelectableText(
                          text.isEmpty
                              ? 'إجابة غير معروفة'
                              : text,
                          style:
                          const TextStyle(
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Wrap(
                          spacing: 8,
                          runSpacing: 5,
                          children: [
                            _badge(
                              'مطابقة $percentage%',
                              Colors.green,
                            ),
                            _badge(
                              'الدرجة $score/10',
                              themeColor,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'حذف الإجابة',
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                      size: 20,
                    ),
                    onPressed: () =>
                        _deleteVariant(
                          context: context,
                          document: document,
                          variantIndex: index,
                        ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _badge(
      String text,
      Color color,
      ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius:
        BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  // ============================================================
  // Question item
  // ============================================================

  Widget _buildQuestionItem({
    required BuildContext context,
    required DocumentSnapshot document,
    required Color themeColor,
  }) {
    final data =
        document.data() as Map<String, dynamic>? ??
            {};

    final String question =
        data['question']?.toString() ??
            data['title']?.toString() ??
            'سؤال غير معروف';

    final String answer =
        data['answer']?.toString() ??
            data['description']?.toString() ??
            'لا توجد إجابة نموذجية مسجلة';

    final String category =
        data['category']?.toString() ??
            'quiz';

    final String sourceType =
        data['source_type']?.toString() ?? '';

    final String savedReason =
        data['saved_reason']?.toString() ?? '';

    final int variantsCount =
        (data['answer_variants_count'] as num?)
            ?.toInt() ??
            (data['answer_variants'] is List
                ? (data['answer_variants'] as List)
                .length
                : 0);

    final List<dynamic> variants =
    data['answer_variants'] is List
        ? List<dynamic>.from(
      data['answer_variants'],
    )
        : <dynamic>[];

    final int matchPercentage =
        (data['match_percentage'] as num?)
            ?.toInt() ??
            0;

    final Timestamp? createdAt =
    data['createdAt'] is Timestamp
        ? data['createdAt'] as Timestamp
        : null;

    return Container(
      margin:
      const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius:
        BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 7,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ExpansionTile(
        tilePadding:
        const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 5,
        ),
        childrenPadding:
        const EdgeInsets.fromLTRB(
          14,
          0,
          14,
          14,
        ),
        leading: CircleAvatar(
          backgroundColor:
          themeColor.withOpacity(0.10),
          child: Icon(
            Icons.psychology_outlined,
            color: themeColor,
            size: 21,
          ),
        ),
        title: Text(
          question,
          textDirection:
          TextDirection.rtl,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        subtitle: Padding(
          padding:
          const EdgeInsets.only(top: 6),
          child: Wrap(
            spacing: 6,
            runSpacing: 5,
            children: [
              _badge(
                'Quiz',
                themeColor,
              ),
              if (variantsCount > 0)
                _badge(
                  '$variantsCount إجابة طالب',
                  Colors.green,
                ),
              if (matchPercentage > 0)
                _badge(
                  '$matchPercentage%',
                  Colors.orange,
                ),
            ],
          ),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'delete') {
              _deleteKnowledgeDocument(
                context: context,
                document: document,
              );
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                  ),
                  SizedBox(width: 8),
                  Text('حذف السؤال'),
                ],
              ),
            ),
          ],
        ),
        children: [
          // --------------------------------------------------------
          // Metadata
          // --------------------------------------------------------

          Container(
            width: double.infinity,
            padding:
            const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.indigo.shade50
                  .withOpacity(0.45),
              borderRadius:
              BorderRadius.circular(8),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 7,
              children: [
                Text(
                  'التصنيف: $category',
                  style:
                  const TextStyle(
                    fontSize: 11,
                    fontWeight:
                    FontWeight.bold,
                  ),
                ),
                Text(
                  _sourceTypeText(
                    sourceType,
                  ),
                  style:
                  const TextStyle(
                    fontSize: 11,
                  ),
                ),
                if (savedReason
                    .isNotEmpty)
                  Text(
                    savedReason ==
                        'passed_by_student'
                        ? 'تم اجتيازه بنسبة 70%+'
                        : 'الإجابة النموذجية محفوظة',
                    style:
                    const TextStyle(
                      fontSize: 11,
                    ),
                  ),
                if (createdAt != null)
                  Text(
                    'أُضيف: ${_formatDate(createdAt)}',
                    style:
                    const TextStyle(
                      fontSize: 11,
                      color: Colors.grey,
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // --------------------------------------------------------
          // Model Answer
          // --------------------------------------------------------

          Container(
            width: double.infinity,
            padding:
            const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius:
              BorderRadius.circular(8),
              border: Border.all(
                color:
                Colors.grey.shade200,
              ),
            ),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.verified_outlined,
                      color: themeColor,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'الإجابة النموذجية',
                      style: TextStyle(
                        fontWeight:
                        FontWeight.bold,
                        fontSize: 12,
                        color:
                        themeColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                SelectableText(
                  answer,
                  textDirection:
                  TextDirection.rtl,
                  style:
                  const TextStyle(
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // --------------------------------------------------------
          // Student Variants
          // --------------------------------------------------------

          _buildVariants(
            context: context,
            document: document,
            variants: variants,
            themeColor: themeColor,
          ),
        ],
      ),
    );
  }

  // ============================================================
  // Build
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final Color themeColor =
        Colors.indigo.shade700;

    return Scaffold(
      backgroundColor:
      Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'المعرفة المكتسبة من الاختبارات 🧠',
        ),
        backgroundColor: themeColor,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: StreamBuilder<
          QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('knowledge_base')
            .where(
          'source',
          isEqualTo: 'quiz',
        )
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child:
              CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding:
                const EdgeInsets.all(20),
                child: Text(
                  'حدث خطأ أثناء تحميل المعرفة المكتسبة:\n${snapshot.error}',
                  textAlign:
                  TextAlign.center,
                  style: const TextStyle(
                    color: Colors.red,
                  ),
                ),
              ),
            );
          }

          if (!snapshot.hasData ||
              snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Padding(
                padding:
                EdgeInsets.all(20),
                child: Text(
                  'لم يتم اكتساب أي أسئلة من الاختبارات حتى الآن.',
                  textAlign:
                  TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 14,
                  ),
                ),
              ),
            );
          }

          final knowledgeDocs =
              snapshot.data!.docs;

          int totalQuestions =
              knowledgeDocs.length;

          int questionsWithVariants = 0;
          int totalVariants = 0;

          for (final doc
          in knowledgeDocs) {
            final data = doc.data();

            final variants =
            data['answer_variants'];

            if (variants is List &&
                variants.isNotEmpty) {
              questionsWithVariants++;
              totalVariants +=
                  variants.length;
            }
          }

          return SingleChildScrollView(
            padding:
            const EdgeInsets.all(16),
            child: Column(
              children: [
                // ==================================================
                // Statistics
                // ==================================================

                Row(
                  children: [
                    _statCard(
                      icon: Icons.quiz_outlined,
                      title:
                      'أسئلة الاختبارات',
                      value:
                      '$totalQuestions',
                      color: themeColor,
                    ),
                    const SizedBox(width: 8),
                    _statCard(
                      icon:
                      Icons.school_outlined,
                      title:
                      'أسئلة لها إجابات طلاب',
                      value:
                      '$questionsWithVariants',
                      color:
                      Colors.green.shade700,
                    ),
                    const SizedBox(width: 8),
                    _statCard(
                      icon:
                      Icons.forum_outlined,
                      title:
                      'إجابات مكتسبة',
                      value:
                      '$totalVariants',
                      color:
                      Colors.orange.shade700,
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // ==================================================
                // Info
                // ==================================================

                Container(
                  width: double.infinity,
                  padding:
                  const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color:
                    Colors.indigo.shade50,
                    borderRadius:
                    BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.indigo.shade100,
                    ),
                  ),
                  child: const Row(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Colors.indigo,
                        size: 20,
                      ),
                      SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'هذه الصفحة تعرض الأسئلة التي وصلت إلى قاعدة المعرفة من نظام الاختبارات. الإجابة النموذجية هي المصدر الأساسي، بينما يتم حفظ إجابات الطلاب التي حققت 70% أو أكثر كإجابات بديلة.',
                          textDirection:
                          TextDirection.rtl,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color:
                            Colors.black87,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ==================================================
                // Questions
                // ==================================================

                ...knowledgeDocs.map(
                      (doc) => _buildQuestionItem(
                    context: context,
                    document: doc,
                    themeColor: themeColor,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
