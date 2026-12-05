import 'package:flutter/material.dart';

class QuizResultScreen extends StatelessWidget {
  final List<Map<String, dynamic>> results;
  final int totalScore;
  final int maxScore;

  const QuizResultScreen({
    Key? key,
    required this.results,
    required this.totalScore,
    required this.maxScore,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final percentage = ((totalScore / maxScore) * 100).round();

    return Scaffold(
      appBar: AppBar(
        title: const Text('نتيجة الاختبار'),
        automaticallyImplyLeading: false, // لمنع العودة للخلف بالخطأ
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // بطاقة النتيجة الإجمالية
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              color: percentage >= 50 ? Colors.green[50] : Colors.red[50],
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    Icon(
                      percentage >= 50 ? Icons.emoji_events : Icons.sentiment_dissatisfied,
                      size: 60,
                      color: percentage >= 50 ? Colors.green[700] : Colors.red[700],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'درجتك النهائية: $totalScore / $maxScore',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'النسبة المئوية: $percentage%',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: percentage >= 50 ? Colors.green[800] : Colors.red[800],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'تفاصيل الإجابات والتقييم:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            // قائمة الأسئلة والتقييمات
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: results.length,
              itemBuilder: (context, index) {
                final item = results[index];
                final score = item['score'] as int;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'س${index + 1}: ${item['question']}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: score >= 5 ? Colors.green[100] : Colors.red[100],
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '$score / 10',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: score >= 5 ? Colors.green[900] : Colors.red[900],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(),
                        Text(
                          'إجابتك: ${item['studentAnswer']}',
                          style: const TextStyle(color: Colors.black),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'الإجابة النموذجية: ${item['modelAnswer']}',
                          style: TextStyle(color: Colors.green, fontSize: 13),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(8),
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '💡 ملاحظات الكابتن: ${item['feedback']}',
                            style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context); // العودة للشاشة الرئيسية
              },
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.all(14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('العودة للرئيسية', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}