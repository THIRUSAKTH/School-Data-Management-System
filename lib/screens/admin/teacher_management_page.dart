import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'admin_add_teacher_page.dart';
import 'teacher_list_page.dart';

class TeacherManagementPage extends StatefulWidget {
  final String schoolId;

  const TeacherManagementPage({super.key, required this.schoolId});

  @override
  State<TeacherManagementPage> createState() => _TeacherManagementPageState();
}

class _TeacherManagementPageState extends State<TeacherManagementPage> {
  int _teacherCount = 0;
  int _activeTeachers = 0;
  int _totalAssignedClasses = 0;
  bool _isLoadingStats = true;

  static const Color _navy = Color(0xFF172554);
  static const Color _primary = Color(0xFF3659C9);
  static const Color _page = Color(0xFFF5F7FB);
  static const Color _muted = Color(0xFF748096);

  @override
  void initState() {
    super.initState();
    _loadStatistics();
  }

  Future<void> _loadStatistics() async {
    if (!mounted) return;
    setState(() => _isLoadingStats = true);
    try {
      final snapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('teachers')
          .get();

      int active = 0;
      int classes = 0;
      for (final doc in snapshot.docs) {
        final data = doc.data();
        if (data['isActive'] != false) active++;
        final assigned = data['assignedClasses'];
        if (assigned is List) classes += assigned.length;
      }

      if (!mounted) return;
      setState(() {
        _teacherCount = snapshot.docs.length;
        _activeTeachers = active;
        _totalAssignedClasses = classes;
        _isLoadingStats = false;
      });
    } catch (e) {
      debugPrint('Error loading teacher statistics: $e');
      if (mounted) setState(() => _isLoadingStats = false);
    }
  }

