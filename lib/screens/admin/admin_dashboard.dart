import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';

import 'package:schoolprojectjan/app_config.dart';
import 'package:schoolprojectjan/screens/sent_dashboard_updates_page.dart';
import 'package:schoolprojectjan/firebase_options.dart';

import 'package:schoolprojectjan/screens/admin/admin_academic_year_page.dart';
import 'package:schoolprojectjan/screens/admin/admin_complaints_page.dart';
import 'package:schoolprojectjan/screens/admin/admin_create_timetable_page.dart';
import 'package:schoolprojectjan/screens/admin/exam_management_page.dart';
import 'package:schoolprojectjan/screens/admin/admin_notice_post_page.dart';
import 'package:schoolprojectjan/screens/admin/school_settings_page.dart';
import 'package:schoolprojectjan/screens/admin/select_class_for_attendance_page.dart';
import 'package:schoolprojectjan/screens/authentication_page/login_page.dart';

import 'package:schoolprojectjan/screens/admin/admin_analytics_page.dart';
import 'package:schoolprojectjan/screens/admin/admin_attendance_overview.dart';
import 'package:schoolprojectjan/screens/admin/admin_feeupload_page.dart';
import 'package:schoolprojectjan/screens/admin/class_management_page.dart';
import 'package:schoolprojectjan/screens/admin/create_class_page.dart';
import 'package:schoolprojectjan/screens/admin/student_management_page.dart';
import 'package:schoolprojectjan/screens/admin/admin_add_student_page.dart';
import 'package:schoolprojectjan/screens/admin/admin_add_teacher_page.dart';
import 'package:schoolprojectjan/screens/admin/teacher_management_page.dart';
import 'package:schoolprojectjan/screens/admin/teacher_list_page.dart';
import 'package:schoolprojectjan/screens/admin/subject_management_page.dart';
import 'package:schoolprojectjan/screens/admin/admin_leave_management.dart';

// ============================================================
// MAIN
// ============================================================

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const SmartSchoolApp());
}

// ============================================================
// SMART SCHOOL APP
// ============================================================

class SmartSchoolApp extends StatelessWidget {
  const SmartSchoolApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart School ERP',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blue,
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
      ),
      home: AdminDashboard(schoolId: AppConfig.schoolId),
    );
  }
}

// ============================================================
// ADMIN DASHBOARD
// ============================================================

class AdminDashboard extends StatefulWidget {
  final String schoolId;

  const AdminDashboard({super.key, required this.schoolId});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  String _selectedPeriod = 'week';

  Map<String, dynamic> _cachedChartData = {};

  DateTime _lastFetchTime = DateTime.now();

  bool _showAttendanceChart = false;
  bool _showFeeChart = false;

  String _selectedAcademicYear = '2026-27';

  // All dashboard sections are inside this one primary scrollable.
  // ScrollPosition.ensureVisible calculates the correct offset from the
  // target RenderObject, including the height of cards and sections above it.
  final ScrollController _dashboardScrollController = ScrollController();
  final GlobalKey _studentsSectionKey = GlobalKey();
  final GlobalKey _teachersSectionKey = GlobalKey();
  final GlobalKey _reportsSectionKey = GlobalKey();
  final GlobalKey _feesSectionKey = GlobalKey();
  final Set<String> _expandedFeatureSections = <String>{};

  void _toggleFeatureSection(String title) {
    setState(() {
      if (_expandedFeatureSections.contains(title)) {
        _expandedFeatureSections.remove(title);
      } else {
        _expandedFeatureSections.add(title);
      }
    });
  }

  Future<void> _scrollToTarget(GlobalKey targetKey) async {
    // Wait until the dashboard sections have completed their layout.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    final targetContext = targetKey.currentContext;
    if (targetContext == null) {
      debugPrint('Dashboard navigation: target section is not mounted.');
      return;
    }

    // Scrollable.ensureVisible finds the scrollable that actually contains
    // the keyed section and animates that viewport to the section.
    await Scrollable.ensureVisible(
      targetContext,
      alignment: 0.0,
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void dispose() {
    _dashboardScrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();

    _fetchChartData();
  }

  // ============================================================
  // FIREBASE DATA
  // ============================================================

  Future<void> _fetchChartData() async {
    if (DateTime.now().difference(_lastFetchTime).inMinutes < 5 &&
        _cachedChartData.isNotEmpty) {
      return;
    }

    _lastFetchTime = DateTime.now();

    try {
      final attendanceSnapshot =
      await FirebaseFirestore.instance.collectionGroup('records').get();

      final feeSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('student_fees')
          .get();

      Map<String, int> dailyAttendance = {};

      int totalPresent = 0;
      int totalAbsent = 0;

      for (var doc in attendanceSnapshot.docs) {
        final data = doc.data();

        final parentDoc = doc.reference.parent.parent;

        final date = parentDoc?.id ?? '';

        final status = data['status']?.toString();

        if (date.isNotEmpty) {
          if (status == 'Present') {
            totalPresent++;

            dailyAttendance[date] = (dailyAttendance[date] ?? 0) + 1;
          } else if (status == 'Absent') {
            totalAbsent++;
          }
        }
      }

      double totalCollected = 0;
      double totalPending = 0;

      Map<String, double> monthlyFee = {};

      for (var doc in feeSnapshot.docs) {
        final data = doc.data();

        final amount = (data['amount'] as num?)?.toDouble() ?? 0;

        final status = data['status']?.toString();

        final dueDate = data['dueDate'] as Timestamp?;

        if (dueDate != null) {
          final month = DateFormat('yyyy-MM').format(dueDate.toDate());

          if (status == 'paid') {
            totalCollected += amount;

            monthlyFee[month] = (monthlyFee[month] ?? 0) + amount;
          } else {
            totalPending += amount;
          }
        }
      }

      if (!mounted) return;

      setState(() {
        _cachedChartData = {
          'totalPresent': totalPresent,

          'totalAbsent': totalAbsent,

          'dailyAttendance': dailyAttendance,

          'totalCollected': totalCollected,

          'totalPending': totalPending,

          'monthlyFee': monthlyFee,

          'attendanceRate':
          totalPresent + totalAbsent > 0
              ? (totalPresent / (totalPresent + totalAbsent)) * 100
              : 0,
        };
      });
    } catch (e) {
      debugPrint('Chart data error: $e');
    }
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  Future<void> _logout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),

          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Logout',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await FirebaseAuth.instance.signOut();

    if (!context.mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => LoginPage(role: 'admin')),
    );
  }

