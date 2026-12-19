import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

bool _hasApplicableSection(String? section) {
  final value = section?.trim() ?? '';
  if (value.isEmpty) return false;

  final normalized = value.toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
  return normalized != 'NA' &&
      normalized != 'N/A' &&
      normalized != 'NOT APPLICABLE';
}

class ClassManagementPage extends StatefulWidget {
  final String schoolId;

  const ClassManagementPage({super.key, required this.schoolId});

  @override
  State<ClassManagementPage> createState() => _ClassManagementPageState();
}

class _ClassManagementPageState extends State<ClassManagementPage> {
  String _searchText = "";
  bool _isLoading = false;
  bool _isRefreshing = false;
  final Set<String> _selectedClassIds = <String>{};
  bool _isDeleting = false;

  // Cache for teacher names
  final Map<String, String> _teacherNameCache = {};

  Future<String> getTeacherName(String id) async {
    if (id.isEmpty) return "Not Assigned";

    if (_teacherNameCache.containsKey(id)) {
      return _teacherNameCache[id]!;
    }

    try {
      final doc =
          await FirebaseFirestore.instance
              .collection('schools')
              .doc(widget.schoolId)
              .collection('teachers')
              .doc(id)
              .get();

      final name = doc.exists ? (doc.data()?['name'] ?? "Unknown") : "Unknown";
      _teacherNameCache[id] = name;
      return name;
    } catch (e) {
      return "Unknown";
    }
  }

  Future<void> _refreshData() async {
    if (_isRefreshing) return;

    setState(() {
      _isRefreshing = true;
      _isLoading = true;
    });

    _teacherNameCache.clear();
    await Future.delayed(const Duration(milliseconds: 500));

    if (mounted) {
      setState(() {
        _isLoading = false;
        _isRefreshing = false;
      });
    }
  }

  // Simple Edit Dialog - No complex animations
  Future<void> _showEditDialog(DocumentSnapshot classDoc) async {
    final data = classDoc.data() as Map<String, dynamic>;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: true,
      builder:
          (context) => EditClassDialog(
            schoolId: widget.schoolId,
            className: data['class'] ?? 'Unknown',
            section: data['section'] ?? '',
            initialClassTeacher: data['classTeacherId'] as String?,
            initialSubjectTeachers:
                data['subjectTeachers'] != null
                    ? Map<String, dynamic>.from(data['subjectTeachers'])
                    : {},
          ),
    );

