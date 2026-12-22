import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:schoolprojectjan/app_config.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_report_cards_overview_page.dart';
import 'package:schoolprojectjan/services/report_card_sync_service.dart';

/// Creates one report-card document per student for a selected class and exam.
/// Draft reports are excluded from the parent report-card query.
class BulkReportCardsPage extends StatefulWidget {
  final List<Map<String, dynamic>> assignedClasses;

  const BulkReportCardsPage({super.key, required this.assignedClasses});

  @override
  State<BulkReportCardsPage> createState() => _BulkReportCardsPageState();
}

class _BulkReportCardsPageState extends State<BulkReportCardsPage> {
  final _examController = TextEditingController();
  final _yearController = TextEditingController(text: '2026-2027');
  final List<_BulkSubject> _subjects = [
    _BulkSubject('Tamil'),
    _BulkSubject('English'),
    _BulkSubject('Maths'),
    _BulkSubject('Science'),
    _BulkSubject('Social Science'),
  ];
  final Map<String, List<TextEditingController>> _marks = {};
  String? _classKey;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _students = [];
  bool _loading = false;
  bool _saving = false;

  DocumentReference<Map<String, dynamic>> get _school => FirebaseFirestore
      .instance.collection('schools').doc(AppConfig.schoolId);

  String _classKeyOf(Map<String, dynamic> item) =>
      '${item['className'] ?? ''}::${item['section'] ?? ''}';

  Map<String, dynamic>? get _selectedClass {
    for (final item in widget.assignedClasses) {
      if (_classKeyOf(item) == _classKey) return item;
    }
    return null;
  }

  @override
  void dispose() {
    _examController.dispose();
    _yearController.dispose();
    for (final subject in _subjects) {
      subject.dispose();
    }
    for (final list in _marks.values) {
      for (final controller in list) {
        controller.dispose();
      }
    }
    super.dispose();
  }