  // ============================================================
  // MAIN BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    final isWeb = screenWidth >= 900;

    final isTablet = screenWidth >= 600 && screenWidth < 900;

    final horizontalPadding = isWeb ? 32.0 : (isTablet ? 24.0 : 16.0);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),

      drawer: _buildDrawer(context),

      appBar: _buildAppBar(),

      body: RefreshIndicator(
        onRefresh: () async {
          await _fetchChartData();
        },

        child: SingleChildScrollView(
          controller: _dashboardScrollController,
          physics: const AlwaysScrollableScrollPhysics(),

          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: 16,
          ),

          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isWeb ? 1400 : double.infinity,
              ),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  _buildWelcomeHeader(),
                  const SizedBox(height: 22),
                  _buildSectionHeading(
                    'School at a glance',
                    'Live overview of your school activities',
                  ),
                  const SizedBox(height: 12),

                  // DASHBOARD STATISTICS
                  LayoutBuilder(
                    builder: (context, cardConstraints) {
                      // Keep all four statistics in one row. The cards and
                      // their contents scale down on narrow screens.
                      final columns =
                      cardConstraints.maxWidth >= 1100
                          ? 4
                          : cardConstraints.maxWidth >= 600
                          ? 2
                          : 2;
                      final availableWidth =
                          cardConstraints.maxWidth - (columns - 1) * 12;
                      final cardWidth = availableWidth / columns;

                      return GridView.count(
                        crossAxisCount: columns,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        // Fixed visual height keeps the four overview cards compact.
                        childAspectRatio: cardWidth / 96,
                        children: [
                          _buildLiveCard(
                            'Students',
                            Icons.people,
                            Colors.blue,
                            FirebaseFirestore.instance
                                .collection('schools')
                                .doc(widget.schoolId)
                                .collection('students')
                                .snapshots(),
                            onTap: () => _scrollToTarget(_studentsSectionKey),
                          ),

                          _buildLiveCard(
                            'Teachers',
                            Icons.school,
                            Colors.purple,
                            FirebaseFirestore.instance
                                .collection('schools')
                                .doc(widget.schoolId)
                                .collection('teachers')
                                .snapshots(),
                            onTap: () => _scrollToTarget(_teachersSectionKey),
                          ),

                          _buildLiveCard(
                            'Fees Collected',
                            Icons.currency_rupee,
                            Colors.green,
                            null,
                            customValue:
                            (_cachedChartData['totalCollected'] as num?)
                                ?.toInt() ??
                                0,
                            isCurrency: true,
                            onTap: () => _scrollToTarget(_feesSectionKey),
                          ),

                          _buildLiveCard(
                            'Attendance Rate',
                            Icons.check_circle,
                            Colors.orange,
                            null,
                            customValue:
                            (_cachedChartData['attendanceRate'] as num?)
                                ?.toInt() ??
                                0,
                            suffix: '%',
                            onTap: () => _scrollToTarget(_reportsSectionKey),
                          ),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 24),

                  _buildSentUpdatesShortcut(),
                  const SizedBox(height: 18),

                  // GROUPED FEATURES
                  _buildFeatureGroups(),

                  const SizedBox(height: 20),

                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomeHeader() {
    final now = DateTime.now();
    final greeting =
    now.hour < 12
        ? 'Good morning'
        : now.hour < 17
        ? 'Good afternoon'
        : 'Good evening';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF142D5E), Color(0xFF245DB5), Color(0xFF3979D8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF245DB5).withValues(alpha: 0.20),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -12,
            top: -22,
            child: Icon(
              Icons.school_rounded,
              size: 132,
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 9,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: const Text(
                      'ADMINISTRATOR WORKSPACE',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Select academic year',
                    initialValue: _selectedAcademicYear,
                    position: PopupMenuPosition.under,
                    color: Colors.white,
                    surfaceTintColor: Colors.white,
                    elevation: 10,
                    shadowColor: const Color(0xFF17213B).withValues(alpha: 0.14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: Color(0xFFE7ECF4)),
                    ),
                    onSelected: (year) {
                      if (year != _selectedAcademicYear) {
                        setState(() => _selectedAcademicYear = year);
                      }
                    },
                    itemBuilder: (context) {
                      const years = ['2026-27', '2025-26'];
                      return years.map((year) {
                        final isSelected = year == _selectedAcademicYear;
                        return PopupMenuItem<String>(
                          value: year,
                          height: 44,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  year,
                                  style: TextStyle(
                                    color: isSelected
                                        ? const Color(0xFF174EA6)
                                        : const Color(0xFF26324B),
                                    fontSize: 13,
                                    fontWeight: isSelected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (isSelected)
                                const Icon(
                                  Icons.check_circle_rounded,
                                  size: 17,
                                  color: Color(0xFF245DB5),
                                ),
                            ],
                          ),
                        );
                      }).toList();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.30),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.calendar_month_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _selectedAcademicYear,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 3),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              Text(
                '$greeting, Admin',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Manage your school operations from one place.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_rounded,
                    color: Colors.white70,
                    size: 14,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    DateFormat('EEEE, d MMMM yyyy').format(now),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeading(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF17213B),
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: TextStyle(color: Colors.blueGrey.shade500, fontSize: 12),
        ),
      ],
    );
  }

  // ============================================================
  // APP BAR
  // ============================================================

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      toolbarHeight: 72,
      backgroundColor: Colors.white,
      foregroundColor: const Color(0xFF17213B),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 1,
      shadowColor: const Color(0xFF17213B).withValues(alpha: 0.08),

      title: StreamBuilder<DocumentSnapshot>(
        stream:
        FirebaseFirestore.instance
            .collection('schools')
            .doc(widget.schoolId)
            .snapshots(),

        builder: (context, snapshot) {
          String schoolName = 'Smart School';

          if (snapshot.hasData && snapshot.data!.exists) {
            final data = snapshot.data!.data() as Map<String, dynamic>?;

            schoolName = data?['schoolName']?.toString() ?? 'Smart School';
          }

          return Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF245DB5), Color(0xFF4B8BE8)],
                  ),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.school_rounded,
                  color: Colors.white,
                  size: 23,
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  schoolName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          );
        },
      ),

      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 5, left: 4),
          child: Tooltip(
            message: 'Open complaints management',
            child: Material(
              color: const Color(0xFFF3F0FF),
              borderRadius: BorderRadius.circular(13),
              child: InkWell(
                borderRadius: BorderRadius.circular(13),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AdminComplaintsPage(),
                    ),
                  );
                },
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal:
                    MediaQuery.of(context).size.width >= 500 ? 12 : 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: const Color(0xFFE4DDFB)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.feedback_rounded,
                        color: Color(0xFF6846B8),
                        size: 19,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // PENDING LEAVE BANNER
  // ============================================================

  // ============================================================
  // STATISTICS CARD
  // ============================================================

  Widget _buildLiveCard(
      String title,
      IconData icon,
      Color color,
      Stream<QuerySnapshot>? stream, {
        int? customValue,
        bool isCurrency = false,
        String suffix = '',
        VoidCallback? onTap,
      }) {
    if (stream != null) {
      return StreamBuilder<QuerySnapshot>(
        stream: stream,

        builder: (context, snapshot) {
          final count = snapshot.hasData ? snapshot.data!.docs.length : 0;

          return _StatCard(
            title: title,
            value: count.toString(),
            icon: icon,
            color: color,
            onTap: onTap,
          );
        },
      );
    }

    String displayValue = customValue?.toString() ?? '0';

    if (isCurrency) {
      displayValue = '₹$displayValue';
    }

    if (suffix.isNotEmpty) {
      displayValue += suffix;
    }

    return _StatCard(
      title: title,
      value: displayValue,
      icon: icon,
      color: color,
      onTap: onTap,
    );
  }

  // ============================================================
  // FEATURE GROUPS
  // ============================================================

  Widget _buildSentUpdatesShortcut() {
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.outbox_outlined)),
        title: const Text(
          'Sent Updates',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: const Text('Review notices and updates sent by Admin'),
        trailing: const Icon(Icons.chevron_right),
        onTap:
            () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const SentDashboardUpdatesPage(),
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureGroups() {
    return Column(
      children: [
        // STUDENTS
        _buildFeatureSection(
          key: _studentsSectionKey,
          title: 'Students Management',
          subtitle: 'All student-related operations in one place',
          icon: Icons.people_alt_rounded,
          color: Colors.blue,

          features: [
            _FeatureItem(
              'Student Management',
              Icons.people,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) => StudentManagementPage(schoolId: widget.schoolId),
                ),
              ),
            ),

            _FeatureItem(
              'Attendance',
              Icons.fact_check,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) => SelectClassForAttendancePage(
                    schoolId: widget.schoolId,
                  ),
                ),
              ),
            ),

            _FeatureItem(
              'Attendance Reports',
              Icons.bar_chart,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) => AdminAttendanceOverviewPage(
                    schoolId: widget.schoolId,
                  ),
                ),
              ),
            ),

            _FeatureItem(
              'Student Fees',
              Icons.currency_rupee,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdminFeeUploadPage(schoolId: widget.schoolId),
                ),
              ),
            ),
          ],
          featuresExpanded: _expandedFeatureSections.contains(
            'Students Management',
          ),
          onFeaturesToggle: () => _toggleFeatureSection('Students Management'),
          isExpanded: _showAttendanceChart,
          onExpandToggle: () {
            setState(() => _showAttendanceChart = !_showAttendanceChart);
          },
          bottomContent: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Divider(height: 28),
              const Text(
                'Student Attendance Reports',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF17213B),
                ),
              ),
              const SizedBox(height: 12),
              _buildPeriodSelector(),
              const SizedBox(height: 12),
              _buildAttendanceChart(),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // TEACHERS AND STAFF
        _buildFeatureSection(
          key: _teachersSectionKey,
          title: 'Teachers & Staff Management',
          subtitle: 'All teacher and staff operations in one place',
          icon: Icons.school_rounded,
          color: Colors.deepPurple,

          features: [
            _FeatureItem(
              'Teacher Management',
              Icons.groups,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) => TeacherManagementPage(schoolId: widget.schoolId),
                ),
              ),
            ),

            _FeatureItem(
              'Subject Management',
              Icons.menu_book_rounded,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) => SubjectManagementPage(schoolId: widget.schoolId),
                ),
              ),
            ),

            _FeatureItem(
              'Timetable',
              Icons.calendar_month,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) =>
                      AdminCreateTimetablePage(schoolId: widget.schoolId),
                ),
              ),
            ),

            _FeatureItem(
              'Leave Management',
              Icons.event_available,
                  () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AdminLeaveManagement()),
              ),
            ),

            _FeatureItem(
              'Staff Attendance',
              Icons.fact_check_outlined,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) => AdminAttendanceOverviewPage(
                    schoolId: widget.schoolId,
                  ),
                ),
              ),
            ),
          ],
          featuresExpanded: _expandedFeatureSections.contains(
            'Teachers & Staff Management',
          ),
          onFeaturesToggle:
              () => _toggleFeatureSection('Teachers & Staff Management'),
        ),

        const SizedBox(height: 18),

        // ACADEMICS
        _buildFeatureSection(
          title: 'Academics',
          subtitle: 'Academic and examination operations',
          icon: Icons.menu_book_rounded,
          color: Colors.green,

          features: [
            _FeatureItem(
              'Create Class',
              Icons.add_box,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CreateClassPage(schoolId: widget.schoolId),
                ),
              ),
            ),

            _FeatureItem(
              'Classes & Sections',
              Icons.class_,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) => ClassManagementPage(schoolId: widget.schoolId),
                ),
              ),
            ),

            _FeatureItem(
              'Examinations',
              Icons.assignment,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ExamManagementPage(schoolId: widget.schoolId),
                ),
              ),
            ),

            _FeatureItem(
              'Academic Year',
              Icons.calendar_today,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AdminAcademicYearPage(),
                ),
              ),
            ),

            _FeatureItem(
              'Timetable',
              Icons.schedule,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) =>
                      AdminCreateTimetablePage(schoolId: widget.schoolId),
                ),
              ),
            ),
          ],
          featuresExpanded: _expandedFeatureSections.contains('Academics'),
          onFeaturesToggle: () => _toggleFeatureSection('Academics'),
        ),

        const SizedBox(height: 18),

        // FEES AND FINANCE
        _buildFeatureSection(
          key: _feesSectionKey,
          title: 'Fees & Finance',
          subtitle: 'Fee collection and financial management',
          icon: Icons.account_balance_wallet,
          color: Colors.orange,

          features: [
            _FeatureItem(
              'Upload Fees',
              Icons.upload_file,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdminFeeUploadPage(schoolId: widget.schoolId),
                ),
              ),
            ),

            _FeatureItem(
              'Fee Analytics',
              Icons.analytics,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdminAnalyticsPage(schoolId: widget.schoolId),
                ),
              ),
            ),
          ],
          featuresExpanded: _expandedFeatureSections.contains('Fees & Finance'),
          onFeaturesToggle: () => _toggleFeatureSection('Fees & Finance'),
          isExpanded: _showFeeChart,
          onExpandToggle: () {
            setState(() => _showFeeChart = !_showFeeChart);
          },
          bottomContent: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Divider(height: 28),
              const Text(
                'Fee Collection Overview',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF17213B),
                ),
              ),
              const SizedBox(height: 12),
              _buildFeeChart(),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // REPORTS
        _buildFeatureSection(
          key: _reportsSectionKey,
          title: 'Reports & Analytics',
          subtitle: 'School performance and reports',
          icon: Icons.insert_chart,
          color: Colors.cyan,

          features: [
            _FeatureItem(
              'Analytics Dashboard',
              Icons.dashboard,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdminAnalyticsPage(schoolId: widget.schoolId),
                ),
              ),
            ),

            _FeatureItem(
              'Attendance Reports',
              Icons.bar_chart,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (_) => AdminAttendanceOverviewPage(
                    schoolId: widget.schoolId,
                  ),
                ),
              ),
            ),
          ],
          featuresExpanded: _expandedFeatureSections.contains(
            'Reports & Analytics',
          ),
          onFeaturesToggle: () => _toggleFeatureSection('Reports & Analytics'),
        ),

        const SizedBox(height: 18),

        // COMMUNICATION AND ADMINISTRATION
        _buildFeatureSection(
          title: 'Communication & Administration',
          subtitle: 'School communication and administration',
          icon: Icons.settings_applications,
          color: Colors.pink,

          features: [
            _FeatureItem(
              'Upload Notice',
              Icons.campaign,
                  () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AdminNoticePostPage()),
              ),
            ),

            _FeatureItem(
              'Complaints',
              Icons.feedback,
                  () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AdminComplaintsPage()),
              ),
            ),

            _FeatureItem(
              'School Settings',
              Icons.settings,
                  () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SchoolSettingsPage(schoolId: widget.schoolId),
                ),
              ),
            ),
          ],
          featuresExpanded: _expandedFeatureSections.contains(
            'Communication & Administration',
          ),
          onFeaturesToggle:
              () => _toggleFeatureSection('Communication & Administration'),
        ),
      ],
    );
  }

  // ============================================================
  // FEATURE SECTION UI
  // ============================================================

  Widget _buildFeatureSection({
    Key? key,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required List<_FeatureItem> features,
    Widget? bottomContent,
    bool isExpanded = false,
    VoidCallback? onExpandToggle,
    bool featuresExpanded = false,
    VoidCallback? onFeaturesToggle,
  }) {
    return Container(
      key: key,
      width: double.infinity,

      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EDF5)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF17213B).withValues(alpha: 0.045),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      color.withValues(alpha: 0.16),
                      color.withValues(alpha: 0.07),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 26),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF17213B),
                      ),
                    ),

                    const SizedBox(height: 3),

                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.blueGrey.shade500,
                      ),
                    ),
                  ],
                ),
              ),

              if (bottomContent != null)
                IconButton(
                  tooltip: isExpanded ? 'Hide chart' : 'Show chart',
                  onPressed: onExpandToggle,
                  icon: Icon(
                    Icons.insert_chart_outlined,
                    color: color,
                    size: 22,
                  ),
                ),
              IconButton(
                tooltip: featuresExpanded ? 'Hide subtopics' : 'Show subtopics',
                onPressed: onFeaturesToggle,
                icon: AnimatedRotation(
                  turns: featuresExpanded ? 0.5 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: color,
                    size: 27,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          if (featuresExpanded)
            LayoutBuilder(
              builder: (context, constraints) {
                final count =
                constraints.maxWidth >= 1100
                    ? 4
                    : constraints.maxWidth >= 600
                    ? 3
                    : 2;

                return GridView.builder(
                  shrinkWrap: true,

                  physics: const NeverScrollableScrollPhysics(),

                  itemCount: features.length,

                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: count,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: constraints.maxWidth < 380 ? 1.35 : 1.75,
                  ),

                  itemBuilder: (context, index) {
                    final item = features[index];

                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: item.onTap,
                        mouseCursor: SystemMouseCursors.click,
                        borderRadius: BorderRadius.circular(15),
                        child: Ink(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFD),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: const Color(0xFFE9EEF6)),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(9),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.11),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(item.icon, color: color, size: 21),
                              ),
                              const SizedBox(height: 9),
                              Text(
                                item.title,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  height: 1.25,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF26324B),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),

          if (bottomContent != null && isExpanded) ...[
            const SizedBox(height: 16),
            bottomContent,
          ],
        ],
      ),
    );
  }

  // ============================================================
  // TODAY'S OVERVIEW
  // ============================================================

  Widget _buildTodayOverview() {
    final isWeb = MediaQuery.of(context).size.width >= 900;

    return FutureBuilder<QuerySnapshot>(
      future:
      FirebaseFirestore.instance
          .collectionGroup('records')
          .where(
        'date',
        isEqualTo: DateFormat('yyyy-MM-dd').format(DateTime.now()),
      )
          .get(),

      builder: (context, snapshot) {
        int presentToday = 0;
        int absentToday = 0;
        int lateToday = 0;

        if (snapshot.hasData) {
          for (var doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;

            final status = data['status'] ?? '';

            if (status == 'Present') {
              presentToday++;
            } else if (status == 'Late') {
              lateToday++;
            } else if (status == 'Absent') {
              absentToday++;
            }
          }
        }

        final total = presentToday + absentToday + lateToday;

        final rate = total > 0 ? (presentToday / total) * 100 : 0.0;

        return Container(
          padding: const EdgeInsets.all(16),

          decoration: _cardDecoration(),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.today, color: Colors.blue),
                  SizedBox(width: 8),
                  Text(
                    "Today's Overview",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              Row(
                mainAxisAlignment:
                isWeb
                    ? MainAxisAlignment.spaceEvenly
                    : MainAxisAlignment.spaceAround,
                children: [
                  _OverviewItem(
                    title: 'Present',
                    value: presentToday.toString(),
                    color: Colors.green,
                    icon: Icons.check_circle,
                  ),

                  _OverviewItem(
                    title: 'Absent',
                    value: absentToday.toString(),
                    color: Colors.red,
                    icon: Icons.cancel,
                  ),

                  _OverviewItem(
                    title: 'Late',
                    value: lateToday.toString(),
                    color: Colors.orange,
                    icon: Icons.access_time,
                  ),

                  _OverviewItem(
                    title: 'Rate',
                    value: '${rate.toStringAsFixed(1)}%',
                    color: Colors.blue,
                    icon: Icons.trending_up,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // ============================================================
  // PERIOD SELECTOR
  // ============================================================

  Widget _buildPeriodSelector() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: _cardDecoration(),

      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _PeriodChip(
            label: 'Week',
            value: 'week',
            selected: _selectedPeriod == 'week',
            onTap: () {
              setState(() => _selectedPeriod = 'week');
            },
          ),

          _PeriodChip(
            label: 'Month',
            value: 'month',
            selected: _selectedPeriod == 'month',
            onTap: () {
              setState(() => _selectedPeriod = 'month');
            },
          ),

          _PeriodChip(
            label: 'Year',
            value: 'year',
            selected: _selectedPeriod == 'year',
            onTap: () {
              setState(() => _selectedPeriod = 'year');
            },
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ATTENDANCE CHART
  // ============================================================

  Widget _buildAttendanceChart() {
    final rawData = _cachedChartData['dailyAttendance'];

    final Map<String, int> dailyData = {};

    if (rawData is Map) {
      rawData.forEach((key, value) {
        dailyData[key.toString()] = (value as num?)?.toInt() ?? 0;
      });
    }

    List<FlSpot> spots = [];

    List<String> last7Days = [];

    for (int i = 6; i >= 0; i--) {
      final date = DateFormat(
        'yyyy-MM-dd',
      ).format(DateTime.now().subtract(Duration(days: i)));

      last7Days.add(date);

      spots.add(FlSpot((6 - i).toDouble(), (dailyData[date] ?? 0).toDouble()));
    }

    return Container(
      padding: const EdgeInsets.all(16),

      decoration: _cardDecoration(),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.bar_chart, color: Colors.blue),
              SizedBox(width: 8),
              Text(
                'Attendance Trend',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Text(
            'Last 7 days attendance count',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),

          const SizedBox(height: 20),

          SizedBox(
            height: 250,

            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: true),

                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          value.toInt().toString(),
                          style: const TextStyle(fontSize: 10),
                        );
                      },
                    ),
                  ),

                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();

                        if (index >= 0 && index < last7Days.length) {
                          return Text(
                            DateFormat(
                              'E',
                            ).format(DateTime.parse(last7Days[index])),
                            style: const TextStyle(fontSize: 10),
                          );
                        }

                        return const Text('');
                      },
                    ),
                  ),

                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),

                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),

                borderData: FlBorderData(show: true),

                lineBarsData: [
                  LineChartBarData(
                    spots: spots,

                    isCurved: true,

                    color: Colors.blue,

                    barWidth: 3,

                    dotData: const FlDotData(show: true),

                    belowBarData: BarAreaData(
                      show: true,
                      color: Colors.blue.withValues(alpha: 0.1),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // FEE CHART
  // ============================================================

  Widget _buildFeeChart() {
    final rawMonthlyFee = _cachedChartData['monthlyFee'];

    final Map<String, double> monthlyFee = {};

    if (rawMonthlyFee is Map) {
      rawMonthlyFee.forEach((key, value) {
        monthlyFee[key.toString()] = (value as num?)?.toDouble() ?? 0.0;
      });
    }

    List<String> months = monthlyFee.keys.toList();

    months.sort();

    if (months.isEmpty) {
      for (int i = 5; i >= 0; i--) {
        months.add(
          DateFormat(
            'yyyy-MM',
          ).format(DateTime.now().subtract(Duration(days: 30 * i))),
        );
      }
    }

    if (months.length > 6) {
      months = months.sublist(months.length - 6);
    }

    List<BarChartGroupData> barGroups = [];

    double maxY = 0;

    for (int i = 0; i < months.length; i++) {
      final amount = monthlyFee[months[i]] ?? 0.0;

      if (amount > maxY) {
        maxY = amount;
      }

      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: amount,
              color: Colors.green,
              width: 25,
              borderRadius: BorderRadius.circular(5),
            ),
          ],
        ),
      );
    }

    maxY = maxY > 0 ? maxY * 1.1 : 100000;

    final interval = maxY / 5;

    return Container(
      padding: const EdgeInsets.all(16),

      decoration: _cardDecoration(),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.currency_rupee, color: Colors.green),
              SizedBox(width: 8),
              Text(
                'Fee Collection',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Text(
            'Monthly fee collection trend',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),

          const SizedBox(height: 20),

          SizedBox(
            height: 250,

            child: BarChart(
              BarChartData(
                barGroups: barGroups,

                alignment: BarChartAlignment.spaceAround,

                maxY: maxY,

                minY: 0,

                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 55,
                      interval: interval,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          value >= 1000
                              ? '₹${(value / 1000).toInt()}k'
                              : '₹${value.toInt()}',
                          style: const TextStyle(fontSize: 10),
                        );
                      },
                    ),
                  ),

                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();

                        if (index >= 0 && index < months.length) {
                          final date = DateTime.parse('${months[index]}-01');

                          return Text(
                            DateFormat('MMM').format(date),
                            style: const TextStyle(fontSize: 10),
                          );
                        }

                        return const Text('');
                      },
                    ),
                  ),

                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),

                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),

                gridData: const FlGridData(show: true),

                borderData: FlBorderData(show: true),

                barTouchData: BarTouchData(
                  enabled: true,

                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      return BarTooltipItem(
                        '₹${rod.toY.toInt()}',
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DRAWER
  // ============================================================

  Widget _buildDrawer(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              height: 145,
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF102D69), Color(0xFF1769D2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 27,
                      backgroundColor: Colors.white,
                      child: Icon(Icons.school, color: Colors.blue, size: 34),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Smart School ERP',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Admin Panel',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _drawerItem(Icons.dashboard, 'Dashboard', null),
                  const Divider(height: 1),
                  _drawerGroup(Icons.people_alt_rounded, 'Students', [
                    _drawerItem(
                      Icons.person_add_alt_1_rounded,
                      'Add Student',
                      AdminAddStudentPage(schoolId: widget.schoolId),
                    ),
                    _drawerItem(
                      Icons.people,
                      'Student Management',
                      StudentManagementPage(schoolId: widget.schoolId),
                    ),
                    _drawerItem(
                      Icons.fact_check,
                      'Student Attendance',
                      SelectClassForAttendancePage(schoolId: widget.schoolId),
                    ),
                    _drawerItem(
                      Icons.currency_rupee,
                      'Student Fees',
                      AdminFeeUploadPage(schoolId: widget.schoolId),
                    ),
                  ]),
                  _drawerGroup(Icons.school_rounded, 'Teachers & Staff', [
                    _drawerItem(
                      Icons.person_add_alt_1_rounded,
                      'Add Teacher',
                      AdminAddTeacherPage(schoolId: widget.schoolId),
                    ),
                    _drawerItem(
                      Icons.groups,
                      'Teacher Management',
                      TeacherManagementPage(schoolId: widget.schoolId),
                    ),
                    _drawerItem(
                      Icons.menu_book_rounded,
                      'Subject Management',
                      SubjectManagementPage(schoolId: widget.schoolId),
                    ),
                    _drawerItem(
                      Icons.event_note,
                      'Leave Management',
                      const AdminLeaveManagement(),
                    ),
                    _drawerItem(
                      Icons.fact_check_outlined,
                      'Staff Attendance',
                      AdminAttendanceOverviewPage(schoolId: widget.schoolId),
                    ),
                  ]),
                  _drawerGroup(Icons.menu_book_rounded, 'Academics', [
                    _drawerItem(
                      Icons.add_box,
                      'Create Class',
                      CreateClassPage(schoolId: widget.schoolId),
                    ),
                    _drawerItem(
                      Icons.class_,
                      'Classes & Sections',
                      ClassManagementPage(schoolId: widget.schoolId),
                    ),
                    _drawerItem(
                      Icons.assignment,
                      'Examinations',
                      ExamManagementPage(schoolId: widget.schoolId),
                    ),
                    _drawerItem(
                      Icons.calendar_month,
                      'Academic Year',
                      const AdminAcademicYearPage(),
                    ),
                    _drawerItem(
                      Icons.schedule,
                      'Timetable',
                      AdminCreateTimetablePage(schoolId: widget.schoolId),
                    ),
                  ]),
                  _drawerGroup(Icons.account_balance_wallet, 'Fees & Finance', [
                    _drawerItem(
                      Icons.upload_file,
                      'Upload Fees',
                      AdminFeeUploadPage(schoolId: widget.schoolId),
                    ),
                    _drawerItem(
                      Icons.analytics,
                      'Fee Analytics',
                      AdminAnalyticsPage(schoolId: widget.schoolId),
                    ),
                  ]),
                  _drawerGroup(Icons.insert_chart, 'Reports & Analytics', [
                    _drawerItem(
                      Icons.dashboard,
                      'Analytics Dashboard',
                      AdminAnalyticsPage(schoolId: widget.schoolId),
                    ),
                    _drawerItem(
                      Icons.bar_chart,
                      'Attendance Reports',
                      AdminAttendanceOverviewPage(schoolId: widget.schoolId),
                    ),
                  ]),
                  _drawerGroup(
                    Icons.settings_applications,
                    'Communication & Administration',
                    [
                      _drawerItem(
                        Icons.campaign,
                        'Upload Notice',
                        const AdminNoticePostPage(),
                      ),
                      _drawerItem(
                        Icons.feedback,
                        'Complaints',
                        const AdminComplaintsPage(),
                      ),
                      _drawerItem(
                        Icons.settings,
                        'School Settings',
                        SchoolSettingsPage(schoolId: widget.schoolId),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 8, 14, 4),
              child: _SchoolFrontIllustration(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _logout(context);
                  },
                  icon: const Icon(Icons.logout_rounded, size: 19),
                  label: const Text(
                    'Logout',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFEEEE),
                    foregroundColor: const Color(0xFFD32F2F),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(color: Color(0xFFFFD5D5)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _drawerGroup(IconData icon, String title, List<Widget> children) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        leading: Icon(icon, color: Colors.blueGrey),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        childrenPadding: const EdgeInsets.only(left: 12),
        children: children,
      ),
    );
  }

  Widget _drawerItem(IconData icon, String title, Widget? page) {
    return ListTile(
      leading: Icon(icon, color: Colors.blueGrey),

      title: Text(title),

      onTap: () {
        Navigator.pop(context);

        if (page != null) {
          Navigator.push(context, MaterialPageRoute(builder: (_) => page));
        }
      },
    );
  }

  // ============================================================
  // COMMON CARD DECORATION
  // ============================================================

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,

      borderRadius: BorderRadius.circular(18),

      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.05),
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      ],
    );
  }
}

