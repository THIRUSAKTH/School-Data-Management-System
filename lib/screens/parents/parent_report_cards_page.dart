import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:schoolprojectjan/app_config.dart';

/// Read-only parent view. Only published reports for the selected child appear.
class ParentReportCardsPage extends StatelessWidget {
  final String studentId;
  final String studentName;

  const ParentReportCardsPage({
    super.key,
    required this.studentId,
    required this.studentName,
  });

  Query<Map<String, dynamic>> _reportCardsQuery() {
    return FirebaseFirestore.instance
        .collection(AppConfig.schoolsCollection)
        .doc(AppConfig.schoolId)
        .collection('report_cards')
        .where('studentId', isEqualTo: studentId)
        .where('status', isEqualTo: 'published')
        .orderBy('updatedAt', descending: true);
  }

  @override
  Widget build(BuildContext context) {
    final query = _reportCardsQuery();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Report Cards'),
        backgroundColor: const Color(0xFF7B2855),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            debugPrint(
              'Parent Report Cards Firestore Error: ${snapshot.error}',
            );

            return _ReportCardsErrorView(
              errorMessage: snapshot.error.toString(),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.description_outlined,
                      size: 56,
                      color: Colors.grey,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No published report cards yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Published report cards from the school will appear here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final data = docs[index].data();
              final percentage =
                  (data['percentage'] as num?)?.toDouble() ?? 0.0;

              final examName = data['examName']?.toString() ?? 'Exam';
              final academicYear = data['academicYear']?.toString() ?? '';
              final className = data['className']?.toString() ?? '';
              final section = data['section']?.toString() ?? '';
              final obtainedMarks = data['obtainedMarks'] ?? 0;
              final totalMarks = data['totalMarks'] ?? 0;
              final grade = data['grade']?.toString() ?? '';

              return Card(
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFFCEAF1),
                    child: Icon(
                      Icons.school_outlined,
                      color: Color(0xFF7B2855),
                    ),
                  ),
                  title: Text(
                    examName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    '$academicYear • $className $section\n'
                        '$obtainedMarks / $totalMarks marks',
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${percentage.toStringAsFixed(1)}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        grade,
                        style: const TextStyle(
                          color: Color(0xFF7B2855),
                        ),
                      ),
                    ],
                  ),
                  isThreeLine: true,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => _ReportCardDetailPage(
                          studentName: studentName,
                          data: data,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _ReportCardsErrorView extends StatelessWidget {
  final String errorMessage;

  const _ReportCardsErrorView({
    required this.errorMessage,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              color: Colors.red,
              size: 48,
            ),
            const SizedBox(height: 12),
            const Text(
              'Unable to load report cards',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Please check the Firestore error below.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            SelectableText(
              errorMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.red,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportCardDetailPage extends StatelessWidget {
  final String studentName;
  final Map<String, dynamic> data;

  const _ReportCardDetailPage({
    required this.studentName,
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final rawSubjects = data['subjects'];

    final List<Map<String, dynamic>> subjects = rawSubjects is List
        ? rawSubjects
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList()
        : <Map<String, dynamic>>[];

    final percentage =
        (data['percentage'] as num?)?.toDouble() ?? 0.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Report Card Details'),
        backgroundColor: const Color(0xFF7B2855),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: const Color(0xFFFFF6F9),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  const Icon(
                    Icons.workspace_premium_outlined,
                    size: 42,
                    color: Color(0xFF7B2855),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    studentName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(data['examName']?.toString() ?? 'Exam'),
                  Text(data['academicYear']?.toString() ?? ''),
                  const SizedBox(height: 12),
                  Text(
                    '${percentage.toStringAsFixed(1)}%',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Grade ${data['grade'] ?? '-'} • '
                        '${data['result'] ?? '-'}',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Subject-wise marks',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                const ListTile(
                  title: Text(
                    'Subject',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  trailing: Text(
                    'Marks',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const Divider(height: 1),
                if (subjects.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No subject marks available.'),
                  )
                else
                  ...subjects.map(
                        (subject) => ListTile(
                      title: Text(
                        subject['subjectName']?.toString() ?? '',
                      ),
                      trailing: Text(
                        '${subject['obtainedMarks'] ?? 0} / '
                            '${subject['maxMarks'] ?? 0}',
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Total: ${data['obtainedMarks'] ?? 0} / '
                '${data['totalMarks'] ?? 0}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
