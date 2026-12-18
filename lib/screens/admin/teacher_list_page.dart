import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'assign_class_to_teacher_page.dart';

class TeacherListPage extends StatefulWidget {
  final String schoolId;
  final bool isAssignMode;
  final bool isSubjectAssignMode;

  const TeacherListPage({
    super.key,
    required this.schoolId,
    this.isAssignMode = false,
    this.isSubjectAssignMode = false,
  });

  @override
  State<TeacherListPage> createState() => _TeacherListPageState();
}

class _TeacherListPageState extends State<TeacherListPage> {
  static const Color _primary = Color(0xFF3157D5);
  static const Color _ink = Color(0xFF17233C);
  static const Color _muted = Color(0xFF718096);
  static const Color _canvas = Color(0xFFF5F7FC);

  String _searchQuery = '';
  String? _selectedDepartmentFilter;
  List<String> _availableDepartments = [];
  final Set<String> _selectedTeacherIds = <String>{};
  bool _isDeleting = false;

  CollectionReference<Map<String, dynamic>> get _teachersCollection =>
      FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('teachers');

  @override
  void initState() {
    super.initState();
    _loadDepartments();
  }

  Future<void> _loadDepartments() async {
    try {
      final snapshot = await _teachersCollection.get();
      final departments = <String>{};
      for (final doc in snapshot.docs) {
        final value = doc.data()['department']?.toString().trim() ?? '';
        if (value.isNotEmpty) departments.add(value);
      }
      if (!mounted) return;
      setState(() => _availableDepartments = departments.toList()..sort());
    } catch (e) {
      debugPrint('Error loading departments: $e');
    }
  }

