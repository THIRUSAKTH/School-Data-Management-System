import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:schoolprojectjan/services/notification_service.dart';
import '../../app_config.dart';
import '../../services/report_card_sync_service.dart';

class TeacherUploadMarksPage extends StatefulWidget {
  final String? selectedClass;
  final String? selectedSection;
  final String? examId;
  final String? subject;

  const TeacherUploadMarksPage({
    super.key,
    this.selectedClass,
    this.selectedSection,
    this.examId,
    this.subject,
  });

  @override
  State<TeacherUploadMarksPage> createState() => _TeacherUploadMarksPageState();
}

class _TeacherUploadMarksPageState extends State<TeacherUploadMarksPage> {
  String? _selectedClass;
  String? _selectedSection;
  String? _selectedExam;
  String? _selectedSubject;
  List<String> _availableClasses = [];
  List<String> _availableSections = [];
  List<Map<String, dynamic>> _exams = [];
  List<Map<String, dynamic>> _students = [];
  Map<String, TextEditingController> _marksControllers = {};
  Map<String, TextEditingController> _remarksControllers = {};
  bool _isLoading = false;
  bool _isSaving = false;
  bool _isLoadingExams = false;
  bool _isLoadingStudents = false;
  bool _isPublishing = false;
  int _visibilityDays = 7;

  @override
  void initState() {
    super.initState();
    _loadTeacherData();
  }

