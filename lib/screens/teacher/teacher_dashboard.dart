// lib/screens/teacher/teacher_dashboard.dart
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:schoolprojectjan/app_config.dart';
import 'package:schoolprojectjan/screens/sent_dashboard_updates_page.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_exam_schedule.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_notice_view_page.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_upload_marks.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_report_card_page.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_report_cards_overview_page.dart';
import 'package:schoolprojectjan/screens/teacher/bulk_report_cards_page.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_homework_dashboard.dart';
import 'select_class_attendance_page.dart';
import 'attendance_report_page.dart';
import 'teacher_homework_post_page.dart';

// ✅ NEW: Import leave pages
import 'teacher_leave_application.dart';
import 'teacher_leave_history.dart';

class TeacherDashboard extends StatefulWidget {
  const TeacherDashboard({super.key});

  @override
  State<TeacherDashboard> createState() => TeacherDashboardState();
}

class TeacherDashboardState extends State<TeacherDashboard> {
  String? _teacherName;
  Map<String, dynamic> _teacherData = {};
  int _todayClasses = 0;
  int _totalStudents = 0;
  int _pendingSubmissions = 0;
  int _pendingLeaveRequests = 0; // ✅ NEW: For leave badge
  List<Map<String, dynamic>> _todaySchedule = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _timetableSubscription;
  List<Map<String, dynamic>> _assignedClasses = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTeacherData();
    _loadTodaySchedule();
    _listenToTeacherTimetable();
    _loadPendingSubmissions();
    _loadPendingLeaveRequests(); // ✅ NEW: Load pending leaves
  }

  @override
  void dispose() {
    _timetableSubscription?.cancel();
    super.dispose();
  }

  // Load pending leave requests from the same school-scoped collection
  // used by TeacherLeaveApplication:
  // schools/{schoolId}/leave_requests
  Future<void> _loadPendingLeaveRequests() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _pendingLeaveRequests = 0);
      return;
    }

    try {
      final leaveSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('leave_requests')
          .where('teacherId', isEqualTo: user.uid)
          .where('status', isEqualTo: 'pending')
          .get();

      if (!mounted) return;
      setState(() {
        _pendingLeaveRequests = leaveSnapshot.docs.length;
      });
    } on FirebaseException catch (e) {
      debugPrint(
        'Firestore error loading pending teacher leave requests: '
            '${e.code} ${e.message}',
      );
    } catch (e) {
      debugPrint('Error loading pending teacher leave requests: $e');
    }
  }

  Future<void> _loadTeacherData() async {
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
        final data = teacherDoc.docs.first.data();
        if (!mounted) return;
        setState(() {
          _teacherData = Map<String, dynamic>.from(data);
          _teacherName = data['name'] ?? "Teacher";
          _assignedClasses = List<Map<String, dynamic>>.from(
            data['assignedClasses'] ?? [],
          );
        });

        int totalStudents = 0;
        for (var classInfo in _assignedClasses) {
          final studentsSnapshot =
          await FirebaseFirestore.instance
              .collection('schools')
              .doc(AppConfig.schoolId)
              .collection('students')
              .where('class', isEqualTo: classInfo['className'])
              .where('section', isEqualTo: classInfo['section'])
              .get();
          totalStudents += studentsSnapshot.docs.length;
        }

        setState(() {
          _totalStudents = totalStudents;
        });
      }
    } catch (e) {
      debugPrint('Error loading teacher: $e');
    }

    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _loadPendingSubmissions() async {
    try {
      final teacherUid = FirebaseAuth.instance.currentUser!.uid;

      final homeworkSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('homework')
          .where('teacherId', isEqualTo: teacherUid)
          .where('isActive', isEqualTo: true)
          .get();

      int pending = 0;

      for (var doc in homeworkSnapshot.docs) {
        final data = doc.data();
        final className = data['className'] ?? '';
        final section = data['section'] ?? '';

        final studentsSnapshot =
        await FirebaseFirestore.instance
            .collection('schools')
            .doc(AppConfig.schoolId)
            .collection('students')
            .where('class', isEqualTo: className)
            .where('section', isEqualTo: section)
            .get();

        final totalStudents = studentsSnapshot.docs.length;
        final submittedBy = List<String>.from(data['submittedBy'] ?? []);
        final pendingCount = totalStudents - submittedBy.length;
        pending += pendingCount;
      }

      setState(() {
        _pendingSubmissions = pending;
      });
    } catch (e) {
      debugPrint('Error loading pending submissions: $e');
    }
  }

  Future<void> _loadTodaySchedule() async {
    final teacherUid = FirebaseAuth.instance.currentUser?.uid;
    if (teacherUid == null) {
      if (mounted) {
        setState(() {
          _todaySchedule = [];
          _todayClasses = 0;
        });
      }
      return;
    }

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('teacher_timetable')
          .doc(teacherUid)
          .collection('entries')
          .get();

      if (!mounted) return;
      _applyTodaySchedule(snapshot.docs);
    } catch (e) {
      debugPrint('Error loading teacher timetable: $e');
    }
  }

  void _listenToTeacherTimetable() {
    final teacherUid = FirebaseAuth.instance.currentUser?.uid;
    if (teacherUid == null) return;

    _timetableSubscription?.cancel();
    _timetableSubscription = FirebaseFirestore.instance
        .collection('schools')
        .doc(AppConfig.schoolId)
        .collection('teacher_timetable')
        .doc(teacherUid)
        .collection('entries')
        .snapshots()
        .listen(
          (snapshot) {
        if (!mounted) return;
        _applyTodaySchedule(snapshot.docs);
      },
      onError: (Object error) {
        debugPrint('Error listening to teacher timetable: $error');
      },
    );
  }

  void _applyTodaySchedule(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
      ) {
    final today = DateFormat('EEEE').format(DateTime.now()).toLowerCase();
    final schedule = docs
        .map((doc) => doc.data())
        .where(
          (data) => (data['day'] ?? '').toString().toLowerCase() == today,
    )
        .map((data) {
      final className = (data['class'] ?? data['className'] ?? '').toString();
      final section = (data['section'] ?? '').toString();
      final period = data['period']?.toString() ?? '';
      final start = (data['startTime'] ?? '').toString();
      final end = (data['endTime'] ?? '').toString();
      final timeLabel = start.isNotEmpty || end.isNotEmpty
          ? '$start - $end'
          : 'Period $period';

      return <String, dynamic>{
        'period': int.tryParse(period) ?? 999,
        'time': timeLabel,
        'subject': (data['subject'] ?? '').toString(),
        'class': section.isEmpty || section == 'NA'
            ? className
            : '$className - $section',
      };
    })
        .toList()
      ..sort(
            (a, b) => (a['period'] as int).compareTo(b['period'] as int),
      );

    if (!mounted) return;
    setState(() {
      _todaySchedule = schedule;
      _todayClasses = schedule.length;
    });
  }

  Future<void> _logout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (dialogContext) => AlertDialog(
        title: const Text('Confirm Logout'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (shouldLogout != true || !mounted) return;

    try {
      await FirebaseAuth.instance.signOut();
      if (!mounted) return;
      Navigator.of(
        context,
        rootNavigator: true,
      ).pushNamedAndRemoveUntil('/login', (route) => false);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Logout failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// Opens student leave requests from the Teacher Dashboard app bar.
  void showStudentLeaveRequests() {
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.78,
            minChildSize: 0.45,
            maxChildSize: 0.95,
            builder: (context, scrollController) => Container(
              decoration: const BoxDecoration(
                color: Color(0xFFF5F6FA),
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: SingleChildScrollView(
                controller: scrollController,
                padding: const EdgeInsets.all(16),
                child: _buildStudentLeaveRequestsCard(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStudentLeaveRequestsCard() {
    final teacherUid = FirebaseAuth.instance.currentUser?.uid;

    if (teacherUid == null) {
      return const SizedBox.shrink();
    }

    final requestsQuery = FirebaseFirestore.instance
        .collection('schools')
        .doc(AppConfig.schoolId)
        .collection('student_leave_requests')
        .where('status', isEqualTo: 'pending');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.fact_check_outlined, color: Colors.deepOrange),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Student Leave Requests',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: requestsQuery.snapshots(),
                builder: (context, snapshot) {
                  final count = snapshot.data?.docs.length ?? 0;
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color:
                      count > 0
                          ? Colors.orange.shade100
                          : Colors.green.shade100,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$count Pending',
                      style: TextStyle(
                        color:
                        count > 0
                            ? Colors.deepOrange
                            : Colors.green.shade800,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: requestsQuery.snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Unable to load student leave requests. Check Firestore rules and indexes.',
                    style: TextStyle(color: Colors.red),
                  ),
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(18),
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              final docs =
              (snapshot.data?.docs ?? [])
                  .where(
                    (doc) =>
                doc.data()['teacherId']?.toString() == teacherUid,
              )
                  .toList()
                ..sort((a, b) {
                  final aTime = a.data()['submittedAt'];
                  final bTime = b.data()['submittedAt'];
                  if (aTime is Timestamp && bTime is Timestamp) {
                    return bTime.compareTo(aTime);
                  }
                  return 0;
                });
              if (docs.isEmpty) {
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.event_available, size: 30, color: Colors.grey),
                      SizedBox(height: 8),
                      Text(
                        'No pending student leave requests',
                        style: TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                );
              }

              return Column(
                children:
                docs.map((doc) {
                  final data = doc.data();
                  final studentName =
                      data['studentName']?.toString() ?? 'Student';
                  final className =
                      '${data['className'] ?? ''} - ${data['section'] ?? ''}';
                  final reason =
                      data['reason']?.toString() ?? 'No reason given';
                  final fromDate = data['fromDate']?.toString() ?? '';
                  final toDate = data['toDate']?.toString() ?? '';

                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    elevation: 0,
                    color: Colors.grey.shade50,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            studentName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            className,
                            style: TextStyle(
                              color: Colors.grey.shade700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text('Reason: $reason'),
                          if (fromDate.isNotEmpty || toDate.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Leave: $fromDate${toDate.isNotEmpty ? ' to $toDate' : ''}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed:
                                      () => _updateStudentLeaveStatus(
                                    doc.reference,
                                    'rejected',
                                  ),
                                  icon: const Icon(Icons.close, size: 16),
                                  label: const Text('Reject'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed:
                                      () => _updateStudentLeaveStatus(
                                    doc.reference,
                                    'approved',
                                  ),
                                  icon: const Icon(Icons.check, size: 16),
                                  label: const Text('Approve'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green,
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _updateStudentLeaveStatus(
      DocumentReference<Map<String, dynamic>> requestRef,
      String status,
      ) async {
    try {
      await requestRef.update({
        'status': status,
        'reviewedAt': FieldValue.serverTimestamp(),
        'reviewedBy': FirebaseAuth.instance.currentUser?.uid,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status == 'approved'
                ? 'Student leave request approved.'
                : 'Student leave request rejected.',
          ),
          backgroundColor: status == 'approved' ? Colors.green : Colors.orange,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not update request: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _navigateToMyTimetable() {
    final teacherUid = FirebaseAuth.instance.currentUser?.uid;
    if (teacherUid == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherMyTimetablePage(
          schoolId: AppConfig.schoolId,
          teacherId: teacherUid,
        ),
      ),
    );
  }

  void _navigateToAttendance() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SelectClassAttendancePage(schoolId: AppConfig.schoolId),
      ),
    );
  }

  void _navigateToAttendanceReport() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AttendanceReportPage(schoolId: AppConfig.schoolId),
      ),
    );
  }

  void _navigateToHomeworkDashboard() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TeacherHomeworkDashboard()),
    ).then((_) {
      _loadPendingSubmissions();
    });
  }

  void _navigateToPostHomework() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TeacherHomeworkPostPage()),
    ).then((_) {
      _loadPendingSubmissions();
    });
  }

  // ✅ NEW: Navigate to Leave Application
  void _navigateToLeaveApplication() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TeacherLeaveApplication()),
    ).then((_) {
      _loadPendingLeaveRequests();
    });
  }

  // ✅ NEW: Navigate to Leave History
  void _navigateToLeaveHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TeacherLeaveHistory()),
    ).then((_) {
      _loadPendingLeaveRequests();
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = DateFormat('EEEE, dd MMMM yyyy').format(DateTime.now());

    return RefreshIndicator(
      onRefresh: () async {
        await _loadTeacherData();
        await _loadTodaySchedule();
        await _loadPendingSubmissions();
        await _loadPendingLeaveRequests();
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child:
        _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSentUpdatesShortcut(),
            const SizedBox(height: 14),
            _buildHeaderCard(today),
            const SizedBox(height: 16),
            _buildMyTimetableShortcut(),
            const SizedBox(height: 20),
            _buildTodaySchedule(),
            const SizedBox(height: 20),
            _buildAttendanceSummaryCard(),
            const SizedBox(height: 20),
            _buildHomeworkSummaryCard(),
            const SizedBox(height: 20),
            _buildExamSummaryCard(),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildSentUpdatesShortcut() {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.outbox_outlined)),
        title: const Text('Sent Updates', style: TextStyle(fontWeight: FontWeight.bold)),
        subtitle: const Text('View and delete updates shared with parents and students'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => const SentDashboardUpdatesPage())),
      ),
    );
  }

  Widget _buildMyTimetableShortcut() {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: _navigateToMyTimetable,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.cyan.shade100),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.cyan.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.calendar_month_rounded,
                  color: Colors.cyan,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'My Timetable',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'View all periods assigned by the admin',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.cyan),
            ],
          ),
        ),
      ),
    );
  }

  // Attendance-related actions are grouped in one place.
  Widget _buildAttendanceSummaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.blue, Colors.indigo],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.25),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.fact_check,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Attendance Management',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Student Attendance',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _attendanceAction(
                  Icons.how_to_reg,
                  'Mark Attendance',
                  _navigateToAttendance,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _attendanceAction(
                  Icons.bar_chart,
                  'Attendance Reports',
                  _navigateToAttendanceReport,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _attendanceAction(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.16),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeworkSummaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.deepPurple, Colors.purple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.deepPurple.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.assignment,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  "Homework Management",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _pendingSubmissions > 0 ? Colors.red : Colors.green,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _pendingSubmissions > 0
                      ? "${_pendingSubmissions} Pending"
                      : "All Submitted",
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _homeworkStat(
                  Icons.assignment,
                  "Post Homework",
                  Colors.white,
                  _navigateToPostHomework,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _homeworkStat(
                  Icons.assignment_turned_in,
                  "View Submissions",
                  Colors.white,
                  _navigateToHomeworkDashboard,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _homeworkStat(
                  Icons.grade,
                  "Grade",
                  Colors.white,
                  _navigateToHomeworkDashboard,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _homeworkStat(
      IconData icon,
      String label,
      Color color,
      VoidCallback onTap,
      ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.15),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 10),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // Exam-related actions are grouped in one place.
  Widget _buildExamSummaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.indigo, Colors.blue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.25),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.school, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Exam Management',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Manage Exams',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _examAction(Icons.calendar_month, 'Exam Schedule', () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const TeacherExamSchedulePage(),
                    ),
                  );
                }),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _examAction(
                  Icons.assignment_turned_in,
                  'Upload Marks',
                      () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TeacherUploadMarksPage(),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _examAction(
                  Icons.person_outline,
                  'Individual Report',
                      () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TeacherReportCardPage(
                          assignedClasses: _assignedClasses,
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _examAction(
                  Icons.groups_outlined,
                  'Bulk Reports',
                      () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BulkReportCardsPage(
                          assignedClasses: _assignedClasses,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: _examAction(
              Icons.list_alt,
              'View All Report Cards',
                  () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const TeacherReportCardsOverviewPage(),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _examAction(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.16),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard(String today) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.green, Colors.teal],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.green.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Welcome, ${_teacherName ?? 'Teacher'}",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      today,
                      style: const TextStyle(color: Colors.white70, fontSize: 16),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              // Four columns on wider layouts; two columns on compact phones.
              final compact = constraints.maxWidth < 480;
              final columns = compact ? 2 : 4;
              final spacing = compact ? 16.0 : 20.0;
              final itemWidth =
                  (constraints.maxWidth - (spacing * (columns - 1))) /
                      columns;

              return Wrap(
                spacing: spacing,
                runSpacing: compact ? 12 : 14,
                alignment: WrapAlignment.start,
                children: [
                  SizedBox(
                    width: itemWidth,
                    child: _headerStat(
                      Icons.class_,
                      "Today's Classes",
                      _todayClasses.toString(),
                      compact: compact,
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _headerStat(
                      Icons.people,
                      "My Students",
                      _totalStudents.toString(),
                      compact: compact,
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _headerStat(
                      Icons.assignment,
                      "Classes",
                      _assignedClasses.length.toString(),
                      compact: compact,
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _headerStat(
                      Icons.event_note,
                      "Leave Requests",
                      _pendingLeaveRequests.toString(),
                      compact: compact,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _headerStat(
      IconData icon,
      String label,
      String value, {
        bool compact = false,
      }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: EdgeInsets.all(compact ? 14 : 16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(
            icon,
            color: Colors.white,
            size: compact ? 27 : 30,
          ),
        ),
        SizedBox(height: compact ? 7 : 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 26 : 29,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 5),
        SizedBox(
          width: double.infinity,
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            softWrap: true,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white70,
              fontSize: compact ? 14 : 15,
              height: 1.25,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActionGrid() {
    return GridView.count(
      crossAxisCount: 3, // ✅ Changed from 2 to 3
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.1,
      children: [
        _ActionCard(
          title: "Mark Attendance",
          icon: Icons.fact_check,
          color: Colors.purple,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder:
                    (_) =>
                    SelectClassAttendancePage(schoolId: AppConfig.schoolId),
              ),
            );
          },
        ),
        _ActionCard(
          title: "Attendance Report",
          icon: Icons.bar_chart,
          color: Colors.indigo,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder:
                    (_) => AttendanceReportPage(schoolId: AppConfig.schoolId),
              ),
            );
          },
        ),
        _ActionCard(
          title: "Post Homework",
          icon: Icons.menu_book,
          color: Colors.green,
          onTap: _navigateToPostHomework,
        ),
        _ActionCard(
          title: "Homework Dashboard",
          icon: Icons.assignment,
          color: Colors.deepPurple,
          onTap: _navigateToHomeworkDashboard,
        ),
        _ActionCard(
          title: "View Notices",
          icon: Icons.notifications_active,
          color: Colors.orange,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TeacherNoticeViewPage()),
            );
          },
        ),
        // ✅ NEW: Apply for Leave Button
        _ActionCard(
          title: "Apply Leave",
          icon: Icons.event_note,
          color: Colors.orange,
          onTap: _navigateToLeaveApplication,
        ),
        // ✅ NEW: Leave History Button
        _ActionCard(
          title: "Leave History",
          icon: Icons.history,
          color: Colors.brown,
          onTap: _navigateToLeaveHistory,
        ),
      ],
    );
  }

  Widget _buildTodaySchedule() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Today's Schedule",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        if (_todaySchedule.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Center(child: Text("No classes scheduled for today")),
          )
        else
          ..._todaySchedule.map(
                (classItem) => _scheduleTile(
              classItem['time']?.toString() ?? '',
              classItem['subject']?.toString() ?? '',
              classItem['class']?.toString() ?? '',
            ),
          ),
      ],
    );
  }

  Widget _scheduleTile(String time, String subject, String className) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: CircleAvatar(
          radius: 18,
          backgroundColor: Colors.green.shade100,
          child: Text(
            time.isEmpty
                ? "P"
                : (time.length > 2 ? time.substring(0, 2) : time),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.green.shade700,
            ),
          ),
        ),
        title: Text(
          subject,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          className,
          style: const TextStyle(fontSize: 12),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.access_time, size: 14, color: Colors.grey),
      ),
    );
  }
}

