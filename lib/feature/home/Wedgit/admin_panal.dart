import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'knowledge_base_admin_page.dart';
import 'learned_knowledge_screen.dart'; // قم باستيراد الشاشة الجديدة

class AdminPanal extends StatefulWidget {
  const AdminPanal({Key? key}) : super(key: key);

  @override
  State<AdminPanal> createState() => _AdminPanalState();
}

class _AdminPanalState extends State<AdminPanal> {
  final Color _themeColor = Colors.teal.shade700;

  String _formatDuration(int totalSeconds) {
    if (totalSeconds <= 0) return '0 دقيقة';
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    if (hours > 0) {
      return '$hours س و $minutes د';
    }
    return '$minutes دقيقة';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('لوحة تحكم الإدارة والتحليلات 📊'),
        backgroundColor: _themeColor,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // زر الانتقال لقاعدة معرفة AI الجانبية الخفيفة
            _buildKnowledgeBaseNavigationCard(context),

            const SizedBox(height: 20),
            _buildKnowledgeBaseNavigationCard2(context),
            const SizedBox(height: 20),

            // 1. الإحصائيات العامة والرسوم البيانية
            _buildOverallAnalyticsHeader(),

            const SizedBox(height: 24),

            // 2. قائمة الطلاب والنشاط الفردي
            const Text(
              'تفاصيل الطلاب والنشاط الفردي',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            const SizedBox(height: 12),
            _buildUsersAnalyticsList(),
          ],
        ),
      ),
    );
  }

  // كارت للانتقال لقسم المعرفة الذاتية
  Widget _buildKnowledgeBaseNavigationCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.indigo.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.indigo.shade100),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: Colors.indigo.shade700,
          child: const Icon(Icons.psychology_outlined, color: Colors.white),
        ),
        title: const Text(
          'سجل المعرفة والأسئلة المتعلمة للـ AI 🧠',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.indigo),
        ),
        subtitle: const Text(
          'اضغط هنا لفتح وتحليل جميع الأسئلة والإجابات الجديدة بشكل مستقل',
          style: TextStyle(fontSize: 11, color: Colors.black),
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.indigo),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const LearnedKnowledgeScreen()),
          );
        },
      ),
    );
  }


  Widget _buildKnowledgeBaseNavigationCard2(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.indigo.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.indigo.shade100),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: Colors.indigo.shade700,
          child: const Icon(Icons.psychology_outlined, color: Colors.white),
        ),
        title: const Text(
          'تغذية النظام',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.indigo),
        ),
        subtitle: const Text(
          'اضغط هنا لاضافة معلومات اضافية للنظام',
          style: TextStyle(fontSize: 11, color: Colors.black),
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.indigo),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) =>  KnowledgeBaseAdminPage()),
          );
        },
      ),
    );
  }

  // ==========================================
  // 1. الإحصائيات العامة والرسوم البيانية
  // ==========================================
  Widget _buildOverallAnalyticsHeader() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'student')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(20.0),
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: Center(child: Text('لا يوجد طلاب مسجلون بحقل (role = student)')),
            ),
          );
        }

        final studentsDocs = snapshot.data!.docs;
        int totalUsersCount = studentsDocs.length;

        return FutureBuilder<Map<String, dynamic>>(
          future: _calculateAdvancedMetrics(studentsDocs),
          builder: (context, metricsSnapshot) {
            final metrics = metricsSnapshot.data ?? {
              'totalTime': 0,
              'totalSessions': 0,
              'totalUserMsgs': 0,
              'totalGeminiMsgs': 0,
              'webCount': 0,
              'mobileCount': 0,
              'topStudents': <Map<String, dynamic>>[],
            };

            int aggregateTime = metrics['totalTime'];
            int aggregateSessions = metrics['totalSessions'];
            int totalUserMsgs = metrics['totalUserMsgs'];
            int totalGeminiMsgs = metrics['totalGeminiMsgs'];
            int webCount = metrics['webCount'];
            int mobileCount = metrics['mobileCount'];
            List<Map<String, dynamic>> topStudents = List.from(metrics['topStudents']);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _buildStatCard(
                        title: 'إجمالي الطلاب',
                        value: '$totalUsersCount',
                        icon: Icons.people_alt_outlined,
                        color: Colors.blue.shade700,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildStatCard(
                        title: 'إجمالي الجلسات',
                        value: '$aggregateSessions',
                        icon: Icons.forum_outlined,
                        color: Colors.amber.shade800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildStatCard(
                        title: 'إجمالي وقت التعلم',
                        value: _formatDuration(aggregateTime),
                        icon: Icons.timer_outlined,
                        color: Colors.teal.shade700,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildStatCard(
                        title: 'أسئلة الطلاب',
                        value: '$totalUserMsgs',
                        icon: Icons.question_answer_outlined,
                        color: Colors.purple.shade700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'مؤشرات وقرارات تحليليّة 📈',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildAnalyticBox(
                        title: 'الاعتماد على الذكاء الاصطناعي',
                        child: _buildAiRatioChart(totalUserMsgs, totalGeminiMsgs),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildAnalyticBox(
                        title: 'توزيع أجهزة الطلاب',
                        child: _buildPlatformChart(webCount, mobileCount),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (topStudents.isNotEmpty)
                  _buildAnalyticBox(
                    title: 'أعلى الطلاب استخداماً للتطبيق (بالدقائق)',
                    child: _buildTopStudentsBarChart(topStudents),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  // ==========================================
  // 2. الرسوم البيانية والحسابات المتقدمة
  // ==========================================
  Future<Map<String, dynamic>> _calculateAdvancedMetrics(List<QueryDocumentSnapshot> studentsDocs) async {
    int totalTime = 0;
    int totalSessions = 0;
    int totalUserMsgs = 0;
    int totalGeminiMsgs = 0;
    int webCount = 0;
    int mobileCount = 0;

    List<Map<String, dynamic>> studentUsageList = [];

    for (var doc in studentsDocs) {
      final userData = doc.data() as Map<String, dynamic>;
      final String name = userData['name'] ?? userData['displayName'] ?? 'طالب';

      final sessionsSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(doc.id)
          .collection('chat_sessions')
          .get();

      int studentTime = 0;
      totalSessions += sessionsSnapshot.docs.length;

      for (var sDoc in sessionsSnapshot.docs) {
        final data = sDoc.data();
        int duration = (data['durationSeconds'] as num? ?? 0).toInt();
        studentTime += duration;
        totalTime += duration;

        totalUserMsgs += (data['messagesSentCount'] as num? ?? 0).toInt();
        totalGeminiMsgs += (data['geminiQueryCount'] as num? ?? 0).toInt();

        String platform = (data['platform'] ?? '').toString().toLowerCase();
        if (platform.contains('web')) {
          webCount++;
        } else {
          mobileCount++;
        }
      }

      studentUsageList.add({
        'name': name,
        'minutes': (studentTime / 60).round(),
      });
    }

    studentUsageList.sort((a, b) => (b['minutes'] as int).compareTo(a['minutes'] as int));

    return {
      'totalTime': totalTime,
      'totalSessions': totalSessions,
      'totalUserMsgs': totalUserMsgs,
      'totalGeminiMsgs': totalGeminiMsgs,
      'webCount': webCount,
      'mobileCount': mobileCount,
      'topStudents': studentUsageList.take(5).toList(),
    };
  }

  Widget _buildAnalyticBox({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black87),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildAiRatioChart(int userMsgs, int geminiMsgs) {
    int total = userMsgs + geminiMsgs;
    double aiPercent = total == 0 ? 0 : (geminiMsgs / total) * 100;

    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              height: 70,
              width: 70,
              child: CircularProgressIndicator(
                value: total == 0 ? 0 : geminiMsgs / total,
                strokeWidth: 8,
                backgroundColor: Colors.teal.shade100,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.purple.shade600),
              ),
            ),
            Text(
              '${aiPercent.toStringAsFixed(0)}%',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildLegendDot(Colors.purple.shade600, 'AI: $geminiMsgs'),
            const SizedBox(width: 8),
            _buildLegendDot(Colors.teal.shade300, 'قاعدة: ${userMsgs - geminiMsgs}'),
          ],
        )
      ],
    );
  }

  Widget _buildPlatformChart(int web, int mobile) {
    int total = web + mobile;
    double webRatio = total == 0 ? 0.5 : web / total;

    return Column(
      children: [
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 14,
            child: Row(
              children: [
                Expanded(
                  flex: (webRatio * 100).round(),
                  child: Container(color: Colors.blue.shade600),
                ),
                Expanded(
                  flex: ((1 - webRatio) * 100).round(),
                  child: Container(color: Colors.orange.shade600),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildLegendDot(Colors.blue.shade600, 'متصفح Web ($web)'),
            const SizedBox(width: 8),
            _buildLegendDot(Colors.orange.shade600, 'موبايل ($mobile)'),
          ],
        )
      ],
    );
  }

  Widget _buildTopStudentsBarChart(List<Map<String, dynamic>> topStudents) {
    int maxMinutes = topStudents.first['minutes'] == 0 ? 1 : topStudents.first['minutes'];

    return Column(
      children: topStudents.map((student) {
        double ratio = student['minutes'] / maxMinutes;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0),
          child: Row(
            children: [
              SizedBox(
                width: 80,
                child: Text(
                  student['name'],
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Stack(
                  children: [
                    Container(
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: ratio == 0 ? 0.02 : ratio,
                      child: Container(
                        height: 12,
                        decoration: BoxDecoration(
                          color: Colors.teal.shade600,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${student['minutes']} د',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.black87)),
      ],
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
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
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withOpacity(0.12),
            radius: 20,
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  // ==========================================
  // 3. قائمة الطلاب والنشاط الفردي
  // ==========================================
  Widget _buildUsersAnalyticsList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'student')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('لا يوجد طلاب مسجلون'));
        }

        final students = snapshot.data!.docs;

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: students.length,
          itemBuilder: (context, index) {
            final userDoc = students[index];
            final userData = userDoc.data() as Map<String, dynamic>;
            final String userId = userDoc.id;
            final String name = userData['name'] ?? userData['displayName'] ?? userData['email'] ?? 'طالب $index';

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 2,
              child: _StudentTile(
                userId: userId,
                name: name,
                themeColor: _themeColor,
                formatDuration: _formatDuration,
              ),
            );
          },
        );
      },
    );
  }
}

// ويدجت تفاصيل جلسات كل طالب
class _StudentTile extends StatelessWidget {
  final String userId;
  final String name;
  final Color themeColor;
  final String Function(int) formatDuration;

  const _StudentTile({
    Key? key,
    required this.userId,
    required this.name,
    required this.themeColor,
    required this.formatDuration,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('chat_sessions')
          .snapshots(),
      builder: (context, snapshot) {
        int totalSessions = 0;
        int totalSeconds = 0;

        if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
          totalSessions = snapshot.data!.docs.length;
          for (var doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            totalSeconds += (data['durationSeconds'] as num? ?? 0).toInt();
          }
        }

        return ExpansionTile(
          leading: CircleAvatar(
            backgroundColor: themeColor.withOpacity(0.1),
            child: Icon(Icons.school, color: themeColor),
          ),
          title: Text(
            name,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          subtitle: Text(
            'الجلسات: $totalSessions | وقت التعلم: ${formatDuration(totalSeconds)}',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          children: [
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'تفاصيل الجلسات الحية للطلب:',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.teal),
                  ),
                  const SizedBox(height: 8),
                  _buildSessionsList(snapshot),
                ],
              ),
            )
          ],
        );
      },
    );
  }

  Widget _buildSessionsList(AsyncSnapshot<QuerySnapshot> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const SizedBox(height: 40, child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
    }

    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8.0),
        child: Text('لا توجد جلسات موثقة بعد لهذا الطالب', style: TextStyle(fontSize: 12, color: Colors.grey)),
      );
    }

    final sessions = snapshot.data!.docs.toList();
    sessions.sort((a, b) {
      final aData = a.data() as Map<String, dynamic>;
      final bData = b.data() as Map<String, dynamic>;
      final aTime = (aData['createdAt'] as Timestamp?) ?? Timestamp.now();
      final bTime = (bData['createdAt'] as Timestamp?) ?? Timestamp.now();
      return bTime.compareTo(aTime);
    });

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: sessions.length,
      itemBuilder: (context, index) {
        final sessionData = sessions[index].data() as Map<String, dynamic>;

        final int duration = (sessionData['durationSeconds'] as num? ?? 0).toInt();
        final int msgsCount = (sessionData['messagesSentCount'] as num? ?? 0).toInt();
        final int geminiCount = (sessionData['geminiQueryCount'] as num? ?? 0).toInt();
        final String platform = sessionData['platform'] ?? 'غير معروف';

        return Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'المدة: ${formatDuration(duration)} ($platform)',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'الأسئلة: $msgsCount | استدعاء AI: $geminiCount',
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                ],
              ),
              const Icon(Icons.check_circle_outline, color: Colors.green, size: 18),
            ],
          ),
        );
      },
    );
  }
}