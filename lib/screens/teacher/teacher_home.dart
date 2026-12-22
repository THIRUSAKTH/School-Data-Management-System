import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:schoolprojectjan/app_config.dart';
import 'package:schoolprojectjan/screens/teacher/select_class_attendance_page.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_dashboard.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_exam_schedule.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_homework_post_page.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_leave_history.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_notice_view_page.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_view_timetable_page.dart';
import 'package:schoolprojectjan/screens/authentication_page/login_page.dart';

class TeacherHome extends StatefulWidget {
  const TeacherHome({super.key});

  @override
  State<TeacherHome> createState() => _TeacherHomeState();
}

class _TeacherHomeState extends State<TeacherHome> {
  int _index = 0;
  final GlobalKey<TeacherDashboardState> _dashboardKey =
      GlobalKey<TeacherDashboardState>();
  String? _teacherName;

  late final List<Widget> _pages;

  final List<String> _titles = const [
    'Teacher Dashboard',
    'Attendance',
    'Homework',
    'Timetable',
    'Exams',
  ];

  @override
  void initState() {
    super.initState();
    _loadTeacherName();

    _pages = [
      TeacherDashboard(key: _dashboardKey),
      SelectClassAttendancePage(
        schoolId: AppConfig.schoolId,
        onBackToDashboard: _goToDashboard,
      ),
      TeacherHomeworkPostPage(onBackToDashboard: _goToDashboard),
      TeacherViewTimetable(onBackToDashboard: _goToDashboard),
      TeacherExamSchedulePage(onBack: _goToDashboard),
    ];
  }

  Future<void> _loadTeacherName() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final snapshot =
          await FirebaseFirestore.instance
              .collection('schools')
              .doc(AppConfig.schoolId)
              .collection('teachers')
              .where('uid', isEqualTo: user.uid)
              .limit(1)
              .get();

      if (!mounted || snapshot.docs.isEmpty) return;

      final data = snapshot.docs.first.data();
      final firestoreName = data['name']?.toString().trim();