// A lightweight, self-contained school-front illustration. It uses Flutter
// widgets only, so no external image asset or network connection is required.
class _SchoolFrontIllustration extends StatelessWidget {
  const _SchoolFrontIllustration();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 112,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: const LinearGradient(
          colors: [Color(0xFFEAF4FF), Color(0xFFD8E9FF)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            top: 12,
            right: 22,
            child: Icon(
              Icons.wb_sunny_rounded,
              color: Colors.orange.shade300,
              size: 23,
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(height: 17, color: const Color(0xFF8BCB8B)),
          ),
          Positioned(
            bottom: 13,
            child: Container(
              width: 190,
              height: 66,
              decoration: BoxDecoration(
                color: const Color(0xFFFFFEFA),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(7),
                ),
                border: Border.all(color: const Color(0xFF9CB8D8), width: 1.2),
              ),
              child: Column(
                children: [
                  Container(
                    height: 17,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Color(0xFF245DA8),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(6),
                      ),
                    ),
                    child: const Text(
                      'SMART SCHOOL',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _schoolWindow(),
                        _schoolWindow(),
                        Container(
                          width: 27,
                          height: 39,
                          decoration: const BoxDecoration(
                            color: Color(0xFFB9D3F1),
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(13),
                            ),
                          ),
                          child: const Icon(
                            Icons.door_front_door,
                            color: Color(0xFF245DA8),
                            size: 18,
                          ),
                        ),
                        _schoolWindow(),
                        _schoolWindow(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: 78,
            child: Icon(
              Icons.account_balance,
              size: 27,
              color: Colors.blue.shade800,
            ),
          ),
        ],
      ),
    );
  }