    if (result != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Updating class..."),
          duration: Duration(seconds: 1),
        ),
      );

      try {
        await FirebaseFirestore.instance
            .collection('schools')
            .doc(widget.schoolId)
            .collection('classes')
            .doc(classDoc.id)
            .update({
              "classTeacherId": result['classTeacherId'],
              "subjectTeachers": result['subjectTeachers'],
              "updatedAt": FieldValue.serverTimestamp(),
            });

        _teacherNameCache.clear();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Class updated successfully"),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  CollectionReference<Map<String, dynamic>> get _classesCollection =>
      FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('classes');

  Future<bool> _confirmDelete({
    required String title,
    required String message,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete'),
              ),
            ],
          ),
    );
    return result == true;
  }

  Future<void> _deleteClass(DocumentSnapshot classDoc) async {
    final data = classDoc.data() as Map<String, dynamic>? ?? {};
    final className = data['class']?.toString() ?? 'Unknown';
    final section = data['section']?.toString() ?? '';
    final label =
        _hasApplicableSection(section) ? '$className - $section' : className;

    final confirmed = await _confirmDelete(
      title: 'Delete class?',
      message:
          'Are you sure you want to delete "$label"? This action cannot be undone.',
    );
    if (!confirmed || !mounted) return;

    try {
      await _classesCollection.doc(classDoc.id).delete();
      if (!mounted) return;
      setState(() => _selectedClassIds.remove(classDoc.id));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$label deleted successfully')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to delete $label: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _deleteSelectedClasses() async {
    if (_selectedClassIds.isEmpty || _isDeleting) return;
    final count = _selectedClassIds.length;
    final confirmed = await _confirmDelete(
      title: 'Delete selected classes?',
      message:
          'Delete $count selected class${count == 1 ? '' : 'es'}? This action cannot be undone.',
    );
    if (!confirmed || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      final ids = _selectedClassIds.toList();
      // Firestore batches support up to 500 writes. Keep each batch below that limit.
      for (var start = 0; start < ids.length; start += 450) {
        final batch = FirebaseFirestore.instance.batch();
        final chunk = ids.skip(start).take(450);
        for (final id in chunk) {
          batch.delete(_classesCollection.doc(id));
        }
        await batch.commit();
      }
      if (!mounted) return;
      setState(() {
        _selectedClassIds.clear();
        _isDeleting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$count classes deleted successfully')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Some classes could not be deleted: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _toggleClassSelection(String id, bool selected) {
    setState(() {
      if (selected) {
        _selectedClassIds.add(id);
      } else {
        _selectedClassIds.remove(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final selectedCount = _selectedClassIds.length;
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF172554),
        elevation: 0,
        surfaceTintColor: Colors.white,
        titleSpacing: 20,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Class Management',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: Color(0xFF172554),
                letterSpacing: -0.3,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Manage classes and teacher assignments',
              style: TextStyle(
                fontSize: 11,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          if (selectedCount > 0)
            IconButton(
              tooltip: 'Delete $selectedCount selected classes',
              onPressed: _isDeleting ? null : _deleteSelectedClasses,
              icon:
                  _isDeleting
                      ? const SizedBox(
                        width: 19,
                        height: 19,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : Badge(
                        label: Text('$selectedCount'),
                        child: const Icon(
                          Icons.delete_sweep_rounded,
                          color: Color(0xFFDC2626),
                        ),
                      ),
            ),
          if (selectedCount > 0)
            IconButton(
              tooltip: 'Clear selection',
              onPressed:
                  _isDeleting
                      ? null
                      : () => setState(() => _selectedClassIds.clear()),
              icon: const Icon(Icons.close_rounded),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isRefreshing ? null : _refreshData,
            icon:
                _isRefreshing
                    ? const SizedBox(
                      width: 19,
                      height: 19,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          _buildSearchBar(),
          Expanded(
            child:
                _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _buildClassList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
      child: TextField(
        decoration: InputDecoration(
          hintText: 'Search classes or sections',
          hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: Color(0xFF64748B),
            size: 21,
          ),
          suffixIcon:
              _searchText.isNotEmpty
                  ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 19),
                    onPressed: () => setState(() => _searchText = ''),
                  )
                  : null,
          filled: true,
          fillColor: const Color(0xFFF5F7FB),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 15,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE8EDF5)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF315FEA), width: 1.4),
          ),
        ),
        onChanged:
            (value) => setState(() => _searchText = value.toLowerCase().trim()),
      ),
    );
  }

  Widget _buildClassList() {
    return StreamBuilder<QuerySnapshot>(
      key: ValueKey('class_list_${widget.schoolId}'),
      stream:
          FirebaseFirestore.instance
              .collection('schools')
              .doc(widget.schoolId)
              .collection('classes')
              .orderBy('class')
              .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, size: 64, color: Colors.red.shade400),
                const SizedBox(height: 16),
                const Text("Error loading classes"),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _refreshData,
                  child: const Text("Retry"),
                ),
              ],
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.class_, size: 64, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                const Text("No Classes Found"),
                const SizedBox(height: 8),
                Text(
                  "Create a class first",
                  style: TextStyle(color: Colors.grey.shade500),
                ),
              ],
            ),
          );
        }

        final docs =
            snapshot.data!.docs.where((doc) {
              final data = doc.data() as Map<String, dynamic>;
              final name = "${data['class']} ${data['section']}".toLowerCase();
              return name.contains(_searchText);
            }).toList();

        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.search_off, size: 64, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                const Text("No matching classes"),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: _refreshData,
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;
              final className = data['class'] ?? 'Unknown';
              final section = data['section'] ?? '';
              final classTeacherId = data['classTeacherId'] as String?;
              final subjectTeachers = Map<String, dynamic>.from(
                data['subjectTeachers'] ?? {},
              );

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                color: Colors.white,
                elevation: 0,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: Color(0xFFE8EDF5)),
                ),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  childrenPadding: EdgeInsets.zero,
                  collapsedShape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(18)),
                  ),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(18)),
                  ),
                  leading: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        value: _selectedClassIds.contains(doc.id),
                        onChanged:
                            (value) =>
                                _toggleClassSelection(doc.id, value ?? false),
                        activeColor: Colors.blue,
                      ),
                      Container(
                        width: 42,
                        height: 46,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF4FF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.class_,
                          color: const Color(0xFF315FEA),
                          size: 25,
                        ),
                      ),
                    ],
                  ),
                  title: Text(
                    _hasApplicableSection(section.toString())
                        ? "$className - ${section.toString().trim()}"
                        : className.toString(),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF172554),
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Subtle blue edit action.
                      Tooltip(
                        message: 'Edit class',
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF4FF),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: const Color(0xFFDCE7FF)),
                          ),
                          child: IconButton(
                            onPressed: () => _showEditDialog(doc),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 36,
                              height: 36,
                            ),
                            splashRadius: 19,
                            icon: const Icon(
                              Icons.edit_rounded,
                              size: 17,
                              color: Color(0xFF315FEA),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Soft red delete action, visually distinct from edit.
                      Tooltip(
                        message: 'Delete class',
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF1F2),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: const Color(0xFFFFD9DE)),
                          ),
                          child: IconButton(
                            onPressed:
                                _isDeleting ? null : () => _deleteClass(doc),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 36,
                              height: 36,
                            ),
                            splashRadius: 19,
                            icon: const Icon(
                              Icons.delete_rounded,
                              size: 17,
                              color: Color(0xFFDC2626),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Class Teacher
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3F6FF),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.person, color: Colors.blue),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        "Class Teacher",
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      FutureBuilder(
                                        future:
                                            classTeacherId != null
                                                ? getTeacherName(classTeacherId)
                                                : Future.value("Not Assigned"),
                                        builder: (context, snapshot) {
                                          return Text(
                                            snapshot.data ?? "Loading...",
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),

                          if (subjectTeachers.isNotEmpty) ...[
                            const Text(
                              "Subject Teachers",
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...subjectTeachers.entries.map((entry) {
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.grey.shade200,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.book,
                                      size: 18,
                                      color: Colors.blue,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            entry.key,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w500,
                                              fontSize: 13,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          FutureBuilder(
                                            future: getTeacherName(
                                              entry.value.toString(),
                                            ),
                                            builder: (context, snapshot) {
                                              return Text(
                                                snapshot.data ?? "Loading...",
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.grey,
                                                ),
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ],

                          if (subjectTeachers.isEmpty && classTeacherId == null)
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Center(
                                child: Text(
                                  "No teachers assigned yet.\nTap Edit to assign teachers.",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

// ==================== SEPARATE DIALOG WIDGET ====================
class EditClassDialog extends StatefulWidget {
  final String schoolId;
  final String className;
  final String section;
  final String? initialClassTeacher;
  final Map<String, dynamic> initialSubjectTeachers;

  const EditClassDialog({
    super.key,
    required this.schoolId,
    required this.className,
    required this.section,
    this.initialClassTeacher,
    required this.initialSubjectTeachers,
  });

  @override
  State<EditClassDialog> createState() => _EditClassDialogState();
}

class _EditClassDialogState extends State<EditClassDialog> {
  String? _selectedClassTeacher;
  Map<String, dynamic> _subjectTeachers = {};
  final TextEditingController _newSubjectController = TextEditingController();
  String? _selectedTeacherForSubject;

  @override
  void initState() {
    super.initState();
    _selectedClassTeacher = widget.initialClassTeacher;
    _subjectTeachers = Map<String, dynamic>.from(widget.initialSubjectTeachers);
  }

  @override
  void dispose() {
    // Dispose controller only once
    _newSubjectController.dispose();
    super.dispose();
  }

  void _addSubjectTeacher() {
    final subject = _newSubjectController.text.trim();
    if (subject.isEmpty) {
      _showSnackBar("Please enter subject name", Colors.orange);
      return;
    }
    if (_selectedTeacherForSubject == null) {
      _showSnackBar("Please select a teacher", Colors.orange);
      return;
    }
    if (_subjectTeachers.containsKey(subject)) {
      _showSnackBar(
        "This subject already has a teacher assigned",
        Colors.orange,
      );
      return;
    }

    setState(() {
      _subjectTeachers[subject] = _selectedTeacherForSubject;
      _newSubjectController.clear();
      _selectedTeacherForSubject = null;
    });
  }

  void _removeSubjectTeacher(String subject) {
    setState(() {
      _subjectTeachers.remove(subject);
    });
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Row(
        children: [
          const Icon(Icons.edit_outlined, color: Color(0xFF315FEA)),
          const SizedBox(width: 8),
          Text(
            _hasApplicableSection(widget.section)
                ? "Edit ${widget.className} - ${widget.section.trim()}"
                : "Edit ${widget.className}",
          ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.of(context).size.height * 0.6,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Class Teacher Section
              const Text(
                "Class Teacher",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: StreamBuilder<QuerySnapshot>(
                  stream:
                      FirebaseFirestore.instance
                          .collection('schools')
                          .doc(widget.schoolId)
                          .collection('teachers')
                          .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return const Text(
                        "No teachers available",
                        style: TextStyle(color: Colors.grey),
                      );
                    }

                    final teachers = snapshot.data!.docs;
                    return DropdownButtonFormField<String>(
                      value: _selectedClassTeacher,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text("None"),
                        ),
                        ...teachers.map((t) {
                          final data = t.data() as Map<String, dynamic>;
                          return DropdownMenuItem(
                            value: t.id,
                            child: Text(data['name'] ?? 'Unknown'),
                          );
                        }),
                      ],
                      onChanged:
                          (value) =>
                              setState(() => _selectedClassTeacher = value),
                    );
                  },
                ),
              ),

              const SizedBox(height: 20),

              // Subject Teachers Section
              const Text(
                "Subject Teachers",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 8),

              // Existing Subject Teachers
              if (_subjectTeachers.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _subjectTeachers.length,
                    separatorBuilder: (_, __) => const Divider(height: 0),
                    itemBuilder: (context, index) {
                      final entry = _subjectTeachers.entries.elementAt(index);
                      return ListTile(
                        dense: true,
                        leading: const Icon(
                          Icons.book,
                          size: 18,
                          color: Colors.blue,
                        ),
                        title: Text(
                          entry.key,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        subtitle: FutureBuilder(
                          future: _getTeacherName(entry.value.toString()),
                          builder: (context, snapshot) {
                            return Text(
                              "Teacher: ${snapshot.data ?? 'Loading...'}",
                              style: const TextStyle(fontSize: 11),
                            );
                          },
                        ),
                        trailing: IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.red,
                          ),
                          onPressed: () => _removeSubjectTeacher(entry.key),
                        ),
                      );
                    },
                  ),
                ),

              // Add New Subject Teacher
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F6FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Add Subject Teacher",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _newSubjectController,
                      decoration: const InputDecoration(
                        labelText: "Subject Name",
                        hintText: "e.g., Mathematics, Physics",
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    StreamBuilder<QuerySnapshot>(
                      stream:
                          FirebaseFirestore.instance
                              .collection('schools')
                              .doc(widget.schoolId)
                              .collection('teachers')
                              .snapshots(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                          return const Text(
                            "No teachers available",
                            style: TextStyle(color: Colors.grey),
                          );
                        }

                        final teachers = snapshot.data!.docs;
                        return DropdownButtonFormField<String>(
                          value: _selectedTeacherForSubject,
                          hint: const Text("Select Teacher"),
                          isExpanded: true,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          items:
                              teachers.map((t) {
                                final data = t.data() as Map<String, dynamic>;
                                return DropdownMenuItem(
                                  value: t.id,
                                  child: Text(data['name'] ?? 'Unknown'),
                                );
                              }).toList(),
                          onChanged:
                              (value) => setState(
                                () => _selectedTeacherForSubject = value,
                              ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _addSubjectTeacher,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text("Add"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context, {
              'classTeacherId': _selectedClassTeacher,
              'subjectTeachers': _subjectTeachers,
            });
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
          ),
          child: const Text("Save Changes"),
        ),
      ],
    );
  }

  Future<String> _getTeacherName(String id) async {
    if (id.isEmpty) return "Not Assigned";
    try {
      final doc =
          await FirebaseFirestore.instance
              .collection('schools')
              .doc(widget.schoolId)
              .collection('teachers')
              .doc(id)
              .get();
      return doc.exists ? (doc.data()?['name'] ?? "Unknown") : "Unknown";
    } catch (e) {
      return "Unknown";
    }
  }
}