      if (firestoreName != null && firestoreName.isNotEmpty) {
        setState(() => _teacherName = firestoreName);
      }
    } catch (e) {
      debugPrint('Error loading teacher name for avatar: $e');
    }
  }

  Future<void> _openTeacherProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream:
                FirebaseFirestore.instance
                    .collection('schools')
                    .doc(AppConfig.schoolId)
                    .collection('teachers')
                    .where('uid', isEqualTo: user.uid)
                    .limit(1)
                    .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Unable to load teacher profile.'),
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              final data =
                  snapshot.data?.docs.isNotEmpty == true
                      ? snapshot.data!.docs.first.data()
                      : <String, dynamic>{};

              final name = data['name']?.toString() ?? 'Teacher';
              final initial =
                  name.trim().isNotEmpty
                      ? name.trim().substring(0, 1).toUpperCase()
                      : 'T';

              final assignments = _normaliseTeacherAssignments(
                data['assignedClasses'] ??
                    data['classes'] ??
                    data['classAssignments'],
              );
              final subjects = _normaliseSubjects(
                data['subjects'] ?? data['subject'],
              );
              final classTeacherClasses = _classTeacherAssignments(
                data,
                assignments,
              );
              final uniqueClasses =
                  assignments
                      .map(_assignmentClassLabel)
                      .where((value) => value.isNotEmpty)
                      .toSet()
                      .toList()
                    ..sort();
              final subjectWiseClasses = _subjectWiseClassSummary(assignments);
              final teacherType =
                  classTeacherClasses.isNotEmpty
                      ? (subjects.isNotEmpty
                          ? 'Class Teacher & Subject Teacher'
                          : 'Class Teacher')
                      : (subjects.isNotEmpty
                          ? 'Subject Teacher'
                          : 'Not assigned');

              return SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      const SizedBox(height: 20),
                      CircleAvatar(
                        radius: 38,
                        backgroundColor: Colors.teal.shade100,
                        child: Text(
                          initial,
                          style: TextStyle(
                            color: Colors.teal.shade800,
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 18),
                      _profileTile(
                        Icons.badge_outlined,
                        'Employee ID',
                        data['employeeId']?.toString() ??
                            data['teacherId']?.toString() ??
                            'Not available',
                      ),
                      _profileTile(
                        Icons.email_outlined,
                        'Email',
                        data['email']?.toString() ??
                            user.email ??
                            'Not available',
                      ),
                      _profileTile(
                        Icons.phone_outlined,
                        'Phone',
                        data['phone']?.toString() ??
                            data['phoneNumber']?.toString() ??
                            'Not available',
                      ),
                      _profileTile(
                        Icons.assignment_ind_outlined,
                        'Teacher Type',
                        teacherType,
                      ),
                      _profileTile(
                        Icons.school_outlined,
                        'Class Teacher Of',
                        classTeacherClasses.isEmpty
                            ? 'Not assigned'
                            : classTeacherClasses.join(', '),
                      ),
                      _profileTile(
                        Icons.menu_book_outlined,
                        'Subjects',
                        subjects.isEmpty
                            ? 'Not available'
                            : subjects.join(', '),
                      ),
                      _profileTile(
                        Icons.class_outlined,
                        'Total Assigned Classes',
                        '${uniqueClasses.length}',
                      ),
                      _profileTile(
                        Icons.meeting_room_outlined,
                        'Classes & Sections',
                        uniqueClasses.isEmpty
                            ? 'Not assigned'
                            : uniqueClasses.join(', '),
                      ),
                      _profileTile(
                        Icons.subject_outlined,
                        'Subject-wise Classes',
                        subjectWiseClasses.isEmpty
                            ? 'No subject-wise class assignments found'
                            : subjectWiseClasses.join('\n'),
                      ),
                      const SizedBox(height: 8),
                      Card(
                        elevation: 0,
                        color: Colors.teal.withOpacity(0.07),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListTile(
                          leading: const Icon(
                            Icons.event_note_rounded,
                            color: Colors.teal,
                          ),
                          title: const Text(
                            'My Leave',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Apply for leave and view your leave history',
                            style: TextStyle(fontSize: 12),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: Colors.teal,
                          ),
                          onTap: () {
                            // Keep the profile bottom sheet in the navigation stack.
                            // The leave page is pushed above it, so Back returns to the profile sheet.
                            Navigator.of(sheetContext).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const TeacherLeaveHistory(),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _confirmLogout(sheetContext),
                          icon: const Icon(Icons.logout),
                          label: const Text('Logout'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _confirmLogout(BuildContext sheetContext) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder:
          (dialogContext) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: const Row(
              children: [
                Icon(Icons.logout_rounded, color: Colors.red),
                SizedBox(width: 10),
                Text('Confirm Logout'),
              ],
            ),
            content: const Text(
              'Are you sure you want to log out of your teacher account?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Logout'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
    );

    if (shouldLogout != true || !mounted) return;

    // Close the profile bottom sheet only after the user confirms.
    if (Navigator.of(sheetContext).canPop()) {
      Navigator.of(sheetContext).pop();
    }

    try {
      await FirebaseAuth.instance.signOut();
      if (!mounted) return;

      // Show the Teacher sign-in page while keeping RoleSelectScreen underneath.
      // The LoginPage back arrow will pop back to role selection.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => LoginPage(role: 'Teacher')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to log out. Please try again. ($error)'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  List<Map<String, dynamic>> _normaliseTeacherAssignments(dynamic value) {
    if (value is! List) return <Map<String, dynamic>>[];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  List<String> _normaliseSubjects(dynamic value) {
    final values = <String>[];
    if (value is String) {
      values.addAll(value.split(','));
    } else if (value is List) {
      values.addAll(value.map((item) => item.toString()));
    }
    final result =
        values
            .map((item) => item.trim())
            .where((item) => item.isNotEmpty)
            .toSet()
            .toList();
    result.sort();
    return result;
  }

  String _assignmentClassLabel(Map<String, dynamic> item) {
    final className =
        (item['className'] ?? item['class'] ?? '').toString().trim();
    final section = (item['section'] ?? '').toString().trim();
    if (className.isEmpty) return '';
    if (section.isEmpty || section.toUpperCase() == 'NA') return className;
    return '$className - $section';
  }

  List<String> _classTeacherAssignments(
    Map<String, dynamic> data,
    List<Map<String, dynamic>> assignments,
  ) {
    final result = <String>{};
    for (final item in assignments) {
      final role = (item['teacherType'] ?? item['role'] ?? item['type'] ?? '')
          .toString()
          .trim()
          .toLowerCase()
          .replaceAll(' ', '');
      final isClassTeacher =
          item['isClassTeacher'] == true ||
          item['classTeacher'] == true ||
          role == 'classteacher';
      if (isClassTeacher) {
        final label = _assignmentClassLabel(item);
        if (label.isNotEmpty) result.add(label);
      }
    }

    final explicit =
        data['classTeacherAssignment'] ?? data['classTeacherClass'];
    if (explicit is Map) {
      final label = _assignmentClassLabel(Map<String, dynamic>.from(explicit));
      if (label.isNotEmpty) result.add(label);
    } else if (explicit is String && explicit.trim().isNotEmpty) {
      result.add(explicit.trim());
    }
    final legacy = data['classTeacher'];
    if (legacy is Map) {
      final label = _assignmentClassLabel(Map<String, dynamic>.from(legacy));
      if (label.isNotEmpty) result.add(label);
    } else if (legacy is String &&
        legacy.trim().isNotEmpty &&
        legacy.trim().toLowerCase() != 'true') {
      result.add(legacy.trim());
    }

    final values = result.toList()..sort();
    return values;
  }

  List<String> _subjectWiseClassSummary(
    List<Map<String, dynamic>> assignments,
  ) {
    final grouped = <String, Set<String>>{};
    for (final item in assignments) {
      final subject = (item['subject'] ?? '').toString().trim();
      final classLabel = _assignmentClassLabel(item);
      if (subject.isEmpty || classLabel.isEmpty) continue;
      grouped.putIfAbsent(subject, () => <String>{}).add(classLabel);
    }
    final subjects = grouped.keys.toList()..sort();
    return subjects.map((subject) {
      final classes = grouped[subject]!.toList()..sort();
      return '$subject (${classes.length}): ${classes.join(', ')}';
    }).toList();
  }

  Widget _profileTile(IconData icon, String label, String value) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: Colors.teal),
      title: Text(
        label,
        style: const TextStyle(fontSize: 12, color: Colors.grey),
      ),
      subtitle: Text(
        value.isEmpty ? 'Not available' : value,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
  }

  void _goToDashboard() {
    if (!mounted) return;
    setState(() {
      _index = 0;
    });
  }

  void _openNotices() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TeacherNoticeViewPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final authName = user?.displayName?.trim();
    final avatarName =
        (_teacherName?.trim().isNotEmpty == true)
            ? _teacherName!.trim()
            : (authName?.isNotEmpty == true ? authName! : 'Teacher');
    final initial =
        avatarName.trim().isNotEmpty
            ? avatarName.trim().substring(0, 1).toUpperCase()
            : 'T';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        automaticallyImplyLeading: false,
        centerTitle: true,
        leading: Padding(
          padding: const EdgeInsets.only(left: 10),
          child: InkWell(
            onTap: _openTeacherProfile,
            customBorder: const CircleBorder(),
            child: CircleAvatar(
              radius: 20,
              backgroundColor: Colors.teal.shade100,
              child: Text(
                initial,
                style: TextStyle(
                  color: Colors.teal.shade800,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
        title: Text(
          _titles[_index],
          style: const TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream:
                FirebaseFirestore.instance
                    .collection(AppConfig.schoolsCollection)
                    .doc(AppConfig.schoolId)
                    .collection('student_leave_requests')
                    .where('status', isEqualTo: 'pending')
                    .snapshots(),
            builder: (context, snapshot) {
              final uid = FirebaseAuth.instance.currentUser?.uid;
              final pendingCount =
                  (snapshot.data?.docs ?? [])
                      .where(
                        (doc) => doc.data()['teacherId']?.toString() == uid,
                      )
                      .length;
              return IconButton(
                onPressed:
                    () =>
                        _dashboardKey.currentState?.showStudentLeaveRequests(),
                tooltip: 'Student leave requests',
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.event_note_rounded, color: Colors.black87),
                    if (pendingCount > 0)
                      Positioned(
                        right: -7,
                        top: -7,
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 17,
                            minHeight: 17,
                          ),
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            pendingCount > 99 ? '99+' : '$pendingCount',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          IconButton(
            onPressed: _openNotices,
            tooltip: 'Notices',
            icon: const Icon(
              Icons.notifications_none_rounded,
              color: Colors.black87,
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: Colors.green,
        unselectedItemColor: Colors.grey,
        selectedFontSize: 12,
        unselectedFontSize: 11,
        showUnselectedLabels: true,
        onTap: (index) {
          setState(() {
            _index = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.check_circle_outline),
            activeIcon: Icon(Icons.check_circle),
            label: 'Attendance',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.menu_book_outlined),
            activeIcon: Icon(Icons.menu_book),
            label: 'Homework',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month_outlined),
            activeIcon: Icon(Icons.calendar_month),
            label: 'Timetable',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.school_outlined),
            activeIcon: Icon(Icons.school),
            label: 'Exams',
          ),
        ],
      ),
    );
  }
}
