
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:schoolprojectjan/app_config.dart';

/// New, separate report-card workflow. Does not read or write TeacherUploadMarksPage data.
class TeacherReportCardPage extends StatefulWidget {
  final List<Map<String, dynamic>> assignedClasses;

  const TeacherReportCardPage({
    super.key,
    required this.assignedClasses,
  });

  @override
  State<TeacherReportCardPage> createState() => _TeacherReportCardPageState();
}

class _TeacherReportCardPageState extends State<TeacherReportCardPage> {
  final _formKey = GlobalKey<FormState>();
  final _examController = TextEditingController();
  final _yearController = TextEditingController(text: '2026-2027');
  final List<_SubjectMark> _subjects = [_SubjectMark()];
  String? _classKey;
  String? _studentId;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _students = [];
  bool _loadingStudents = false;
  bool _saving = false;

  CollectionReference<Map<String, dynamic>> get _reports =>
      FirebaseFirestore.instance
          .collection(AppConfig.schoolsCollection)
          .doc(AppConfig.schoolId)
          .collection('report_cards');

  @override
  void dispose() {
    _examController.dispose();
    _yearController.dispose();
    for (final subject in _subjects) {
      subject.dispose();
    }
    super.dispose();
  }

  String _keyFor(Map<String, dynamic> item) =>
      '${item['className'] ?? ''}::${item['section'] ?? ''}';