  Future<bool> _confirmDelete({
    required String title,
    required String message,
  }) async {
    if (!mounted) return false;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete'),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _deleteTeacher(String teacherId, String teacherName) async {
    final confirmed = await _confirmDelete(
      title: 'Delete teacher?',
      message: 'Are you sure you want to delete $teacherName? This action cannot be undone.',
    );
    if (!confirmed) return;

    try {
      await _teachersCollection.doc(teacherId).delete();
      if (!mounted) return;
      setState(() => _selectedTeacherIds.remove(teacherId));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$teacherName deleted successfully')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to delete teacher: $e')),
      );
    }
  }

  Future<void> _deleteSelectedTeachers() async {
    if (_selectedTeacherIds.isEmpty || _isDeleting) return;

    final count = _selectedTeacherIds.length;
    final confirmed = await _confirmDelete(
      title: 'Delete selected teachers?',
      message: 'Permanently delete $count selected teacher${count == 1 ? '' : 's'}? This action cannot be undone.',
    );
    if (!confirmed) return;

    setState(() => _isDeleting = true);
    try {
      final ids = _selectedTeacherIds.toList();
      // Firestore batches support up to 500 writes. Keep each batch below that limit.
      for (var start = 0; start < ids.length; start += 450) {
        final end = (start + 450 < ids.length) ? start + 450 : ids.length;
        final batch = FirebaseFirestore.instance.batch();
        for (final id in ids.sublist(start, end)) {
          batch.delete(_teachersCollection.doc(id));
        }
        await batch.commit();
      }

      if (!mounted) return;
      setState(() {
        _selectedTeacherIds.clear();
        _isDeleting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$count teacher${count == 1 ? '' : 's'} deleted successfully')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bulk delete failed: $e')),
      );
    }
  }


  String _getPageTitle() {
    if (widget.isSubjectAssignMode) return 'Assign Subjects';
    if (widget.isAssignMode) return 'Select Teacher';
    return 'Teacher Directory';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _canvas,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        elevation: 0,
        titleSpacing: 20,
        title: Text(_getPageTitle(),
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        actions: [
          if (!widget.isAssignMode &&
              !widget.isSubjectAssignMode &&
              _selectedTeacherIds.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: IconButton(
                tooltip: 'Delete selected teachers',
                onPressed: _isDeleting ? null : _deleteSelectedTeachers,
                icon: _isDeleting
                    ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                    : Badge(
                    label: Text('${_selectedTeacherIds.length}'),
                    child: const Icon(Icons.delete_sweep_outlined)),
              ),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: () {
              setState(() {});
              _loadDepartments();
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Column(
              children: [
                _buildHero(),
                _buildToolbar(),
                Expanded(child: _buildTeacherList()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHero() {
    final title = widget.isSubjectAssignMode
        ? 'Subject allocation'
        : widget.isAssignMode
        ? 'Class allocation'
        : 'Your teaching team';
    final subtitle = widget.isSubjectAssignMode
        ? 'Select a teacher to manage their subject responsibilities.'
        : widget.isAssignMode
        ? 'Choose a teacher and manage their class assignments.'
        : 'Manage staff profiles, departments and teaching assignments.';
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF203B91), Color(0xFF4169E1), Color(0xFF6388F0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: _primary.withValues(alpha: .18),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .15),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: Colors.white.withValues(alpha: .18)),
            ),
            child: const Icon(Icons.groups_rounded,
                color: Colors.white, size: 29),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                Text(subtitle,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: .86),
                        fontSize: 13,
                        height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Column(
        children: [
          TextField(
            onChanged: (value) =>
                setState(() => _searchQuery = value.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: 'Search by name, email or phone',
              hintStyle: const TextStyle(color: Color(0xFF9AA5B5), fontSize: 14),
              prefixIcon: const Icon(Icons.search_rounded, color: _primary),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                  onPressed: () => setState(() => _searchQuery = ''),
                  icon: const Icon(Icons.close_rounded)),
              filled: true,
              fillColor: Colors.white,
              contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: const BorderSide(color: Color(0xFFE7EBF3))),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: const BorderSide(color: Color(0xFFE7EBF3))),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: const BorderSide(color: _primary, width: 1.4)),
            ),
          ),
          if (_availableDepartments.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _departmentChip('All departments', null),
                  ..._availableDepartments
                      .map((department) => _departmentChip(department, department)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _departmentChip(String label, String? value) {
    final selected = _selectedDepartmentFilter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _selectedDepartmentFilter = value),
        showCheckmark: false,
        labelStyle: TextStyle(
          color: selected ? Colors.white : const Color(0xFF596579),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        selectedColor: _primary,
        backgroundColor: Colors.white,
        side: BorderSide(
            color: selected ? _primary : const Color(0xFFE5EAF2)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
    );
  }

  Widget _buildTeacherList() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _teachersCollection.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _messageState(
            Icons.cloud_off_rounded,
            'Unable to load teachers',
            'Please check your connection and try again.',
          );
        }
        final allTeachers = snapshot.data?.docs ?? [];
        var teachers = allTeachers.where((doc) {
          final data = doc.data();
          final name = (data['name'] ?? data['teacherName'] ?? '')
              .toString()
              .toLowerCase();
          final email = (data['email'] ?? '').toString().toLowerCase();
          final phone = (data['phone'] ?? '').toString().toLowerCase();
          final department = (data['department'] ?? '').toString();
          final matchesSearch = _searchQuery.isEmpty ||
              name.contains(_searchQuery) ||
              email.contains(_searchQuery) ||
              phone.contains(_searchQuery);
          final matchesDepartment = _selectedDepartmentFilter == null ||
              department == _selectedDepartmentFilter;
          return matchesSearch && matchesDepartment;
        }).toList();

        if (allTeachers.isEmpty) {
          return _messageState(Icons.school_outlined, 'No teachers yet',
              'Add teachers to your school to see them listed here.');
        }
        if (teachers.isEmpty) {
          return _messageState(Icons.search_off_rounded, 'No matching teachers',
              'Try changing your search or department filter.');
        }

        return RefreshIndicator(
          onRefresh: _loadDepartments,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    const Text('TEACHER RECORDS',
                        style: TextStyle(
                            color: _muted,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1)),
                    const Spacer(),
                    Text('${teachers.length} of ${allTeachers.length}',
                        style: const TextStyle(
                            color: _muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              ...teachers.map((doc) => _teacherCard(doc)),
            ],
          ),
        );
      },
    );
  }

  Widget _teacherCard(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final name =
    (data['name'] ?? data['teacherName'] ?? 'Teacher').toString();
    final email = (data['email'] ?? '').toString();
    final phone = (data['phone'] ?? '').toString();
    final department = (data['department'] ?? '').toString();
    final subjects = (data['subjects'] as List? ?? [])
        .map((item) => item.toString())
        .toList();
    final classes = data['assignedClasses'] as List? ?? [];
    final selectionMode = widget.isAssignMode || widget.isSubjectAssignMode;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8ECF3)),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF1C2B4A).withValues(alpha: .035),
              blurRadius: 14,
              offset: const Offset(0, 5)),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: selectionMode
            ? () {
          if (widget.isSubjectAssignMode) {
            _showSubjectAssignmentDialog(doc.id, name, subjects);
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AssignClassToTeacherPage(
                  schoolId: widget.schoolId,
                  teacherId: doc.id,
                  teacherName: name,
                ),
              ),
            );
          }
        }
            : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!selectionMode)
                Padding(
                  padding: const EdgeInsets.only(right: 10, top: 8),
                  child: Checkbox(
                    value: _selectedTeacherIds.contains(doc.id),
                    activeColor: _primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5)),
                    onChanged: (value) => setState(() {
                      if (value == true) {
                        _selectedTeacherIds.add(doc.id);
                      } else {
                        _selectedTeacherIds.remove(doc.id);
                      }
                    }),
                  ),
                ),
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [Color(0xFFE7EDFF), Color(0xFFF0F3FF)]),
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(
                  name.trim().isEmpty ? 'T' : name.trim()[0].toUpperCase(),
                  style: const TextStyle(
                      color: _primary,
                      fontSize: 21,
                      fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: _ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w800)),
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _detailLine(Icons.mail_outline_rounded, email),
                    ],
                    if (phone.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      _detailLine(Icons.phone_outlined, phone),
                    ],
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (department.isNotEmpty)
                          _infoPill(Icons.apartment_rounded, department,
                              const Color(0xFFEDEAFF), const Color(0xFF6750A4)),
                        if (classes.isNotEmpty)
                          _infoPill(Icons.class_outlined,
                              '${classes.length} ${classes.length == 1 ? 'class' : 'classes'}',
                              const Color(0xFFFFF2E2), const Color(0xFFB66A16)),
                        ...subjects.take(3).map((subject) => _infoPill(
                            Icons.menu_book_outlined,
                            subject,
                            const Color(0xFFE8F6EF),
                            const Color(0xFF26845B))),
                        if (subjects.length > 3)
                          _infoPill(Icons.more_horiz_rounded,
                              '+${subjects.length - 3}',
                              const Color(0xFFF0F2F6),
                              const Color(0xFF667085)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (widget.isSubjectAssignMode)
                _modeBadge('Subjects', const Color(0xFF7256C8))
              else if (widget.isAssignMode)
                _modeBadge('Assign', _primary)
              else
                PopupMenuButton<String>(
                  tooltip: 'Teacher actions',
                  icon: const Icon(Icons.more_horiz_rounded, color: _muted),
                  onSelected: (action) {
                    if (action == 'edit') _editTeacher(doc.id, data);
                    if (action == 'delete') _deleteTeacher(doc.id, name);
                    if (action == 'assign') {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AssignClassToTeacherPage(
                            schoolId: widget.schoolId,
                            teacherId: doc.id,
                            teacherName: name,
                          ),
                        ),
                      );
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit details')),
                    PopupMenuItem(
                        value: 'assign', child: Text('Assign classes')),
                    PopupMenuItem(
                        value: 'delete', child: Text('Delete teacher')),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailLine(IconData icon, String value) => Row(
    children: [
      Icon(icon, size: 14, color: const Color(0xFF8994A6)),
      const SizedBox(width: 6),
      Expanded(
        child: Text(value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 12)),
      ),
    ],
  );

  Widget _infoPill(
      IconData icon, String label, Color background, Color foreground) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
            color: background, borderRadius: BorderRadius.circular(8)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 4),
            Text(label,
                style: TextStyle(
                    color: foreground,
                    fontSize: 10,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      );

  Widget _modeBadge(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(9)),
    child: Text(label,
        style: TextStyle(
            color: color, fontSize: 11, fontWeight: FontWeight.w800)),
  );

  Widget _messageState(IconData icon, String title, String subtitle) =>
      Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                    color: const Color(0xFFEAF0FF),
                    borderRadius: BorderRadius.circular(22)),
                child: Icon(icon, size: 34, color: _primary),
              ),
              const SizedBox(height: 18),
              Text(title,
                  style: const TextStyle(
                      color: _ink, fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 7),
              Text(subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: _muted, fontSize: 13, height: 1.5)),
            ],
          ),
        ),
      );

  void _showSubjectAssignmentDialog(String teacherId, String teacherName, List<dynamic> currentSubjects) {
    List<String> availableSubjects = [
      "Tamil", "English", "Mathematics", "Physics", "Chemistry",
      "Biology", "History", "Geography", "Computer Science",
      "Accountancy", "Commerce", "Economics", "Physical Education",
      "Art", "Music",
    ];

    List<String> selectedSubjects = List<String>.from(currentSubjects.map((s) => s.toString()));

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text("Assign Subjects to $teacherName"),
            content: SizedBox(
              width: double.maxFinite,
              height: 300,
              child: Column(
                children: [
                  const Text(
                    "Select subjects taught by this teacher",
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.builder(
                      itemCount: availableSubjects.length,
                      itemBuilder: (context, index) {
                        final subject = availableSubjects[index];
                        final isSelected = selectedSubjects.contains(subject);
                        return CheckboxListTile(
                          title: Text(subject),
                          value: isSelected,
                          onChanged: (selected) {
                            setStateDialog(() {
                              if (selected == true) {
                                selectedSubjects.add(subject);
                              } else {
                                selectedSubjects.remove(subject);
                              }
                            });
                          },
                          activeColor: Colors.purple,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () async {
                  await _updateTeacherSubjects(teacherId, selectedSubjects);
                  if (mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Subjects updated successfully"),
                        backgroundColor: Colors.green,
                      ),
                    );
                    setState(() {});
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.purple,
                  foregroundColor: Colors.white,
                ),
                child: const Text("Save"),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _updateTeacherSubjects(String teacherId, List<String> subjects) async {
    await FirebaseFirestore.instance
        .collection('schools')
        .doc(widget.schoolId)
        .collection('teachers')
        .doc(teacherId)
        .update({
      'subjects': subjects,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }


  Future<void> _showTeacherUpdatedDialog(String teacherName) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 14,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 28, 26, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 70,
                height: 70,
                decoration: const BoxDecoration(
                  color: Color(0xFFE8F6EE),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_rounded, color: Color(0xFF218653), size: 40),
              ),
              const SizedBox(height: 18),
              const Text(
                'Teacher Details Updated!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF202938),
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                '$teacherName\'s information has been updated successfully.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF687386),
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF218653),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  ),
                  child: const Text('Done', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editTeacher(
      String teacherId,
      Map<String, dynamic> currentData,
      ) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(
      text: (currentData['name'] ?? currentData['teacherName'] ?? '').toString(),
    );
    final phoneController = TextEditingController(
      text: (currentData['phone'] ?? '').toString(),
    );
    final qualificationController = TextEditingController(
      text: (currentData['qualification'] ?? '').toString(),
    );
    final experienceController = TextEditingController(
      text: (currentData['experience'] ?? '').toString(),
    );
    final addressController = TextEditingController(
      text: (currentData['address'] ?? '').toString(),
    );

    String? gender = currentData['gender']?.toString();
    const genders = ['Male', 'Female', 'Other'];
    if (gender != null && !genders.contains(gender)) gender = null;

    String? department = currentData['department']?.toString();
    const departments = [
      'Tamil', 'English', 'Mathematics', 'Science', 'Physics',
      'Chemistry', 'Biology', 'History', 'Geography',
      'Computer Science', 'Accountancy', 'Commerce', 'Economics',
      'Physical Education', 'Arts', 'Music',
    ];
    if (department != null && !departments.contains(department)) {
      department = null;
    }

    final subjects = <String>[
      'Tamil', 'English', 'Mathematics', 'Physics', 'Chemistry',
      'Biology', 'History', 'Geography', 'Computer Science',
      'Accountancy', 'Commerce', 'Economics', 'Physical Education',
      'Art', 'Music',
    ];
    final selectedSubjects = List<String>.from(
      (currentData['subjects'] as List? ?? []).map((e) => e.toString()),
    );
    for (final subject in selectedSubjects) {
      if (!subjects.contains(subject)) subjects.add(subject);
    }

    DateTime? joiningDate;
    final rawDate = currentData['joiningDate'];
    if (rawDate is Timestamp) {
      joiningDate = rawDate.toDate();
    } else if (rawDate is String && rawDate.isNotEmpty) {
      joiningDate = DateTime.tryParse(rawDate);
    }

    bool saving = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: !saving,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.edit_note_rounded, color: Color(0xFF2457C5)),
              SizedBox(width: 10),
              Expanded(child: Text('Edit Teacher Details')),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameController,
                      decoration: const InputDecoration(labelText: 'Full Name *'),
                      validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Enter teacher name' : null,
                    ),
                    TextFormField(
                      controller: phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Phone Number'),
                    ),
                    DropdownButtonFormField<String>(
                      value: gender,
                      decoration: const InputDecoration(labelText: 'Gender'),
                      items: genders.map((v) =>
                          DropdownMenuItem(value: v, child: Text(v))).toList(),
                      onChanged: (v) => setDialogState(() => gender = v),
                    ),
                    DropdownButtonFormField<String>(
                      value: department,
                      decoration: const InputDecoration(labelText: 'Department'),
                      items: departments.map((v) =>
                          DropdownMenuItem(value: v, child: Text(v))).toList(),
                      onChanged: (v) => setDialogState(() => department = v),
                    ),
                    TextFormField(
                      controller: qualificationController,
                      decoration: const InputDecoration(labelText: 'Qualification'),
                    ),
                    TextFormField(
                      controller: experienceController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Years of Experience'),
                    ),
                    TextFormField(
                      controller: addressController,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Address'),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Subjects', style: Theme.of(context).textTheme.titleSmall),
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      children: subjects.map((subject) => FilterChip(
                        label: Text(subject),
                        selected: selectedSubjects.contains(subject),
                        onSelected: (selected) => setDialogState(() {
                          if (selected) {
                            if (!selectedSubjects.contains(subject)) {
                              selectedSubjects.add(subject);
                            }
                          } else {
                            selectedSubjects.remove(subject);
                          }
                        }),
                      )).toList(),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(joiningDate == null
                              ? 'Joining date: Not set'
                              : 'Joining date: ${joiningDate!.day}/${joiningDate!.month}/${joiningDate!.year}'),
                        ),
                        TextButton(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: dialogContext,
                              initialDate: joiningDate ?? DateTime.now(),
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now(),
                            );
                            if (picked != null) {
                              setDialogState(() => joiningDate = picked);
                            }
                          },
                          child: const Text('Choose date'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: saving ? null : () async {
                if (!formKey.currentState!.validate()) return;
                setDialogState(() => saving = true);
                try {
                  final updates = <String, dynamic>{
                    'name': nameController.text.trim(),
                    'phone': phoneController.text.trim(),
                    'gender': gender,
                    'department': department,
                    'qualification': qualificationController.text.trim(),
                    'experience': experienceController.text.trim(),
                    'address': addressController.text.trim(),
                    'subjects': selectedSubjects,
                    'joiningDate': joiningDate == null
                        ? null
                        : '${joiningDate!.year}-${joiningDate!.month.toString().padLeft(2, '0')}-${joiningDate!.day.toString().padLeft(2, '0')}',
                    'updatedAt': FieldValue.serverTimestamp(),
                  };
                  await _teachersCollection.doc(teacherId).update(updates);
                  if (!mounted) return;
                  Navigator.pop(dialogContext);
                  await _loadDepartments();
                  if (!mounted) return;
                  await _showTeacherUpdatedDialog(
                    nameController.text.trim().isEmpty
                        ? 'Teacher'
                        : nameController.text.trim(),
                  );
                } catch (e) {
                  setDialogState(() => saving = false);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Unable to update teacher: $e')),
                  );
                }
              },
              icon: saving
                  ? const SizedBox(
                width: 16, height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
                  : const Icon(Icons.save_outlined),
              label: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );

    nameController.dispose();
    phoneController.dispose();
    qualificationController.dispose();
    experienceController.dispose();
    addressController.dispose();
  }


}