  @override
  void dispose() {
    for (var controller in _marksControllers.values) {
      controller.dispose();
    }
    for (var controller in _remarksControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadTeacherData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final teacherUid = FirebaseAuth.instance.currentUser!.uid;
      final teacherDoc =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('teachers')
          .where('uid', isEqualTo: teacherUid)
          .limit(1)
          .get();

      if (teacherDoc.docs.isNotEmpty) {
        final teacherData = teacherDoc.docs.first.data();

        List assignedClasses =
            teacherData['assignedClasses'] ??
                teacherData['classes'] ??
                teacherData['classAssignments'] ??
                [];

        _availableClasses.clear();

        for (var classInfo in assignedClasses) {
          if (classInfo is String) {
            _availableClasses.add(classInfo);
          } else if (classInfo is Map && classInfo.containsKey('className')) {
            _availableClasses.add(classInfo['className']);
          } else if (classInfo is Map && classInfo.containsKey('class')) {
            _availableClasses.add(classInfo['class']);
          }
        }

        _availableClasses = _availableClasses.toSet().toList();
        _availableClasses.sort();
      }

      if (widget.selectedClass != null &&
          _availableClasses.contains(widget.selectedClass)) {
        _selectedClass = widget.selectedClass;
        await _loadExams();

        if (widget.selectedSection != null) {
          _selectedSection = widget.selectedSection;
          await _loadSections();

          if (widget.examId != null) {
            _selectedExam = widget.examId;

            if (widget.subject != null) {
              _selectedSubject = widget.subject;
              await _loadStudents();
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading teacher data: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading data: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadExams() async {
    if (_selectedClass == null) return;

    setState(() => _isLoadingExams = true);

    try {
      final examsSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('exams')
          .where('className', isEqualTo: _selectedClass)
          .get();

      _exams =
          examsSnapshot.docs.map((doc) {
            final data = doc.data();
            final subjectsRaw = data['subjects'] ?? [];
            final maxMarksRaw = data['maxMarks'] ?? [];

            return {
              'id': doc.id,
              'name': data['examName'] ?? data['name'] ?? 'Unknown Exam',
              'type': data['examType'] ?? 'Regular',
              'subjects': List<String>.from(subjectsRaw),
              'maxMarks':
              maxMarksRaw.map<int>((e) => (e as num).toInt()).toList(),
              'startDate': data['startDate'],
              'endDate': data['endDate'],
            };
          }).toList();

      _exams.sort((a, b) {
        final aDate = a['startDate'] as Timestamp?;
        final bDate = b['startDate'] as Timestamp?;
        if (aDate != null && bDate != null) {
          return bDate.toDate().compareTo(aDate.toDate());
        }
        return 0;
      });
    } catch (e) {
      debugPrint('Error loading exams: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading exams: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }

    if (mounted) {
      setState(() => _isLoadingExams = false);
    }
  }

  Future<void> _loadSections() async {
    if (_selectedClass == null) return;

    try {
      final studentsSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('students')
          .where('class', isEqualTo: _selectedClass)
          .get();

      final sectionsSet = <String>{};
      for (var doc in studentsSnapshot.docs) {
        final section = doc['section'] as String?;
        if (section != null && section.isNotEmpty) {
          sectionsSet.add(section);
        }
      }
      _availableSections = sectionsSet.toList()..sort();
    } catch (e) {
      debugPrint('Error loading sections: $e');
    }
  }

  Future<void> _loadStudents() async {
    if (_selectedClass == null ||
        _selectedSection == null ||
        _selectedExam == null ||
        _selectedSubject == null) {
      return;
    }

    if (!mounted) return;
    setState(() => _isLoadingStudents = true);

    for (var controller in _marksControllers.values) {
      controller.dispose();
    }
    for (var controller in _remarksControllers.values) {
      controller.dispose();
    }
    _marksControllers.clear();
    _remarksControllers.clear();

    try {
      final studentsSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('students')
          .where('class', isEqualTo: _selectedClass)
          .where('section', isEqualTo: _selectedSection)
          .get();

      final marksSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('exam_results')
          .where('examId', isEqualTo: _selectedExam)
          .where('subject', isEqualTo: _selectedSubject)
          .get();

      final Map<String, Map<String, dynamic>> existingMarksMap = {};
      for (var doc in marksSnapshot.docs) {
        final data = doc.data();
        final studentId = data['studentId'];
        if (studentId != null) {
          existingMarksMap[studentId] = data;
        }
      }

      _students =
          studentsSnapshot.docs.map((doc) {
            final data = doc.data();
            final studentId = doc.id;
            final existingMark = existingMarksMap[studentId];

            _marksControllers[studentId] = TextEditingController(
              text:
              existingMark != null
                  ? existingMark['marksObtained']?.toString() ?? ''
                  : '',
            );
            _remarksControllers[studentId] = TextEditingController(
              text: existingMark != null ? existingMark['remarks'] ?? '' : '',
            );

            return {
              'id': studentId,
              'name': data['name'] ?? 'Unknown',
              'rollNo': data['rollNo']?.toString() ?? 'N/A',
            };
          }).toList();

      _students.sort((a, b) {
        final rollA = int.tryParse(a['rollNo'].toString()) ?? 0;
        final rollB = int.tryParse(b['rollNo'].toString()) ?? 0;
        return rollA.compareTo(rollB);
      });
    } catch (e) {
      debugPrint('Error loading students: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading students: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }

    if (mounted) {
      setState(() => _isLoadingStudents = false);
    }
  }

  // Check if all subjects are completed
  Future<bool> _areAllSubjectsCompleted() async {
    if (_selectedExam == null) return false;

    final examDoc =
    await FirebaseFirestore.instance
        .collection('schools')
        .doc(AppConfig.schoolId)
        .collection('exams')
        .doc(_selectedExam)
        .get();

    if (!examDoc.exists) return false;

    final examData = examDoc.data()!;
    final totalSubjects = (examData['subjects'] as List).length;
    final completedSubjects =
        (examData['completedSubjects'] as List?)?.length ?? 0;

    return completedSubjects >= totalSubjects;
  }

  // Publish final results after all subjects are entered
  Future<void> _publishFinalResults() async {
    if (_selectedExam == null || _isPublishing) return;
    setState(() => _isPublishing = true);

    try {
      final firestore = FirebaseFirestore.instance;
      final school = firestore.collection('schools').doc(AppConfig.schoolId);
      final examRef = school.collection('exams').doc(_selectedExam);
      final examSnapshot = await examRef.get();

      if (!examSnapshot.exists) throw Exception('Exam not found.');

      final examData = examSnapshot.data()!;
      final subjects = List<String>.from(examData['subjects'] ?? []);
      final examName =
      (examData['examName'] ?? examData['name'] ?? 'Exam').toString();

      if (subjects.isEmpty) throw Exception('No subjects found for this exam.');

      final studentsSnapshot = await school
          .collection('students')
          .where('class', isEqualTo: _selectedClass)
          .get();

      final matchingStudents = studentsSnapshot.docs.where((doc) {
        return (doc.data()['section'] ?? '').toString() ==
            (_selectedSection ?? '');
      }).toList();

      if (matchingStudents.isEmpty) {
        throw Exception('No students found for this class and section.');
      }

      final allMarks = <String, Map<String, dynamic>>{};
      for (final subject in subjects) {
        final marksSnapshot = await school
            .collection('exam_results')
            .where('examId', isEqualTo: _selectedExam)
            .where('subject', isEqualTo: subject)
            .get();

        for (final doc in marksSnapshot.docs) {
          final data = doc.data();
          final studentId = data['studentId']?.toString();
          if (studentId == null ||
              !matchingStudents.any((student) => student.id == studentId)) {
            continue;
          }
          allMarks.putIfAbsent(studentId, () => {});
          allMarks[studentId]![subject] = data;
        }
      }

      final incompleteStudents = <String>[];
      for (final studentDoc in matchingStudents) {
        final marks = allMarks[studentDoc.id] ?? {};
        if (!subjects.every((subject) => marks.containsKey(subject))) {
          incompleteStudents.add(
            (studentDoc.data()['name'] ?? studentDoc.id).toString(),
          );
        }
      }

      if (incompleteStudents.isNotEmpty) {
        throw Exception(
          'Marks are incomplete for: ${incompleteStudents.join(', ')}',
        );
      }

      Future<void> publishInBatches(
          QuerySnapshot<Map<String, dynamic>> snapshot,
          ) async {
        const batchLimit = 450;
        for (var start = 0; start < snapshot.docs.length; start += batchLimit) {
          final end = (start + batchLimit < snapshot.docs.length)
              ? start + batchLimit
              : snapshot.docs.length;
          final batch = firestore.batch();
          for (final doc in snapshot.docs.sublist(start, end)) {
            batch.update(doc.reference, {
              'status': 'published',
              'publishedAt': FieldValue.serverTimestamp(),
            });
          }
          await batch.commit();
        }
      }

      final resultDocs = await school
          .collection('exam_results')
          .where('examId', isEqualTo: _selectedExam)
          .get();
      await publishInBatches(resultDocs);

      final reportDocs = await school
          .collection('report_cards')
          .where('examId', isEqualTo: _selectedExam)
          .get();
      await publishInBatches(reportDocs);

      await examRef.update({
        'status': 'published',
        'publishedAt': FieldValue.serverTimestamp(),
      });

      await _sendFinalResultNotifications(allMarks, examName: examName);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Results published successfully! Parents can now view them.'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Error publishing final results: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to publish results: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPublishing = false);
    }
  }

  // Send final result notifications to parents
  Future<void> _sendFinalResultNotifications(
      Map<String, Map<String, dynamic>> allMarks, {
        required String examName,
      }) async {
    int notificationCount = 0;

    for (var entry in allMarks.entries) {
      final studentId = entry.key;
      final subjectMarks = entry.value;

      final studentDoc =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('students')
          .doc(studentId)
          .get();

      final parentUid =
      studentDoc.data()?['parentUID']; // Capital UID to match Firestore
      final studentName = studentDoc.data()?['name'] ?? 'Student';
      final rollNo = studentDoc.data()?['rollNo']?.toString() ?? 'N/A';

      if (parentUid == null || parentUid.isEmpty) {
        print('❌ No parent UID for student: $studentName');
        continue;
      }

      // Calculate total marks
      int totalObtained = 0;
      int totalMax = 0;

      for (var mark in subjectMarks.values) {
        totalObtained += (mark['marksObtained'] as int?) ?? 0;
        totalMax += (mark['maxMarks'] as int?) ?? 0;
      }

      final percentage = totalMax > 0 ? (totalObtained / totalMax) * 100.0 : 0;
      final grade = _calculateGrade(percentage);
      final percentageFormatted = percentage.toStringAsFixed(1);
      final gradeEmoji = _getGradeEmoji(grade);

      final notificationTitle = "📊 Final Exam Results Published";
      final notificationBody =
          "$studentName (Roll No: $rollNo) - $examName\n"
          "Total: $totalObtained/$totalMax ($percentageFormatted%) $gradeEmoji ($grade)";

      // Send push notification
      await NotificationService.sendToUser(
        userId: parentUid,
        title: notificationTitle,
        body: notificationBody,
        type: 'result',
        data: {
          'examId': _selectedExam,
          'examName': examName,
          'studentId': studentId,
          'studentName': studentName,
          'totalObtained': totalObtained,
          'totalMax': totalMax,
          'percentage': percentage,
          'grade': grade,
        },
      );

      // Create in-app notification
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('notifications')
          .add({
        'studentId': studentId,
        'title': notificationTitle,
        'message':
        "Your child $studentName scored $totalObtained/$totalMax ($percentageFormatted%) in $examName. Grade: $grade",
        'type': 'result',
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
        'deletedFor': [],
        'senderUid': FirebaseAuth.instance.currentUser?.uid,
        'senderRole': 'teacher',
        'senderName': FirebaseAuth.instance.currentUser?.displayName ?? 'Teacher',
        'visibilityDays': _visibilityDays,
        'expiresAt': Timestamp.fromDate(DateTime.now().add(Duration(days: _visibilityDays))),
        'isDeleted': false,
        'additionalData': {
          'examId': _selectedExam,
          'examName': examName,
          'totalObtained': totalObtained,
          'totalMax': totalMax,
          'percentage': percentage,
          'grade': grade,
        },
      });

      notificationCount++;
      print('✅ Final result notification sent to parent of $studentName');
    }

    print('✅ Sent $notificationCount final result notifications');
  }

  Future<void> _saveMarks() async {
    if (_selectedExam == null || _selectedSubject == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select exam and subject first')),
      );
      return;
    }

    if (_isSaving) return;
    setState(() => _isSaving = true);

    try {
      final examRef = FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('exams')
          .doc(_selectedExam);
      final examSnapshot = await examRef.get();
      if (!examSnapshot.exists) throw Exception('Exam not found');

      final examData = examSnapshot.data()!;
      final subjects = List<String>.from(examData['subjects'] ?? const []);
      final rawMaxMarks = List<dynamic>.from(examData['maxMarks'] ?? const []);
      final subjectIndex = subjects.indexOf(_selectedSubject!);
      if (subjectIndex < 0) throw Exception('Selected subject is not in this exam.');
      final maxMark = subjectIndex < rawMaxMarks.length
          ? (rawMaxMarks[subjectIndex] as num).toDouble()
          : 100.0;
      if (maxMark <= 0) throw Exception('Maximum marks must be greater than zero.');

      final examName = (examData['examName'] ?? examData['name'] ?? 'Exam').toString();
      final academicYear = (examData['academicYear'] ??
          examData['academic_year'] ?? examData['year'] ?? '2026-2027')
          .toString();
      final teacherUid = FirebaseAuth.instance.currentUser?.uid;
      if (teacherUid == null) throw Exception('Please sign in again.');

      int savedCount = 0;
      final invalidStudents = <String>[];
      for (final student in _students) {
        final studentId = student['id'].toString();
        final marksText = _marksControllers[studentId]?.text.trim() ?? '';
        if (marksText.isEmpty) continue;
        final marksObtained = double.tryParse(marksText);
        if (marksObtained == null || marksObtained < 0 || marksObtained > maxMark) {
          invalidStudents.add(student['name'].toString());
          continue;
        }

        final remarks = _remarksControllers[studentId]?.text.trim() ?? '';
        final studentDoc = await FirebaseFirestore.instance
            .collection('schools')
            .doc(AppConfig.schoolId)
            .collection('students')
            .doc(studentId)
            .get();
        final studentData = studentDoc.data() ?? <String, dynamic>{};

        // Keep the existing exam_results record for the exam/marks screens.
        final existing = await FirebaseFirestore.instance
            .collection('schools')
            .doc(AppConfig.schoolId)
            .collection('exam_results')
            .where('examId', isEqualTo: _selectedExam)
            .where('subject', isEqualTo: _selectedSubject)
            .where('studentId', isEqualTo: studentId)
            .limit(1)
            .get();
        final resultRef = existing.docs.isNotEmpty
            ? existing.docs.first.reference
            : FirebaseFirestore.instance
            .collection('schools')
            .doc(AppConfig.schoolId)
            .collection('exam_results')
            .doc('${_selectedExam}_${_selectedSubject}_$studentId');

        final percentage = marksObtained / maxMark * 100;
        final resultData = <String, dynamic>{
          'examId': _selectedExam,
          'examName': examName,
          'academicYear': academicYear,
          'studentId': studentId,
          'studentName': student['name'],
          'rollNo': student['rollNo'],
          'className': _selectedClass ?? '',
          'section': _selectedSection ?? '',
          'subject': _selectedSubject,
          'marksObtained': marksObtained,
          'maxMarks': maxMark,
          'percentage': percentage,
          'grade': _calculateGrade(percentage),
          'remarks': remarks,
          'uploadedBy': teacherUid,
          'uploadedByRole': 'teacher',
          'status': 'draft',
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (existing.docs.isEmpty) resultData['uploadedAt'] = FieldValue.serverTimestamp();
        await resultRef.set(resultData, SetOptions(merge: true));

        // Synchronize the same subject into the unified parent-facing report.
        await ReportCardSyncService.upsertSubjectMarks(
          studentId: studentId,
          studentName: (studentData['name'] ?? student['name'] ?? 'Student').toString(),
          className: (studentData['class'] ?? _selectedClass ?? '').toString(),
          section: (studentData['section'] ?? _selectedSection ?? '').toString(),
          examId: _selectedExam!,
          examName: examName,
          academicYear: academicYear,
          subjectName: _selectedSubject!,
          maxMarks: maxMark,
          obtainedMarks: marksObtained,
          allExamSubjects: subjects,
          teacherId: teacherUid,
          remarks: remarks,
        );
        savedCount++;
      }

      final currentExam = await examRef.get();
      final completedSubjects = List<String>.from(
          currentExam.data()?['completedSubjects'] ?? const []);
      if (!completedSubjects.contains(_selectedSubject)) {
        await examRef.update({
          'completedSubjects': FieldValue.arrayUnion([_selectedSubject]),
          'marksEntered': completedSubjects.length + 1,
        });
      }

      if (!mounted) return;
      final message = invalidStudents.isEmpty
          ? '$savedCount marks saved and synchronized to Report Cards.'
          : '$savedCount saved. Invalid marks for: ${invalidStudents.join(', ')}';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: invalidStudents.isEmpty ? Colors.green : Colors.orange,
        ),
      );
      await _loadStudents();
    } catch (e) {
      debugPrint('Error saving/synchronizing marks: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to save marks: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String _getGradeEmoji(String grade) {
    switch (grade) {
      case 'A+':
        return 'Outstanding';
      case 'A':
        return 'Excellent';
      case 'B':
        return 'Very Good';
      case 'C':
        return 'Good';
      case 'D':
        return 'Average';
      default:
        return 'Keep Trying';
    }
  }

  String _calculateGrade(num percentage) {
    if (percentage >= 90.0) return 'A+';
    if (percentage >= 80.0) return 'A';
    if (percentage >= 70.0) return 'B';
    if (percentage >= 60.0) return 'C';
    if (percentage >= 50.0) return 'D';
    return 'F';
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: const Text('Upload Exam Marks'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              if (_selectedSubject != null && _selectedExam != null) {
                _loadStudents();
              } else if (_selectedClass != null) {
                _loadExams();
              }
            },
          ),
        ],
      ),
      body:
      _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildClassSelector(),
            const SizedBox(height: 16),
            if (_selectedClass != null) _buildSectionSelector(),
            const SizedBox(height: 16),
            if (_selectedSection != null) _buildExamSelector(),
            const SizedBox(height: 16),
            if (_selectedExam != null) _buildSubjectSelector(),
            const SizedBox(height: 24),
            if (_selectedSubject != null &&
                _students.isNotEmpty &&
                !_isLoadingStudents)
              _buildMarksTable(),
            if (_isLoadingStudents)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            const SizedBox(height: 24),
            if (_selectedSubject != null &&
                _students.isNotEmpty &&
                !_isLoadingStudents)
              _buildSaveButton(),
            if (_selectedExam != null && !_isLoadingStudents)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Result notification visibility',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                        DropdownButtonFormField<int>(
                          value: _visibilityDays,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.visibility_outlined),
                          ),
                          items: const [
                            DropdownMenuItem(value: 7, child: Text('7 Days')),
                            DropdownMenuItem(value: 15, child: Text('15 Days')),
                            DropdownMenuItem(value: 30, child: Text('30 Days')),
                          ],
                          onChanged: _isPublishing ? null : (value) {
                            if (value != null) setState(() => _visibilityDays = value);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            // Publish Final Results Button (appears when all subjects completed)
            if (_selectedExam != null && !_isLoadingStudents)
              FutureBuilder<bool>(
                future: _areAllSubjectsCompleted(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const SizedBox();
                  }
                  final allCompleted = snapshot.data == true;
                  if (allCompleted) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed:
                          _isPublishing
                              ? null
                              : _publishFinalResults,
                          icon:
                          _isPublishing
                              ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                              : const Icon(Icons.send),
                          label: Text(
                            _isPublishing
                                ? "Publishing..."
                                : "📢 Publish Final Results",
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.deepPurple,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                  return const SizedBox();
                },
              ),
            if (_selectedSubject != null &&
                _students.isEmpty &&
                !_isLoading &&
                !_isLoadingStudents)
              Container(
                padding: const EdgeInsets.all(32),
                decoration: _cardDecoration(),
                child: const Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.people_outline,
                        size: 48,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 12),
                      Text('No students found in this class/section'),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Rest of the UI methods (_buildClassSelector, _buildSectionSelector, etc.)
  // ... (keep all your existing UI methods)

  Widget _buildClassSelector() {
    if (_availableClasses.isEmpty && !_isLoading) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(),
        child: const Column(
          children: [
            Icon(Icons.error_outline, size: 48, color: Colors.orange),
            SizedBox(height: 12),
            Text('No classes assigned to you'),
            SizedBox(height: 8),
            Text(
              'Please contact the admin to assign classes',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Select Class',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _selectedClass,
            hint: const Text('Choose Class'),
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            items:
            _availableClasses.map<DropdownMenuItem<String>>((className) {
              return DropdownMenuItem<String>(
                value: className,
                child: Text(className),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                _selectedClass = value;
                _selectedSection = null;
                _selectedExam = null;
                _selectedSubject = null;
                _students.clear();
                _marksControllers.clear();
                _remarksControllers.clear();
                _exams.clear();
                _availableSections.clear();
              });
              if (value != null) {
                _loadExams();
                _loadSections();
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSectionSelector() {
    return FutureBuilder<QuerySnapshot>(
      future:
      FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('students')
          .where('class', isEqualTo: _selectedClass)
          .get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: _cardDecoration(),
            child: const Center(child: CircularProgressIndicator()),
          );
        }

        final sections =
        snapshot.data!.docs
            .map((doc) => doc['section'] as String)
            .where((section) => section != null && section.isNotEmpty)
            .toSet()
            .toList()
          ..sort();

        if (sections.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: _cardDecoration(),
            child: const Center(
              child: Text('No sections found for this class'),
            ),
          );
        }

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select Section',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _selectedSection,
                hint: const Text('Choose Section'),
                isExpanded: true,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                items:
                sections.map<DropdownMenuItem<String>>((section) {
                  return DropdownMenuItem<String>(
                    value: section,
                    child: Text('Section $section'),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedSection = value;
                    _selectedExam = null;
                    _selectedSubject = null;
                    _students.clear();
                    _marksControllers.clear();
                    _remarksControllers.clear();
                  });
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildExamSelector() {
    if (_isLoadingExams) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_exams.isEmpty && !_isLoadingExams) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(),
        child: const Center(child: Text('No exams available for this class')),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Select Exam',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _selectedExam,
            hint: const Text('Choose Exam'),
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            items:
            _exams.map<DropdownMenuItem<String>>((exam) {
              return DropdownMenuItem<String>(
                value: exam['id'] as String,
                child: Text('${exam['name']} (${exam['type']})'),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                _selectedExam = value;
                _selectedSubject = null;
                _students.clear();
                _marksControllers.clear();
                _remarksControllers.clear();
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSubjectSelector() {
    Map<String, dynamic>? exam;
    for (var e in _exams) {
      if (e['id'] == _selectedExam) {
        exam = e;
        break;
      }
    }

    if (exam == null) return const SizedBox.shrink();

    final subjects = exam['subjects'] as List<String>? ?? [];

    if (subjects.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardDecoration(),
        child: const Center(child: Text('No subjects found for this exam')),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Select Subject',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _selectedSubject,
            hint: const Text('Choose Subject'),
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            items:
            subjects.map<DropdownMenuItem<String>>((subject) {
              return DropdownMenuItem<String>(
                value: subject,
                child: Text(subject),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                _selectedSubject = value;
              });
              _loadStudents();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMarksTable() {
    int maxMark = 100;
    for (var exam in _exams) {
      if (exam['id'] == _selectedExam) {
        final subjects = exam['subjects'] as List<String>? ?? [];
        final maxMarks = exam['maxMarks'] as List<int>? ?? [];
        final subjectIndex = subjects.indexOf(_selectedSubject!);
        if (subjectIndex >= 0 && subjectIndex < maxMarks.length) {
          maxMark = maxMarks[subjectIndex];
        }
        break;
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Enter Marks',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Max Marks: $maxMark',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.blue,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Total: ${_students.length}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                SizedBox(
                  width: 60,
                  child: Text(
                    'Roll No',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Student Name',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                SizedBox(
                  width: 100,
                  child: Text(
                    'Marks',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Remarks',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _students.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final student = _students[index];
              final studentId = student['id'];
              final marksController = _marksControllers[studentId];
              final remarksController = _remarksControllers[studentId];

              return Container(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 60,
                      child: Text(
                        student['rollNo'].toString(),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        student['name'],
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                    SizedBox(
                      width: 100,
                      child: TextField(
                        controller: marksController,
                        decoration: InputDecoration(
                          hintText: '0-$maxMark',
                          border: const OutlineInputBorder(),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                        ),
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: remarksController,
                        decoration: const InputDecoration(
                          hintText: 'Optional',
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                        ),
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: Colors.blue),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Enter marks for each student. Grades (A+, A, B, C, D, F) will be calculated automatically based on percentage.',
                    style: TextStyle(fontSize: 11, color: Colors.blue),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: _isSaving ? null : _saveMarks,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.green,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child:
        _isSaving
            ? const SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Colors.white,
          ),
        )
            : const Text(
          'Save Marks',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }
}
