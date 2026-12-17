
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
  String _searchQuery = "";
  String? _selectedDepartmentFilter;
  List<String> _availableDepartments = [];
  final Set<String> _selectedTeacherIds = <String>{};
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _loadDepartments();
  }

  Future<void> _loadDepartments() async {
    try {
      final teachersSnapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('teachers')
          .get();

      final Set<String> departments = {};
      for (var doc in teachersSnapshot.docs) {
        final data = doc.data();
        final dept = data['department'] as String?;
        if (dept != null && dept.isNotEmpty) {
          departments.add(dept);
        }
      }

      if (!mounted) return;
      setState(() {
        _availableDepartments = departments.toList()..sort();
      });
    } catch (e) {
      debugPrint('Error loading departments: $e');
    }
  }


  CollectionReference<Map<String, dynamic>> get _teachersCollection =>
      FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('teachers');

  Future<bool> _confirmDelete({
    required String title,
    required String message,
  }) async {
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
    if (widget.isSubjectAssignMode) {
      return "Assign Subjects";
    } else if (widget.isAssignMode) {
      return "Select Teacher";
    }
    return "Teachers";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: Text(
          _getPageTitle(),
          style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.2),
        ),
        backgroundColor: const Color(0xFF2457C5),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (!widget.isAssignMode && !widget.isSubjectAssignMode &&
              _selectedTeacherIds.isNotEmpty)
            IconButton(
              tooltip: "Delete selected teachers",
              onPressed: _isDeleting ? null : _deleteSelectedTeachers,
              icon: _isDeleting
                  ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
                  : Badge(
                label: Text('${_selectedTeacherIds.length}'),
                child: const Icon(Icons.delete_sweep_outlined),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() {}),
            tooltip: "Refresh",
          ),
        ],
      ),
      body: Column(
        children: [
          _buildPageIntro(),
          _buildSearchBar(),
          if (_availableDepartments.isNotEmpty) _buildDepartmentFilter(),
          _buildTeacherCount(),
          Expanded(child: _buildTeacherList()),
        ],
      ),
    );
  }

  Widget _buildPageIntro() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2457C5), Color(0xFF4388E8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2457C5).withValues(alpha: 0.18),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.groups_rounded, color: Colors.white, size: 27),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.isSubjectAssignMode
                      ? 'Manage Teacher Subjects'
                      : widget.isAssignMode
                      ? 'Assign Classes to Teachers'
                      : 'Your Teaching Team',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.isSubjectAssignMode
                      ? 'Choose a teacher to update their subjects.'
                      : widget.isAssignMode
                      ? 'Choose a teacher to manage class assignments.'
                      : 'View, search and manage teacher information.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: TextField(
        decoration: InputDecoration(
          hintText: "Search by name, email, or phone...",
          prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF2457C5)),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
            icon: const Icon(Icons.clear),
            onPressed: () {
              setState(() => _searchQuery = "");
            },
          )
              : null,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Color(0xFFE3E8F1)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Color(0xFFE3E8F1)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Color(0xFF2457C5), width: 1.5),
          ),
        ),
        onChanged: (value) {
          setState(() => _searchQuery = value.toLowerCase());
        },
      ),
    );
  }

  Widget _buildDepartmentFilter() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      height: 45,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _availableDepartments.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: const Text("All"),
                selected: _selectedDepartmentFilter == null,
                onSelected: (_) {
                  setState(() {
                    _selectedDepartmentFilter = null;
                  });
                },
                backgroundColor: Colors.grey.shade100,
                selectedColor: Colors.blue.shade100,
                checkmarkColor: Colors.blue,
              ),
            );
          }

          final department = _availableDepartments[index - 1];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(department),
              selected: _selectedDepartmentFilter == department,
              onSelected: (selected) {
                setState(() {
                  _selectedDepartmentFilter = selected ? department : null;
                });
              },
              backgroundColor: Colors.grey.shade100,
              selectedColor: Colors.blue.shade100,
              checkmarkColor: Colors.blue,
            ),
          );
        },
      ),
    );
  }

  Widget _buildTeacherCount() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('teachers')
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const SizedBox.shrink();
        }

        int count = snapshot.data!.docs.length;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.school, size: 16, color: Colors.grey),
              const SizedBox(width: 4),
              Text(
                "$count Teacher${count != 1 ? 's' : ''}",
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTeacherList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('teachers')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Unable to load teachers. Please check your connection and try again.\n${snapshot.error}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          );
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _emptyState();
        }

        var teachers = snapshot.data!.docs;

        // Apply search filter
        if (_searchQuery.isNotEmpty) {
          teachers = teachers.where((teacher) {
            final data = teacher.data() as Map<String, dynamic>;
            final name = (data['name'] ?? '').toString().toLowerCase();
            final email = (data['email'] ?? '').toString().toLowerCase();
            final phone = (data['phone'] ?? '').toString().toLowerCase();
            return name.contains(_searchQuery) ||
                email.contains(_searchQuery) ||
                phone.contains(_searchQuery);
          }).toList();
        }

        // Apply department filter
        if (_selectedDepartmentFilter != null) {
          teachers = teachers.where((teacher) {
            final data = teacher.data() as Map<String, dynamic>;
            final dept = (data['department'] ?? '').toString();
            return dept == _selectedDepartmentFilter;
          }).toList();
        }

        if (teachers.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.search_off, size: 64, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                Text(
                  "No teachers found",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Try a different search term",
                  style: TextStyle(color: Colors.grey.shade500),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            setState(() {});
            await _loadDepartments();
          },
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: teachers.length,
            itemBuilder: (context, index) {
              final doc = teachers[index];
              final data = doc.data() as Map<String, dynamic>;

              final name = (data['name'] ?? data['teacherName'] ?? "Teacher").toString();
              final email = (data['email'] ?? "").toString();
              final phone = (data['phone'] ?? "").toString();
              final subjects = data['subjects'] as List? ?? [];
              final department = (data['department'] ?? "").toString();
              final assignedClasses = data['assignedClasses'] as List? ?? [];

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: Color(0xFFE8EDF5)),
                ),
                child: InkWell(
                  onTap: widget.isAssignMode || widget.isSubjectAssignMode
                      ? () {
                    if (widget.isSubjectAssignMode) {
                      _showSubjectAssignmentDialog(doc.id, name, subjects);
                    } else if (widget.isAssignMode) {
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
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        if (!widget.isAssignMode && !widget.isSubjectAssignMode)
                          Checkbox(
                            value: _selectedTeacherIds.contains(doc.id),
                            onChanged: (selected) {
                              setState(() {
                                if (selected == true) {
                                  _selectedTeacherIds.add(doc.id);
                                } else {
                                  _selectedTeacherIds.remove(doc.id);
                                }
                              });
                            },
                          ),
                        // Avatar
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF1FF),
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: Center(
                            child: Text(
                              name.isNotEmpty ? name[0].toUpperCase() : "T",
                              style: TextStyle(
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF2457C5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),

                        // Teacher Info
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),

                              if (email.isNotEmpty)
                                Row(
                                  children: [
                                    const Icon(Icons.email, size: 14, color: Colors.grey),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        email,
                                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),

                              if (phone.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.phone, size: 14, color: Colors.grey),
                                      const SizedBox(width: 4),
                                      Text(
                                        phone,
                                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),

                              if (subjects.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Wrap(
                                    spacing: 4,
                                    runSpacing: 4,
                                    children: subjects.take(2).map((subject) {
                                      return Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.green.shade100,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          subject.toString(),
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.green.shade700,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),

                              if (department.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    "Dept: $department",
                                    style: const TextStyle(fontSize: 11, color: Colors.purple),
                                  ),
                                ),

                              if (assignedClasses.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    "${assignedClasses.length} Class${assignedClasses.length != 1 ? 'es' : ''} Assigned",
                                    style: const TextStyle(fontSize: 11, color: Colors.orange),
                                  ),
                                ),
                            ],
                          ),
                        ),

                        // Action Button
                        if (widget.isSubjectAssignMode)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.purple,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              "Subjects",
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          )
                        else if (widget.isAssignMode)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.blue,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              "Assign",
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          )
                        else
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit teacher',
                                icon: const Icon(Icons.edit_outlined,
                                    color: Colors.blue, size: 21),
                                onPressed: () => _editTeacher(doc.id, data),
                              ),
                              IconButton(
                                tooltip: 'Delete teacher',
                                icon: const Icon(Icons.delete_outline,
                                    color: Colors.red, size: 21),
                                onPressed: _isDeleting
                                    ? null
                                    : () => _deleteTeacher(doc.id, name),
                              ),
                              IconButton(
                                tooltip: 'Assign class',
                                icon: const Icon(Icons.arrow_forward_ios,
                                    size: 16, color: Colors.grey),
                                onPressed: () {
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
                                },
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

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

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.school_outlined, size: 80, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            "No teachers added yet",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Add teachers to get started",
            style: TextStyle(color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }
}