/// Action Card Widget
class _ActionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.3),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.white, size: 26),
            const Spacer(),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}


/// Displays all timetable periods assigned to the signed-in teacher by the admin.
class TeacherMyTimetablePage extends StatelessWidget {
  final String schoolId;
  final String teacherId;

  const TeacherMyTimetablePage({
    super.key,
    required this.schoolId,
    required this.teacherId,
  });

  static const List<String> _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final entriesStream = FirebaseFirestore.instance
        .collection('schools')
        .doc(schoolId)
        .collection('teacher_timetable')
        .doc(teacherId)
        .collection('entries')
        .snapshots();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: const Text(
          'My Timetable',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.cyan,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: entriesStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Unable to load your timetable. Please check your connection or contact the administrator.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];
          final entries = docs.map((doc) => doc.data()).toList()
            ..sort((a, b) {
              final dayA = _days.indexOf(
                (a['day'] ?? '').toString().trim().toLowerCase().replaceFirstMapped(
                  RegExp(r'^[a-z]'),
                      (m) => m[0]!.toUpperCase(),
                ),
              );
              final dayB = _days.indexOf(
                (b['day'] ?? '').toString().trim().toLowerCase().replaceFirstMapped(
                  RegExp(r'^[a-z]'),
                      (m) => m[0]!.toUpperCase(),
                ),
              );
              if (dayA != dayB) return dayA.compareTo(dayB);
              final periodA = int.tryParse('${a['period']}') ?? 999;
              final periodB = int.tryParse('${b['period']}') ?? 999;
              return periodA.compareTo(periodB);
            });

