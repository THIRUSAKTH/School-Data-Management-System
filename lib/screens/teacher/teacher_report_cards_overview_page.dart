import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:schoolprojectjan/app_config.dart';

/// Teacher report register: exam/year -> class/section -> student.
/// Drafts and published reports are both visible here.
class TeacherReportCardsOverviewPage extends StatefulWidget {
  const TeacherReportCardsOverviewPage({super.key});

  @override
  State<TeacherReportCardsOverviewPage> createState() =>
      _TeacherReportCardsOverviewPageState();
}

class _TeacherReportCardsOverviewPageState
    extends State<TeacherReportCardsOverviewPage> {
  CollectionReference<Map<String, dynamic>> get _reports =>
      FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('report_cards');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('All Report Cards'),
        backgroundColor: const Color(0xFF283B70),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _reports.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Unable to load report cards. Check Firestore access.'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs.toList() ?? [];
          docs.sort((a, b) => _dateOf(b.data()).compareTo(_dateOf(a.data())));
          if (docs.isEmpty) {
            return const Center(child: Text('No report cards have been created yet.'));
          }

          // Exam/year -> class/section -> student reports.
          final grouped = <String, Map<String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>>{};
          for (final doc in docs) {
            final d = doc.data();
            final exam = _str(d['examName'], 'Unnamed exam');
            final year = _str(d['academicYear'], 'Academic year not set');
            final className = _str(d['className'], 'Class not set');
            final section = _str(d['section'], 'Section not set');
            final examKey = '$exam|||$year';
            final classKey = '$className|||$section';
            grouped.putIfAbsent(examKey, () => <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{});
            grouped[examKey]!.putIfAbsent(classKey, () => []);
            grouped[examKey]![classKey]!.add(doc);
          }

          final publishedCount = docs.where((d) => d.data()['status'] == 'published').length;
          final draftCount = docs.length - publishedCount;

          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Row(children: [
                Expanded(child: _summaryCard('All reports', docs.length, const Color(0xFF283B70))),
                const SizedBox(width: 8),
                Expanded(child: _summaryCard('Published', publishedCount, Colors.green)),
                const SizedBox(width: 8),
                Expanded(child: _summaryCard('Drafts', draftCount, Colors.orange)),
              ]),
              const SizedBox(height: 14),
              ...grouped.entries.map((examEntry) {
                final examParts = examEntry.key.split('|||');
                final examName = examParts.first;
                final year = examParts.length > 1 ? examParts[1] : '';
                final examDocs = examEntry.value.values.expand((v) => v).toList();
                final examPublished = examDocs.where((d) => d.data()['status'] == 'published').length;
                final examDrafts = examDocs.length - examPublished;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    initiallyExpanded: false,
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE8EAF6),
                      child: Icon(Icons.menu_book_outlined, color: Color(0xFF283B70)),
                    ),
                    title: Text(examName, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('$year • ${examDocs.length} reports • $examPublished published • $examDrafts drafts'),
                    children: examEntry.value.entries.map((classEntry) {
                      final parts = classEntry.key.split('|||');
                      final className = parts.first;
                      final section = parts.length > 1 ? parts[1] : '';
                      final classDocs = classEntry.value;
                      final classPublished = classDocs.where((d) => d.data()['status'] == 'published').length;
                      final classDrafts = classDocs.length - classPublished;

                      return Padding(
                        padding: const EdgeInsets.only(left: 12, right: 8, bottom: 8),
                        child: Card(
                          color: Theme.of(context).colorScheme.surfaceContainerLowest,
                          child: ExpansionTile(
                            leading: const Icon(Icons.groups_outlined, color: Color(0xFF455A64)),
                            title: Text('$className - $section',
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text('${classDocs.length} students • $classPublished published • $classDrafts drafts'),
                            children: classDocs.map((doc) {
                              final data = doc.data();
                              final published = data['status'] == 'published';
                              final percent = (data['percentage'] as num?)?.toDouble() ?? 0;
                              return ListTile(
                                isThreeLine: true,
                                leading: Icon(
                                  published ? Icons.check_circle : Icons.edit_note,
                                  color: published ? Colors.green : Colors.orange,
                                ),
                                title: Text(_str(data['studentName'], 'Student')),
                                subtitle: Text(
                                  'Marks: ${_fmt(data['obtainedMarks'])} / ${_fmt(data['totalMarks'])}\n'
                                      'Grade: ${_str(data['grade'], '-')} • ${percent.toStringAsFixed(1)}%',
                                ),
                                trailing: PopupMenuButton<String>(
                                  tooltip: 'Report actions',
                                  onSelected: (value) {
                                    if (value == 'view') _showDetails(context, data);
                                    if (value == 'edit') _editReport(context, doc);
                                    if (value == 'delete') _deleteReport(context, doc);
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(value: 'view', child: Text('View')),
                                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                                  ],
                                ),
                                onTap: () => _showDetails(context, data),
                              );
                            }).toList(),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }

  DateTime _dateOf(Map<String, dynamic> data) {
    final value = data['updatedAt'] ?? data['createdAt'];
    return value is Timestamp ? value.toDate() : DateTime(2000);
  }

  String _str(dynamic value, String fallback) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  String _fmt(dynamic value) =>
      value is num ? (value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(1)) : '0';

  Widget _summaryCard(String label, int count, Color color) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      child: Column(children: [
        Text('$count', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 3),
        Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11)),
      ]),
    ),
  );

  Future<void> _deleteReport(
      BuildContext context,
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete report card?'),
        content: Text('Delete the ${doc.data()['status'] ?? 'draft'} report for ${doc.data()['studentName'] ?? 'this student'}? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await doc.reference.delete();
      if (mounted) _toast('Report card deleted.');
    } catch (e) {
      if (mounted) _toast('Delete failed: $e', error: true);
    }
  }

  Future<void> _editReport(
      BuildContext context,
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) async {
    final data = doc.data();
    final exam = TextEditingController(text: _str(data['examName'], ''));
    final year = TextEditingController(text: _str(data['academicYear'], ''));
    final subjects = <_EditableSubject>[];
    final raw = data['subjects'];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final map = Map<String, dynamic>.from(item);
          subjects.add(_EditableSubject(
            _str(map['subjectName'], ''),
            _fmt(map['maxMarks']),
            _fmt(map['obtainedMarks']),
          ));
        }
      }
    }
    if (subjects.isEmpty) subjects.add(_EditableSubject());

    final save = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Edit ${data['studentName'] ?? 'student'} report'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: exam, decoration: const InputDecoration(labelText: 'Exam name')),
                  TextField(controller: year, decoration: const InputDecoration(labelText: 'Academic year')),
                  const SizedBox(height: 12),
                  ...List.generate(subjects.length, (i) {
                    final subject = subjects[i];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(children: [
                          Row(children: [
                            Expanded(child: TextField(controller: subject.name, decoration: InputDecoration(labelText: 'Subject ${i + 1}'))),
                            IconButton(
                              onPressed: subjects.length == 1 ? null : () {
                                setDialogState(() => subjects.removeAt(i).dispose());
                              },
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                            ),
                          ]),
                          Row(children: [
                            Expanded(child: TextField(controller: subject.max, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Maximum marks'))),
                            const SizedBox(width: 8),
                            Expanded(child: TextField(controller: subject.obtained, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Obtained marks'))),
                          ]),
                        ]),
                      ),
                    );
                  }),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setDialogState(() => subjects.add(_EditableSubject())),
                      icon: const Icon(Icons.add),
                      label: const Text('Add subject'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Save changes')),
          ],
        ),
      ),
    );

    if (save == true) {
      try {
        if (exam.text.trim().isEmpty || year.text.trim().isEmpty || subjects.isEmpty) {
          throw Exception('Exam name, academic year and at least one subject are required.');
        }
        final subjectData = <Map<String, dynamic>>[];
        var maxTotal = 0.0;
        var obtainedTotal = 0.0;
        for (final subject in subjects) {
          final name = subject.name.text.trim();
          final max = double.tryParse(subject.max.text.trim());
          final obtained = double.tryParse(subject.obtained.text.trim());
          if (name.isEmpty || max == null || max <= 0 || obtained == null || obtained < 0 || obtained > max) {
            throw Exception('Check subject names and marks. Obtained marks must be between 0 and maximum marks.');
          }
          maxTotal += max;
          obtainedTotal += obtained;
          subjectData.add({
            'subjectName': name,
            'maxMarks': max,
            'obtainedMarks': obtained,
          });
        }
        final percentage = obtainedTotal / maxTotal * 100;
        final grade = percentage >= 90 ? 'A+' :
        percentage >= 80 ? 'A' :
        percentage >= 70 ? 'B' :
        percentage >= 60 ? 'C' :
        percentage >= 50 ? 'D' : percentage >= 35 ? 'E' : 'F';
        await doc.reference.update({
          'examName': exam.text.trim(),
          'academicYear': year.text.trim(),
          'subjects': subjectData,
          'totalMarks': maxTotal,
          'obtainedMarks': obtainedTotal,
          'percentage': double.parse(percentage.toStringAsFixed(2)),
          'grade': grade,
          'result': percentage >= 35 ? 'Pass' : 'Fail',
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (mounted) _toast('Report card updated.');
      } catch (e) {
        if (mounted) _toast(e.toString().replaceFirst('Exception: ', ''), error: true);
      }
    }

    exam.dispose();
    year.dispose();
    for (final subject in subjects) {
      subject.dispose();
    }
  }

  void _showDetails(BuildContext context, Map<String, dynamic> data) {
    final raw = data['subjects'];
    final subjects = raw is List
        ? raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_str(data['studentName'], 'Student'),
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                Text('${data['examName'] ?? ''} • ${data['academicYear'] ?? ''}'),
                const SizedBox(height: 8),
                Text('Class: ${data['className'] ?? '-'} • Section: ${data['section'] ?? '-'}'),
                Text('Status: ${_str(data['status'], 'draft').toUpperCase()}'),
                Text('Total: ${_fmt(data['obtainedMarks'])} / ${_fmt(data['totalMarks'])}'),
                Text('Percentage: ${((data['percentage'] as num?)?.toDouble() ?? 0).toStringAsFixed(1)}%'),
                Text('Grade: ${data['grade'] ?? '-'} • ${data['result'] ?? '-'}'),
                const Divider(height: 24),
                const Text('Subject-wise marks', style: TextStyle(fontWeight: FontWeight.bold)),
                ...subjects.map((s) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(_str(s['subjectName'], 'Subject')),
                  trailing: Text('${_fmt(s['obtainedMarks'])} / ${_fmt(s['maxMarks'])}'),
                )),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _toast(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? Colors.red.shade700 : Colors.green.shade700,
    ));
  }
}

class _EditableSubject {
  _EditableSubject([String nameValue = '', String maxValue = '100', String obtainedValue = '0']) {
    name.text = nameValue;
    max.text = maxValue;
    obtained.text = obtainedValue;
  }

  final TextEditingController name = TextEditingController();
  final TextEditingController max = TextEditingController();
  final TextEditingController obtained = TextEditingController();

  void dispose() {
    name.dispose();
    max.dispose();
    obtained.dispose();
  }
}