  Future<void> _openAddTeacher() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => AdminAddTeacherPage(schoolId: widget.schoolId),
      ),
    );
    if (!mounted) return;
    if (result == true) {
      await _loadStatistics();
      if (!mounted) return;
      _showTeacherAddedSuccessDialog();
    }
  }

  void _showTeacherAddedSuccessDialog() {
    showDialog<void>(
      context: context,
      builder:
          (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 66,
                width: 66,
                decoration: const BoxDecoration(
                  color: Color(0xFFE9F7EF),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Color(0xFF16834A),
                  size: 36,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Teacher added successfully',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _navy,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'The teacher profile has been saved to your school records.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted, height: 1.5, fontSize: 13),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: const Text(
                    'Done',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _page,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        foregroundColor: _navy,
        titleSpacing: 20,
        title: const Text(
          'Teacher Management',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh statistics',
            onPressed: _loadStatistics,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddTeacher,
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        elevation: 3,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text(
          'Add Teacher',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = constraints.maxWidth >= 1000 ? 32.0 : 18.0;
            return RefreshIndicator(
              onRefresh: _loadStatistics,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(horizontal, 22, horizontal, 100),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHero(),
                        const SizedBox(height: 22),
                        _sectionHeading(
                          'Overview',
                          'A snapshot of your teaching staff',
                        ),
                        const SizedBox(height: 13),
                        _buildStatistics(constraints.maxWidth),
                        const SizedBox(height: 28),
                        _sectionHeading(
                          'Management tools',
                          'Quick access to your teacher operations',
                        ),
                        const SizedBox(height: 13),
                        _buildActions(constraints.maxWidth),
                        const SizedBox(height: 28),
                        _buildRecentActivity(),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHero() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF172554), Color(0xFF344FA8), Color(0xFF496BD5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x202B459B),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 58,
            width: 58,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            child: const Icon(
              Icons.co_present_rounded,
              color: Colors.white,
              size: 29,
            ),
          ),
          const SizedBox(width: 17),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Teaching staff',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Manage teacher profiles, class assignments and subject responsibilities.',
                  style: TextStyle(
                    color: Color(0xFFDCE5FF),
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeading(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _navy,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: _muted, fontSize: 12)),
      ],
    );
  }

  Widget _buildStatistics(double availableWidth) {
    final items = [
      _StatInfo(
        'Total teachers',
        _teacherCount.toString(),
        Icons.groups_2_rounded,
        const Color(0xFF4164CC),
      ),
      _StatInfo(
        'Active teachers',
        _activeTeachers.toString(),
        Icons.verified_user_rounded,
        const Color(0xFF159565),
      ),
      _StatInfo(
        'Classes assigned',
        _totalAssignedClasses.toString(),
        Icons.meeting_room_rounded,
        const Color(0xFFD18A24),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Keep all three overview cards visible together on every screen size.
        final compact = constraints.maxWidth < 600;
        return Row(
          // A SingleChildScrollView gives its child unbounded height.
          // Do not use CrossAxisAlignment.stretch here; it makes the cards
          // request infinite height. Let each card determine its own height.
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _buildStatCard(items[i], compact: compact),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildStatCard(_StatInfo info, {bool compact = false}) {
    if (compact) {
      return Container(
        constraints: const BoxConstraints(minHeight: 132),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE9EDF4)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              height: 34,
              width: 34,
              decoration: BoxDecoration(
                color: info.color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(info.icon, color: info.color, size: 19),
            ),
            const SizedBox(height: 8),
            _isLoadingStats
                ? Container(
              height: 21,
              width: 34,
              decoration: BoxDecoration(
                color: const Color(0xFFEEF1F6),
                borderRadius: BorderRadius.circular(5),
              ),
            )
                : FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                info.value,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              info.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _muted,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE9EDF4)),
      ),
      child: Row(
        children: [
          Container(
            height: 46,
            width: 46,
            decoration: BoxDecoration(
              color: info.color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(info.icon, color: info.color, size: 23),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _isLoadingStats
                    ? Container(
                  height: 22,
                  width: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF1F6),
                    borderRadius: BorderRadius.circular(5),
                  ),
                )
                    : Text(
                  info.value,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  info.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActions(double availableWidth) {
    final actions = [
      _ActionInfo(
        'Teachers list',
        'View profiles and manage staff records',
        Icons.badge_outlined,
        const Color(0xFF4164CC),
            () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TeacherListPage(schoolId: widget.schoolId),
            ),
          );
          if (mounted) _loadStatistics();
        },
      ),
      _ActionInfo(
        'Assign classes',
        'Allocate classes to the right teachers',
        Icons.class_outlined,
        const Color(0xFFD18A24),
            () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (_) => TeacherListPage(
                schoolId: widget.schoolId,
                isAssignMode: true,
              ),
            ),
          );
          if (mounted) _loadStatistics();
        },
      ),
      _ActionInfo(
        'Manage subjects',
        'Review and update teacher subject assignments',
        Icons.menu_book_rounded,
        const Color(0xFF8055C7),
            () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TeacherListPage(schoolId: widget.schoolId),
            ),
          );
          if (mounted) _loadStatistics();
        },
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 850 ? 3 : 1;
        final width =
        columns == 1
            ? constraints.maxWidth
            : (constraints.maxWidth - 24) / 3;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children:
          actions
              .map(
                (action) =>
                SizedBox(width: width, child: _buildActionCard(action)),
          )
              .toList(),
        );
      },
    );
  }

  Widget _buildActionCard(_ActionInfo action) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: action.onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE9EDF4)),
          ),
          child: Row(
            children: [
              Container(
                height: 48,
                width: 48,
                decoration: BoxDecoration(
                  color: action.color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(action.icon, color: action.color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      action.title,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      action.subtitle,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Color(0xFF9AA4B5),
                size: 15,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentActivity() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream:
      FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('teachers')
          .orderBy('createdAt', descending: true)
          .limit(5)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _recentCard(
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return _recentCard(
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Unable to load recent teachers.',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ),
          );
        }

        final teachers = snapshot.data?.docs ?? [];
        if (teachers.isEmpty) return const SizedBox.shrink();

        return _recentCard(
          Column(
            children: [
              for (int i = 0; i < teachers.take(3).length; i++) ...[
                if (i > 0) const Divider(height: 18, color: Color(0xFFEEF1F5)),
                _buildTeacherTile(teachers[i].data()),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _recentCard(Widget child) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFE9EDF4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.history_rounded, color: _primary, size: 20),
              SizedBox(width: 9),
              Text(
                'Recently added teachers',
                style: TextStyle(
                  color: _navy,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          child,
        ],
      ),
    );
  }

  Widget _buildTeacherTile(Map<String, dynamic> data) {
    final name = (data['name'] ?? 'Unknown').toString();
    final email = (data['email'] ?? '').toString();
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'T';

    return Row(
      children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: const Color(0xFFEAF0FF),
          child: Text(
            initial,
            style: const TextStyle(
              color: _primary,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _navy,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (email.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        const Icon(
          Icons.check_circle_outline_rounded,
          color: Color(0xFF159565),
          size: 18,
        ),
      ],
    );
  }
}

class _StatInfo {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatInfo(this.label, this.value, this.icon, this.color);
}

class _ActionInfo {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionInfo(
      this.title,
      this.subtitle,
      this.icon,
      this.color,
      this.onTap,
      );
}