  Future<void> _loadStudents() async {
    final selected = widget.assignedClasses.firstWhere(
          (item) => _keyFor(item) == _classKey,
      orElse: () => <String, dynamic>{},
    );
    if (selected.isEmpty) return;
    setState(() {
      _loadingStudents = true;
      _students = [];
      _studentId = null;
    });
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection(AppConfig.schoolsCollection)
          .doc(AppConfig.schoolId)
          .collection('students')
          .where('class', isEqualTo: selected['className'])
          .where('section', isEqualTo: selected['section'])
          .get();
      if (!mounted) return;
      setState(() => _students = snapshot.docs);
    } catch (e) {
      _message('Could not load students: $e', error: true);
    } finally {
      if (mounted) setState(() => _loadingStudents = false);
    }
  }

  void _addSubject() => setState(() => _subjects.add(_SubjectMark()));

  void _removeSubject(int index) {
    if (_subjects.length == 1) return;
    setState(() {
      _subjects.removeAt(index).dispose();
    });
  }

  Future<void> _save({required bool publish}) async {
    if (!_formKey.currentState!.validate()) return;
    if (_classKey == null || _studentId == null) {
      _message('Select a class and student.', error: true);
      return;
    }
    final student = _students.firstWhere((doc) => doc.id == _studentId);
    final studentData = student.data();
    final subjectData = <Map<String, dynamic>>[];
    var maxTotal = 0.0;
    var obtainedTotal = 0.0;

    for (final item in _subjects) {
      final max = double.parse(item.maxController.text.trim());
      final obtained = double.parse(item.obtainedController.text.trim());
      if (obtained > max) {
        _message('Obtained marks cannot exceed maximum marks.', error: true);
        return;
      }
      maxTotal += max;
      obtainedTotal += obtained;
      subjectData.add({
        'subjectName': item.nameController.text.trim(),
        'maxMarks': max,
        'obtainedMarks': obtained,
      });
    }

    if (maxTotal <= 0) {
      _message('Enter valid subject marks.', error: true);
      return;
    }
    final percentage = obtainedTotal / maxTotal * 100;
    final grade = percentage >= 90 ? 'A+' :
    percentage >= 80 ? 'A' :
    percentage >= 70 ? 'B' :
    percentage >= 60 ? 'C' :
    percentage >= 50 ? 'D' : 'E';
    final teacher = FirebaseAuth.instance.currentUser;
    if (teacher == null) {
      _message('Please sign in again.', error: true);
      return;
    }

    setState(() => _saving = true);
    try {
      // Look for a report with the same student, exam and academic year.
      // If found, update it; otherwise create a new report document.
      final existingReports = await _reports
          .where('studentId', isEqualTo: student.id)
          .get();

      QueryDocumentSnapshot<Map<String, dynamic>>? existingReport;
      final examName = _examController.text.trim();
      final academicYear = _yearController.text.trim();

      for (final doc in existingReports.docs) {
        final data = doc.data();
        final savedExam = (data['examName'] ?? '').toString().trim();
        final savedYear = (data['academicYear'] ?? '').toString().trim();

        if (savedExam.toLowerCase() == examName.toLowerCase() &&
            savedYear == academicYear) {
          existingReport = doc;
          break;
        }
      }

      final ref = existingReport?.reference ?? _reports.doc();
      final reportData = <String, dynamic>{
        'studentId': student.id,
        'studentName': studentData['name'] ?? 'Student',
        'className': studentData['class'] ?? '',
        'section': studentData['section'] ?? '',
        'examName': examName,
        'academicYear': academicYear,
        'subjects': subjectData,
        'totalMarks': maxTotal,
        'obtainedMarks': obtainedTotal,
        'percentage': double.parse(percentage.toStringAsFixed(2)),
        'grade': grade,
        'result': percentage >= 35 ? 'Pass' : 'Needs Improvement',
        'teacherId': teacher.uid,
        'updatedAt': FieldValue.serverTimestamp(),
        'status': publish ? 'published' : 'draft',
      };

      // Keep the original creation timestamp when updating an existing report.
      if (existingReport == null) {
        reportData['createdAt'] = FieldValue.serverTimestamp();
      }

      await ref.set(reportData, SetOptions(merge: true));
      if (!mounted) return;

      _message(
        existingReport != null
            ? (publish
            ? 'Report card updated and published.'
            : 'Report card updated as draft.')
            : (publish
            ? 'Report card published successfully.'
            : 'Report card saved as draft.'),
      );

      if (publish) {
        _formKey.currentState!.reset();
        _examController.clear();
        for (final subject in _subjects) {
          subject.nameController.clear();
          subject.maxController.text = '100';
          subject.obtainedController.clear();
        }
        setState(() => _studentId = null);
      }
    } catch (e) {
      _message('Unable to save report card: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String value, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(value),
        backgroundColor: error ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Report Cards'),
        backgroundColor: const Color(0xFF3949AB),
        foregroundColor: Colors.white,
      ),
      body: widget.assignedClasses.isEmpty
          ? const Center(child: Text('No assigned classes were found.'))
          : Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _sectionTitle('Report details'),
            TextFormField(
              controller: _examController,
              decoration: const InputDecoration(
                labelText: 'Exam name',
                border: OutlineInputBorder(),
              ),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Enter exam name' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _yearController,
              decoration: const InputDecoration(
                labelText: 'Academic year',
                border: OutlineInputBorder(),
              ),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Enter academic year' : null,
            ),
            const SizedBox(height: 18),
            _sectionTitle('Student'),
            DropdownButtonFormField<String>(
              value: _classKey,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Assigned class and section',
                border: OutlineInputBorder(),
              ),
              items: widget.assignedClasses.map((item) {
                final key = _keyFor(item);
                return DropdownMenuItem(
                  value: key,
                  child: Text('${item['className']} - ${item['section']}'),
                );
              }).toList(),
              onChanged: (value) {
                setState(() => _classKey = value);
                _loadStudents();
              },
            ),
            const SizedBox(height: 12),
            if (_loadingStudents)
              const Center(child: CircularProgressIndicator())
            else
              DropdownButtonFormField<String>(
                value: _studentId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Select student',
                  border: OutlineInputBorder(),
                ),
                items: _students.map((doc) {
                  final data = doc.data();
                  return DropdownMenuItem(
                    value: doc.id,
                    child: Text('${data['name'] ?? 'Student'}'),
                  );
                }).toList(),
                onChanged: (value) => setState(() => _studentId = value),
              ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(child: _sectionTitle('Subject marks')),
                TextButton.icon(
                  onPressed: _addSubject,
                  icon: const Icon(Icons.add),
                  label: const Text('Add subject'),
                ),
              ],
            ),
            ...List.generate(_subjects.length, (index) {
              final item = _subjects[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('Subject ${index + 1}',
                                style: const TextStyle(fontWeight: FontWeight.bold)),
                          ),
                          if (_subjects.length > 1)
                            IconButton(
                              onPressed: () => _removeSubject(index),
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                            ),
                        ],
                      ),
                      TextFormField(
                        controller: item.nameController,
                        decoration: const InputDecoration(
                          labelText: 'Subject name',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Enter subject name' : null,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: item.maxController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Maximum marks',
                                border: OutlineInputBorder(),
                              ),
                              validator: _numberValidator,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: item.obtainedController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Obtained marks',
                                border: OutlineInputBorder(),
                              ),
                              validator: _numberValidator,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _saving ? null : () => _save(publish: false),
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save as draft'),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2E7D32)),
              onPressed: _saving ? null : () => _save(publish: true),
              icon: const Icon(Icons.publish),
              label: Text(_saving ? 'Saving...' : 'Publish report card'),
            ),
            const SizedBox(height: 24),
            const Text(
              'Note: One report is maintained for each student, exam and academic year. '
                  'Publish again with the same details to update the existing report. '
                  'Repeat for each student in the class.',
              style: TextStyle(color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(title,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  );

  String? _numberValidator(String? value) {
    final number = double.tryParse((value ?? '').trim());
    if (number == null || number < 0) return 'Enter a valid number';
    return null;
  }
}

class _SubjectMark {
  final nameController = TextEditingController();
  final maxController = TextEditingController(text: '100');
  final obtainedController = TextEditingController();

  void dispose() {
    nameController.dispose();
    maxController.dispose();
    obtainedController.dispose();
  }
}
