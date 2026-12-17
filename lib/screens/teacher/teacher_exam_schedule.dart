import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_upload_marks.dart';

import '../../app_config.dart';

class TeacherExamSchedulePage extends StatefulWidget {
  final VoidCallback? onBack;

  const TeacherExamSchedulePage({super.key, this.onBack});

  @override
  State<TeacherExamSchedulePage> createState() =>
      _TeacherExamSchedulePageState();
}

class _TeacherExamSchedulePageState extends State<TeacherExamSchedulePage> {
  static const Color _navy = Color(0xFF172B4D);
  static const Color _blue = Color(0xFF356AE6);
  static const Color _background = Color(0xFFF4F7FC);

  final DateFormat _dateFormat = DateFormat('dd MMM yyyy');

  List<String> _assignedClasses = [];
  List<Map<String, dynamic>> _exams = [];
  String? _selectedClass;
  String? _errorMessage;
  bool _isLoading = true;
  bool _isLoadingExams = false;

  @override
  void initState() {
    super.initState();
    _loadTeacherClasses();
  }

  void _backToDashboard() {
    if (widget.onBack != null) {
      widget.onBack!.call();
      return;
    }
    Navigator.of(context).maybePop();
  }

  Future<void> _loadTeacherClasses() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        _setPageError('Please sign in to view your exam schedule.');
        return;
      }

      final teacherQuery = await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('teachers')
          .where('uid', isEqualTo: user.uid)
          .limit(1)
          .get();

      if (!mounted) return;

      if (teacherQuery.docs.isEmpty) {
        _setPageError('Teacher profile not found. Please contact the admin.');
        return;
      }

      final teacherData = teacherQuery.docs.first.data();
      final rawClasses = teacherData['assignedClasses'] ??
          teacherData['classes'] ??
          teacherData['classAssignments'] ??
          [];

      final classes = <String>{};
      if (rawClasses is Iterable) {
        for (final item in rawClasses) {
          if (item is String && item.trim().isNotEmpty) {
            classes.add(item.trim());
          } else if (item is Map) {
            final value = item['className'] ?? item['class'];
            if (value != null && value.toString().trim().isNotEmpty) {
              classes.add(value.toString().trim());
            }
          }
        }
      }

      final sortedClasses = classes.toList()..sort();
      if (!mounted) return;

      setState(() {
        _assignedClasses = sortedClasses;
        _selectedClass =
        sortedClasses.isNotEmpty ? sortedClasses.first : null;
        _isLoading = false;
      });

      if (sortedClasses.isEmpty) {
        _setPageError('No classes have been assigned to you yet.');
        return;
      }

      await _loadExams();
    } catch (e, stackTrace) {
      debugPrint('Teacher classes load error: $e\n$stackTrace');
      _setPageError('Unable to load your assigned classes. Please try again.');
    } finally {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _setPageError(String message) {
    if (!mounted) return;
    setState(() {
      _errorMessage = message;
      _isLoading = false;
    });
  }

  Future<void> _loadExams() async {
    final selectedClass = _selectedClass;
    if (selectedClass == null || !mounted) return;

    setState(() {
      _isLoadingExams = true;
      _errorMessage = null;
    });

    try {
      QuerySnapshot<Map<String, dynamic>> snapshot;
      final collection = FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('exams');

      try {
        snapshot = await collection
            .where('className', isEqualTo: selectedClass)
            .orderBy('startDate')
            .get();
      } catch (e) {
        debugPrint('Ordered exam query failed; using fallback: $e');
        snapshot = await collection
            .where('className', isEqualTo: selectedClass)
            .get();
      }

      if (!mounted) return;

      final exams = snapshot.docs.map((doc) {
        final data = doc.data();
        return <String, dynamic>{
          'id': doc.id,
          'name': (data['examName'] ?? data['name'] ?? 'Untitled Exam')
              .toString(),
          'type': (data['examType'] ?? 'Regular').toString(),
          'startDate': data['startDate'],
          'endDate': data['endDate'],
          'subjects': _stringList(data['subjects']),
          'maxMarks': _intList(data['maxMarks']),
        };
      }).toList();

      exams.sort((a, b) {
        final aDate = _toDate(a['startDate']);
        final bDate = _toDate(b['startDate']);
        if (aDate == null && bDate == null) return 0;
        if (aDate == null) return 1;
        if (bDate == null) return -1;
        return aDate.compareTo(bDate);
      });

      setState(() {
        _exams = exams;
        _errorMessage = null;
      });
    } catch (e, stackTrace) {
      debugPrint('Exam schedule load error: $e\n$stackTrace');
      if (mounted) {
        setState(() {
          _exams = [];
          _errorMessage = 'Unable to load exams. Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _isLoadingExams = false);
    }
  }

  List<String> _stringList(dynamic value) {
    if (value is! Iterable) return [];
    return value.map((item) => item.toString()).toList();
  }

  List<int> _intList(dynamic value) {
    if (value is! Iterable) return [];
    return value
        .map((item) => item is num ? item.toInt() : int.tryParse('$item'))
        .whereType<int>()
        .toList();
  }

  DateTime? _toDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Future<void> _refreshData() async {
    await _loadTeacherClasses();
  }

  Future<void> _onClassChanged(String? value) async {
    if (value == null || value == _selectedClass) return;
    setState(() {
      _selectedClass = value;
      _exams = [];
    });
    await _loadExams();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _navy,
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: IconButton(
          tooltip: 'Back to Teacher Dashboard',
          onPressed: _backToDashboard,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Exam Schedule',
              style: TextStyle(
                color: _navy,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              'View exams for your assigned classes',
              style: TextStyle(color: Color(0xFF7B8798), fontSize: 11),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isLoading || _isLoadingExams ? null : _refreshData,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _blue))
          : _errorMessage != null && _assignedClasses.isEmpty
          ? _pageError()
          : _assignedClasses.isEmpty
          ? _emptyClasses()
          : Column(
        children: [
          _summaryHeader(),
          _classSelector(),
          Expanded(child: _examContent()),
        ],
      ),
    );
  }

  Widget _summaryHeader() {
    final upcoming = _exams.where((exam) {
      final start = _toDate(exam['startDate']);
      return start != null && start.isAfter(DateTime.now());
    }).length;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF244B9B), Color(0xFF3978E8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _blue.withOpacity(0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'YOUR EXAM OVERVIEW',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _selectedClass ?? 'Select class',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Stay prepared and keep track of assessments.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _overviewMetric('${_exams.length}', 'Total exams'),
          const SizedBox(width: 10),
          _overviewMetric('$upcoming', 'Upcoming'),
        ],
      ),
    );
  }

  Widget _overviewMetric(String value, String label) {
    return Container(
      constraints: const BoxConstraints(minWidth: 66),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 9)),
        ],
      ),
    );
  }

  Widget _classSelector() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8EDF5)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF0FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.class_rounded, color: _blue),
          ),
          const SizedBox(width: 12),
          const Expanded(
            flex: 2,
            child: Text(
              'Select class',
              style: TextStyle(
                color: _navy,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: DropdownButtonFormField<String>(
              value: _selectedClass,
              isExpanded: true,
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFFF7F9FC),
                contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(11),
                  borderSide: BorderSide.none,
                ),
              ),
              items: _assignedClasses
                  .map(
                    (className) => DropdownMenuItem<String>(
                  value: className,
                  child: Text(
                    className,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _navy,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              )
                  .toList(),
              onChanged: _isLoadingExams ? null : _onClassChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _examContent() {
    if (_isLoadingExams) {
      return const Center(child: CircularProgressIndicator(color: _blue));
    }

    if (_errorMessage != null) return _pageError();

    if (_exams.isEmpty) {
      return _emptyExams();
    }

    return RefreshIndicator(
      onRefresh: _refreshData,
      color: _blue,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: _exams.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _examCard(_exams[index]),
      ),
    );
  }

  Widget _examCard(Map<String, dynamic> exam) {
    final startDate = _toDate(exam['startDate']);
    final endDate = _toDate(exam['endDate']);
    final subjects = exam['subjects'] as List<String>;
    final maxMarks = exam['maxMarks'] as List<int>;

    final now = DateTime.now();
    final isUpcoming = startDate != null && startDate.isAfter(now);
    final isOngoing = startDate != null &&
        endDate != null &&
        !startDate.isAfter(now) &&
        !endDate.isBefore(now);
    final isCompleted = endDate != null && endDate.isBefore(now);

    final status = isOngoing
        ? 'ONGOING'
        : isUpcoming
        ? 'UPCOMING'
        : isCompleted
        ? 'COMPLETED'
        : 'SCHEDULED';
    final statusColor = isOngoing
        ? const Color(0xFF15966A)
        : isUpcoming
        ? const Color(0xFFDA8A18)
        : isCompleted
        ? const Color(0xFF7B8798)
        : _blue;
    final statusIcon = isOngoing
        ? Icons.play_circle_outline_rounded
        : isUpcoming
        ? Icons.schedule_rounded
        : isCompleted
        ? Icons.check_circle_outline_rounded
        : Icons.event_note_rounded;

    final daysUntil = isUpcoming && startDate != null
        ? startDate.difference(now).inDays
        : 0;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE8EDF5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.025),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
          childrenPadding: const EdgeInsets.fromLTRB(15, 0, 15, 16),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(statusIcon, color: statusColor),
          ),
          title: Text(
            exam['name'] as String,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _navy,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              exam['type'] as String,
              style: const TextStyle(color: Color(0xFF7B8798), fontSize: 12),
            ),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              if (isUpcoming && daysUntil > 0) ...[
                const SizedBox(height: 5),
                Text(
                  '$daysUntil day${daysUntil == 1 ? '' : 's'} left',
                  style: const TextStyle(
                    color: Color(0xFF9A6A20),
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          children: [
            const Divider(height: 1, color: Color(0xFFEEF1F6)),
            const SizedBox(height: 13),
            _detailRow(
              Icons.calendar_month_rounded,
              'Exam period',
              startDate == null || endDate == null
                  ? 'Date not available'
                  : '${_dateFormat.format(startDate)} - ${_dateFormat.format(endDate)}',
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                const Text(
                  'Subjects',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  '${subjects.length} subject${subjects.length == 1 ? '' : 's'}',
                  style: const TextStyle(
                    color: Color(0xFF8994A5),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (subjects.isEmpty)
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'No subjects listed for this exam.',
                  style: TextStyle(color: Color(0xFF8994A5), fontSize: 12),
                ),
              )
            else
              ...List.generate(subjects.length, (index) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: _blue,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          subjects[index],
                          style: const TextStyle(
                            color: Color(0xFF344054),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (index < maxMarks.length)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F4F9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Max: ${maxMarks[index]}',
                            style: const TextStyle(
                              color: Color(0xFF667085),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              }),
            if (!isCompleted) ...[
              const SizedBox(height: 15),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _navigateToMarksEntry(exam),
                  icon: const Icon(Icons.edit_note_rounded, size: 19),
                  label: const Text('Enter Marks'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _blue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        const SizedBox(width: 2),
        Icon(icon, size: 17, color: _blue),
        const SizedBox(width: 9),
        Text(
          '$label: ',
          style: const TextStyle(
            color: Color(0xFF667085),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: _navy,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _pageError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(
                color: Color(0xFFFFEEEE),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                color: Color(0xFFD9534F),
                size: 35,
              ),
            ),
            const SizedBox(height: 17),
            const Text(
              'Unable to load exam schedule',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _navy,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'Something went wrong. Please try again.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF7B8798),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _refreshData,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _blue,
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyClasses() {
    return _emptyState(
      icon: Icons.class_outlined,
      title: 'No classes assigned',
      message: 'Your assigned classes will appear here once the admin adds them.',
      buttonLabel: 'Refresh',
    );
  }

  Widget _emptyExams() {
    return _emptyState(
      icon: Icons.event_available_rounded,
      title: 'No exams scheduled',
      message: 'There are currently no exams for $_selectedClass.',
      buttonLabel: 'Refresh',
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String message,
    required String buttonLabel,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(
                color: Color(0xFFEAF0FF),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: _blue, size: 34),
            ),
            const SizedBox(height: 17),
            Text(
              title,
              style: const TextStyle(
                color: _navy,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF7B8798),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: _refreshData,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(buttonLabel),
              style: OutlinedButton.styleFrom(
                foregroundColor: _blue,
                side: const BorderSide(color: _blue),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToMarksEntry(Map<String, dynamic> exam) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TeacherUploadMarksPage(
          selectedClass: _selectedClass,
          examId: exam['id'] as String,
          subject: null,
        ),
      ),
    );
  }
}