  static Widget _schoolWindow() => Container(
    width: 19,
    height: 23,
    decoration: BoxDecoration(
      color: const Color(0xFFB9DFF5),
      border: Border.all(color: const Color(0xFF245DA8), width: 1.2),
      borderRadius: BorderRadius.circular(3),
    ),
  );
}

// ============================================================
// FEATURE ITEM MODEL
// ============================================================

class _FeatureItem {
  final String title;

  final IconData icon;

  final VoidCallback onTap;

  const _FeatureItem(this.title, this.icon, this.onTap);
}

// ============================================================
// STATISTICS CARD
// ============================================================

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE8EDF5)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF17213B).withValues(alpha: 0.035),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: color,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.blueGrey.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_outward_rounded,
                size: 13,
                color: Colors.blueGrey.shade300,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// OVERVIEW ITEM
// ============================================================

class _OverviewItem extends StatelessWidget {
  final String title;

  final String value;

  final Color color;

  final IconData icon;

  const _OverviewItem({
    required this.title,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 20),
        ),

        const SizedBox(height: 5),

        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),

        Text(title, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }
}

// ============================================================
// PERIOD CHIP
// ============================================================

class _PeriodChip extends StatelessWidget {
  final String label;

  final String value;

  final bool selected;

  final VoidCallback onTap;

  const _PeriodChip({
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,

      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF245DB5) : const Color(0xFFF2F5FA),
          borderRadius: BorderRadius.circular(12),
          boxShadow:
          selected
              ? [
            BoxShadow(
              color: const Color(0xFF245DB5).withValues(alpha: 0.18),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ]
              : null,
        ),

        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.grey.shade700,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