          if (entries.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.event_busy, size: 56, color: Colors.grey),
                    SizedBox(height: 12),
                    Text(
                      'No timetable assigned yet',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Your assigned periods will appear here.',
                      style: TextStyle(color: Colors.grey),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          final grouped = <String, List<Map<String, dynamic>>>{};
          for (final day in _days) {
            final dayEntries = entries.where(
                  (entry) =>
              (entry['day'] ?? '').toString().toLowerCase() ==
                  day.toLowerCase(),
            ).toList();
            if (dayEntries.isNotEmpty) grouped[day] = dayEntries;
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final day in _days)
                if (grouped.containsKey(day)) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 10),
                    child: Text(
                      day,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  for (final entry in grouped[day]!)
                    _buildPeriodCard(entry),
                  const SizedBox(height: 10),
                ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildPeriodCard(Map<String, dynamic> entry) {
    final period = entry['period']?.toString() ?? '-';
    final start = entry['startTime']?.toString() ?? '';
    final end = entry['endTime']?.toString() ?? '';
    final time = start.isNotEmpty || end.isNotEmpty
        ? '$start - $end'
        : 'Period $period';
    final className = (entry['class'] ?? entry['className'] ?? '').toString();
    final section = (entry['section'] ?? '').toString();
    final classLabel = section.isEmpty || section == 'NA'
        ? className
        : '$className - $section';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: Colors.cyan.shade50,
          child: Text(
            period,
            style: const TextStyle(
              color: Colors.cyan,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Text(
          (entry['subject'] ?? 'Subject').toString(),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text('$classLabel\n$time'),
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.schedule, color: Colors.cyan),
      ),
    );
  }
}