  void _message(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? Colors.red.shade700 : Colors.green.shade700,
    ));
  }

  Future<void> _loadStudents() async {
    final selected = _selectedClass;
    if (selected == null) return;
    setState(() {
      _loading = true;
      _students = [];
      _clearMarks();
    });
    try {
      final result = await _school.collection('students')
          .where('class', isEqualTo: selected['className'])
          .where('section', isEqualTo: selected['section']).get();
      if (!mounted) return;
      setState(() {
        _students = result.docs;
        for (final student in _students) {
          _marks[student.id] = List.generate(
              _subjects.length, (_) => TextEditingController());
        }
      });
    } catch (e) {
      _message('Unable to load students: $e', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _clearMarks() {
    for (final list in _marks.values) {
      for (final controller in list) {
        controller.dispose();
      }
    }
    _marks.clear();
  }

  void _addSubject() {
    setState(() {
      _subjects.add(_BulkSubject());
      for (final list in _marks.values) {
        list.add(TextEditingController());
      }
    });
  }

  void _removeSubject(int index) {
    if (_subjects.length == 1) return;
    setState(() {
      _subjects.removeAt(index).dispose();
      for (final list in _marks.values) {
        list.removeAt(index).dispose();
      }
    });
  }

  double? _number(String value) => double.tryParse(value.trim());

  Future<void> _save({required bool publish}) async {
    if (_selectedClass == null || _students.isEmpty) {
      _message('Select a class and load its students first.', error: true);
      return;
    }
    if (_examController.text.trim().isEmpty ||
        _yearController.text.trim().isEmpty) {
      _message('Enter exam name and academic year.', error: true);
      return;
    }
    for (final subject in _subjects) {
      final max = _number(subject.max.text);
      if (subject.name.text.trim().isEmpty || max == null || max <= 0) {
        _message('Enter a subject name and valid maximum marks.', error: true);
        return;
      }
    }
    for (final student in _students) {
      final entries = _marks[student.id] ?? [];
      for (var i = 0; i < _subjects.length; i++) {
        final mark = _number(entries[i].text);
        final max = _number(_subjects[i].max.text)!;
        if (mark == null || mark < 0 || mark > max) {
          _message('Enter valid marks for ${student.data()['name'] ?? 'every student'} (0 to $max).', error: true);
          return;
        }
      }
    }

    setState(() => _saving = true);
    try {
      final exam = _examController.text.trim();
      final year = _yearController.text.trim();
      final classData = _selectedClass!;
      final reportRef = _school.collection('report_cards');
      // Firestore batches support at most 500 writes; keep each batch below that.
      for (var start = 0; start < _students.length; start += 400) {
        final batch = FirebaseFirestore.instance.batch();
        final end = (start + 400 < _students.length) ? start + 400 : _students.length;
        for (var index = start; index < end; index++) {
          final student = _students[index];
          final studentData = student.data();
          final subjectData = <Map<String, dynamic>>[];
          var maxTotal = 0.0;
          var obtainedTotal = 0.0;
          for (var i = 0; i < _subjects.length; i++) {
            final max = _number(_subjects[i].max.text)!;
            final obtained = _number(_marks[student.id]![i].text)!;
            maxTotal += max;
            obtainedTotal += obtained;
            subjectData.add({
              'subjectName': _subjects[i].name.text.trim(),
              'maxMarks': max,
              'obtainedMarks': obtained,
            });
          }
          final percentage = maxTotal == 0 ? 0.0 : obtainedTotal / maxTotal * 100;
          final docRef = await ReportCardSyncService.canonicalRef(
            studentId: student.id,
            examName: exam,
            academicYear: year,
          );
          final existingReport = await docRef.get();
          final data = <String, dynamic>{
            'studentId': student.id,
            'studentName': (studentData['name'] ?? '').toString(),
            'className': (classData['className'] ?? '').toString(),
            'section': (classData['section'] ?? '').toString(),
            'examName': exam,
            'academicYear': year,
            'subjects': subjectData,
            'totalMarks': maxTotal,
            'obtainedMarks': obtainedTotal,
            'percentage': percentage,
            'grade': _grade(percentage),
            'result': percentage >= 35 ? 'Pass' : 'Fail',
            'teacherId': FirebaseAuth.instance.currentUser?.uid ?? '',
            'updatedAt': FieldValue.serverTimestamp(),
            'status': publish ? 'published' : 'draft',
          };
          if (!existingReport.exists) {
            data['createdAt'] = FieldValue.serverTimestamp();
          }
          batch.set(docRef, data, SetOptions(merge: true));
        }
        await batch.commit();
      }
      _message(publish ? 'Report cards published for all students.' : 'Report cards saved as drafts.');
    } catch (e) {
      _message('Could not save report cards: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _grade(double percentage) {
    if (percentage >= 90) return 'A+';
    if (percentage >= 80) return 'A';
    if (percentage >= 70) return 'B';
    if (percentage >= 60) return 'C';
    if (percentage >= 50) return 'D';
    if (percentage >= 35) return 'E';
    return 'F';
  }

  @override
  Widget build(BuildContext context) {
    final classes = widget.assignedClasses;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bulk Report Cards'),
        backgroundColor: const Color(0xFF283B70),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'View all report cards',
            icon: const Icon(Icons.list_alt),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TeacherReportCardsOverviewPage()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _section('Exam details'),
            TextField(controller: _examController, decoration: const InputDecoration(labelText: 'Exam name', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            TextField(controller: _yearController, decoration: const InputDecoration(labelText: 'Academic year', hintText: '2026-2027', border: OutlineInputBorder())),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _classKey,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Assigned class / section', border: OutlineInputBorder()),
              items: classes.map((item) => DropdownMenuItem<String>(
                value: _classKeyOf(item),
                child: Text('${item['className'] ?? ''} - ${item['section'] ?? ''}'),
              )).toList(),
              onChanged: _saving ? null : (value) => setState(() { _classKey = value; _students = []; _clearMarks(); }),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: _loading || _saving || _classKey == null ? null : _loadStudents, icon: const Icon(Icons.people_outline), label: const Text('Load students')),
            const SizedBox(height: 20),
            _section('Subjects and maximum marks'),
            ...List.generate(_subjects.length, (i) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                Expanded(flex: 3, child: TextField(controller: _subjects[i].name, decoration: InputDecoration(labelText: 'Subject ${i + 1}', border: const OutlineInputBorder()))),
                const SizedBox(width: 8),
                Expanded(flex: 2, child: TextField(controller: _subjects[i].max, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Max marks', border: OutlineInputBorder()))),
                IconButton(onPressed: _subjects.length == 1 || _saving ? null : () => _removeSubject(i), icon: const Icon(Icons.remove_circle_outline)),
              ]),
            )),
            Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _saving ? null : _addSubject, icon: const Icon(Icons.add), label: const Text('Add subject'))),
            const SizedBox(height: 12),
            if (_loading) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
            if (_students.isNotEmpty) ...[
              _section('Enter student marks (${_students.length})'),
              ..._students.map((student) {
                final data = student.data();
                final controllers = _marks[student.id] ?? [];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${data['name'] ?? 'Student'}  •  Roll: ${data['rollNo'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    ...List.generate(_subjects.length, (i) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TextField(
                        controller: i < controllers.length ? controllers[i] : null,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: '${_subjects[i].name.text.trim().isEmpty ? 'Subject ${i + 1}' : _subjects[i].name.text.trim()} marks', border: const OutlineInputBorder(), isDense: true),
                      ),
                    )),
                  ])),
                );
              }),
              const SizedBox(height: 8),
              FilledButton.icon(onPressed: _saving ? null : () => _save(publish: false), icon: const Icon(Icons.save_outlined), label: const Text('Save all as drafts')),
              const SizedBox(height: 10),
              FilledButton.icon(onPressed: _saving ? null : () => _save(publish: true), icon: const Icon(Icons.publish), label: const Text('Publish all report cards')),
            ],
            if (_saving) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
          ],
        ),
      ),
    );
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  );
}

class _BulkSubject {
  _BulkSubject([String value = '']) {
    name.text = value;
  }

  final name = TextEditingController();
  final max = TextEditingController(text: '100');
  void dispose() { name.dispose(); max.dispose(); }
}
