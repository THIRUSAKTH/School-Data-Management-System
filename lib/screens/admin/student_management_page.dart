import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:schoolprojectjan/screens/admin/admin_add_student_page.dart';
import 'package:schoolprojectjan/screens/admin/students_profile_page.dart';
import 'student_edit_page.dart';

class StudentManagementPage extends StatefulWidget {
  final String schoolId;

  const StudentManagementPage({super.key, required this.schoolId});

  @override
  State<StudentManagementPage> createState() => _StudentManagementPageState();
}

class _StudentManagementPageState extends State<StudentManagementPage> {
  String _searchQuery = "";
  String? _selectedClassFilter;
  String? _selectedSectionFilter;
  String _selectedSortBy = "Name";

  List<String> _availableClasses = [];
  List<String> _availableSections = [];
  bool _isLoadingFilters = true;

  // Pagination variables
  final List<QueryDocumentSnapshot> _students = [];
  DocumentSnapshot? _lastDocument;
  bool _isLoading = false;
  bool _hasMore = true;
  final int _pageSize = 20; // Load 20 students at a time
  final ScrollController _scrollController = ScrollController();

  final List<String> _sortOptions = ["Name", "Roll Number", "Class"];

  @override
  void initState() {
    super.initState();
    _loadFilters();
    _loadStudents();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      if (!_isLoading && _hasMore) {
        _loadStudents();
      }
    }
  }

  // ✅ OPTIMIZED: Load filters using limit queries (compatible version)
  Future<void> _loadFilters() async {
    if (!mounted) return;
    setState(() => _isLoadingFilters = true);

    try {
      final Set<String> classesSet = {};
      final Set<String> sectionsSet = {};

      // Load a limited number of students to get class/section options
      // Instead of loading ALL students, we load 200 to get unique values
      final snapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .limit(
        200,
      ) // Limit to 200 students - enough to get all unique classes
          .get();

      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final className = data['class']?.toString();
        final section = data['section']?.toString();

        if (className != null && className.isNotEmpty) {
          classesSet.add(className);
        }
        if (section != null && section.isNotEmpty) {
          sectionsSet.add(section);
        }
      }

      if (!mounted) return;
      if (!mounted) return;
      setState(() {
        _availableClasses = classesSet.toList()..sort();
        _availableSections = sectionsSet.toList()..sort();
        _isLoadingFilters = false;
      });
    } catch (e) {
      debugPrint('Error loading filters: $e');
      if (mounted) setState(() => _isLoadingFilters = false);
    }
  }

  // ✅ OPTIMIZED: Load students in batches (pagination)
  Future<void> _loadStudents() async {
    if (_isLoading || !mounted) return;
    setState(() => _isLoading = true);

    try {
      Query query = FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .orderBy('name') // Order by name for consistent pagination
          .limit(_pageSize);

      if (_lastDocument != null) {
        query = query.startAfterDocument(_lastDocument!);
      }

      final snapshot = await query.get();

      if (!mounted) return;
      if (snapshot.docs.isNotEmpty) {
        setState(() {
          _students.addAll(snapshot.docs);
          _lastDocument = snapshot.docs.last;
        });
      }

      if (snapshot.docs.length < _pageSize && mounted) {
        setState(() => _hasMore = false);
      }
    } catch (e) {
      debugPrint('Error loading students: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ✅ OPTIMIZED: Get student count using a limited query (compatible version)
  Future<int> _getStudentCount() async {
    try {
      // Use a snapshot with limit to get approximate count
      // This is much cheaper than loading all documents
      final snapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .limit(1000) // Limit to 1000 - we just need a number
          .get();

      return snapshot.docs.length;
    } catch (e) {
      // If error occurs, fallback to loading all
      final snapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .get();
      return snapshot.docs.length;
    }
  }

  // Apply filters and search on already loaded students
  List<QueryDocumentSnapshot> _getFilteredStudents() {
    var filtered = List<QueryDocumentSnapshot>.from(_students);

    // Apply class filter
    if (_selectedClassFilter != null) {
      filtered =
          filtered.where((s) {
            final data = s.data() as Map<String, dynamic>;
            return data['class'] == _selectedClassFilter;
          }).toList();
    }

    // Apply section filter
    if (_selectedSectionFilter != null) {
      filtered =
          filtered.where((s) {
            final data = s.data() as Map<String, dynamic>;
            return data['section'] == _selectedSectionFilter;
          }).toList();
    }

    // Apply search
    if (_searchQuery.isNotEmpty) {
      filtered =
          filtered.where((s) {
            final data = s.data() as Map<String, dynamic>;
            final name = (data['name'] ?? "").toString().toLowerCase();
            final roll = (data['rollNo'] ?? "").toString().toLowerCase();
            return name.contains(_searchQuery) || roll.contains(_searchQuery);
          }).toList();
    }

    // Apply sorting
    filtered.sort((a, b) {
      final aData = a.data() as Map<String, dynamic>;
      final bData = b.data() as Map<String, dynamic>;

      switch (_selectedSortBy) {
        case "Name":
          return (aData['name'] ?? '').toString().toLowerCase().compareTo(
            (bData['name'] ?? '').toString().toLowerCase(),
          );
        case "Roll Number":
          final rollA = int.tryParse(aData['rollNo']?.toString() ?? "0") ?? 0;
          final rollB = int.tryParse(bData['rollNo']?.toString() ?? "0") ?? 0;
          return rollA.compareTo(rollB);
        case "Class":
          final classA = "${aData['class']}${aData['section']}";
          final classB = "${bData['class']}${bData['section']}";
          return classA.compareTo(classB);
        default:
          return 0;
      }
    });

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF172B4D),
        elevation: 0,
        surfaceTintColor: Colors.white,
        titleSpacing: 20,
        title: const Text(
          'Student Management',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh students',
            onPressed: _refreshStudents,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 3,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text(
          'Add Student',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        onPressed: _openAddStudent,
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildPageHeader(),
            Expanded(
              child: _buildStudentList(),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _refreshStudents() async {
    if (_isLoading) return;
    setState(() {
      _students.clear();
      _lastDocument = null;
      _hasMore = true;
    });
    await _loadStudents();
    await _loadFilters();
  }

  void _openAddStudent() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdminAddStudentPage(schoolId: widget.schoolId),
      ),
    ).then((_) {
      if (!mounted) return;
      _refreshStudents();
    });
  }

  Widget _buildPageHeader() {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Manage your school records',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 560;
                  return compact
                      ? Column(
                    children: [
                      _buildSearchBar(),
                      const SizedBox(height: 10),
                      _buildFilterSortActions(expanded: true),
                    ],
                  )
                      : Row(
                    children: [
                      Expanded(child: _buildSearchBar()),
                      const SizedBox(width: 12),
                      _buildFilterSortActions(),
                    ],
                  );
                },
              ),
              if (_selectedClassFilter != null ||
                  _selectedSectionFilter != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _buildActiveFilters(),
                ),
              const SizedBox(height: 12),
              _buildStudentCount(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterSortActions({bool expanded = false}) {
    final filterButton = OutlinedButton.icon(
      onPressed: _showFilterDialog,
      icon: const Icon(Icons.tune_rounded, size: 18),
      label: const Text('Filter'),
      style: _toolbarButtonStyle(),
    );
    final sortButton = OutlinedButton.icon(
      onPressed: _showSortDialog,
      icon: const Icon(Icons.sort_rounded, size: 18),
      label: Text('Sort: $_selectedSortBy'),
      style: _toolbarButtonStyle(),
    );

    if (expanded) {
      return Row(
        children: [
          Expanded(child: filterButton),
          const SizedBox(width: 10),
          Expanded(child: sortButton),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        filterButton,
        const SizedBox(width: 10),
        sortButton,
      ],
    );
  }

  ButtonStyle _toolbarButtonStyle() {
    return OutlinedButton.styleFrom(
      foregroundColor: const Color(0xFF334155),
      side: const BorderSide(color: Color(0xFFE2E8F0)),
      backgroundColor: const Color(0xFFF8FAFC),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
    );
  }

  Widget _buildSearchBar() {
    return TextField(
      onChanged: (value) {
        setState(() => _searchQuery = value.trim().toLowerCase());
      },
      decoration: InputDecoration(
        hintText: 'Search by student name or roll number',
        hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
        prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF64748B)),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
          tooltip: 'Clear search',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => setState(() => _searchQuery = ''),
        )
            : null,
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding: const EdgeInsets.symmetric(vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.4),
        ),
      ),
    );
  }

  Widget _buildActiveFilters() {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        const Text(
          'Active filters',
          style: TextStyle(
            color: Color(0xFF64748B),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (_selectedClassFilter != null)
          _filterChip(
            'Class: $_selectedClassFilter',
                () => setState(() => _selectedClassFilter = null),
          ),
        if (_selectedSectionFilter != null)
          _filterChip(
            'Section: $_selectedSectionFilter',
                () => setState(() => _selectedSectionFilter = null),
          ),
        TextButton(
          onPressed: () => setState(() {
            _selectedClassFilter = null;
            _selectedSectionFilter = null;
          }),
          child: const Text('Clear all'),
        ),
      ],
    );
  }

  Widget _filterChip(String label, VoidCallback onDeleted) {
    return InputChip(
      label: Text(label),
      onDeleted: onDeleted,
      deleteIconColor: const Color(0xFF64748B),
      backgroundColor: const Color(0xFFEFF6FF),
      side: const BorderSide(color: Color(0xFFBFDBFE)),
      labelStyle: const TextStyle(
        color: Color(0xFF1D4ED8),
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildStudentCount() {
    return FutureBuilder<int>(
      future: _getStudentCount(),
      builder: (context, snapshot) {
        final countText = snapshot.hasData
            ? '${snapshot.data} students registered'
            : 'Student records';
        return Row(
          children: [
            const Icon(
              Icons.groups_2_rounded,
              size: 18,
              color: Color(0xFF2563EB),
            ),
            const SizedBox(width: 8),
            Text(
              countText,
              style: const TextStyle(
                color: Color(0xFF334155),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const Spacer(),
            Text(
              'Sorted by $_selectedSortBy',
              style: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 11,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStudentList() {
    final filteredStudents = _getFilteredStudents();

    if (_students.isEmpty && _isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF2563EB)),
      );
    }

    if (_students.isEmpty && !_isLoading) {
      return _emptyState();
    }

    if (filteredStudents.isEmpty && !_hasMore) {
      return _noSearchResults();
    }

    return RefreshIndicator(
      color: const Color(0xFF2563EB),
      onRefresh: _refreshStudents,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontalPadding = constraints.maxWidth > 900 ? 28.0 : 16.0;
          return ListView.builder(
            controller: _scrollController,
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              16,
              horizontalPadding,
              100,
            ),
            itemCount: filteredStudents.length + (_hasMore ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == filteredStudents.length) {
                return const Padding(
                  padding: EdgeInsets.all(22),
                  child: Center(
                    child: SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ),
                );
              }

              final student = filteredStudents[index];
              final data = student.data() as Map<String, dynamic>;
              final studentId = student.id;

              final name = (data['name'] ?? 'No Name').toString();
              final className = (data['class'] ?? '-').toString();
              final section = (data['section'] ?? '-').toString();
              final roll = (data['rollNo'] ?? '-').toString();
              final admissionNo = (data['admissionNo'] ?? '-').toString();
              final parentName =
              (data['parentName'] ?? data['parent_name'] ?? '').toString();

              return Dismissible(
                key: ValueKey(studentId),
                direction: DismissDirection.endToStart,
                background: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.only(right: 22),
                  alignment: Alignment.centerRight,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.delete_outline_rounded,
                    color: Color(0xFFDC2626),
                    size: 25,
                  ),
                ),
                confirmDismiss: (_) => _confirmDeleteStudent(name),
                onDismissed: (_) => _deleteStudent(
                  studentId: studentId,
                  name: name,
                  className: className,
                ),
                child: _buildStudentCard(
                  studentId: studentId,
                  name: name,
                  className: className,
                  section: section,
                  roll: roll,
                  admissionNo: admissionNo,
                  parentName: parentName,
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<bool> _confirmDeleteStudent(String name) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text(
          'Delete student?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Are you sure you want to delete $name? This action cannot be undone.',
          style: const TextStyle(height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Delete'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _deleteStudent({
    required String studentId,
    required String name,
    required String className,
  }) async {
    try {
      final schoolRef = FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId);

      await schoolRef.collection('students').doc(studentId).delete();

      if (className != '-') {
        await schoolRef
            .collection('classes')
            .doc(className)
            .collection('students')
            .doc(studentId)
            .delete();
      }

      if (!mounted) return;
      setState(() {
        _students.removeWhere((doc) => doc.id == studentId);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$name deleted successfully'),
          backgroundColor: const Color(0xFF15803D),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to delete student: $e'),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
      _refreshStudents();
    }
  }

  Widget _buildStudentCard({
    required String studentId,
    required String name,
    required String className,
    required String section,
    required String roll,
    required String admissionNo,
    required String parentName,
  }) {
    final initial = name.trim().isNotEmpty
        ? name.trim().substring(0, 1).toUpperCase()
        : 'S';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8EDF4)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => StudentProfilePage(
                  schoolId: widget.schoolId,
                  studentId: studentId,
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 430;

                final avatar = Container(
                  height: 50,
                  width: 50,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2563EB), Color(0xFF38BDF8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                );

                final details = Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF172B4D),
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 7,
                        runSpacing: 6,
                        children: [
                          _studentInfoTag(
                            Icons.class_outlined,
                            'Class $className - $section',
                          ),
                          _studentInfoTag(
                            Icons.badge_outlined,
                            'Roll $roll',
                          ),
                        ],
                      ),
                      if (admissionNo != '-' || parentName.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        if (admissionNo != '-')
                          _studentSecondaryInfo(
                            Icons.confirmation_number_outlined,
                            'Admission: $admissionNo',
                          ),
                        if (parentName.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: _studentSecondaryInfo(
                              Icons.family_restroom_rounded,
                              'Parent: $parentName',
                            ),
                          ),
                      ],
                    ],
                  ),
                );

                final actions = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Edit student',
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => StudentEditPage(
                              schoolId: widget.schoolId,
                              studentId: studentId,
                            ),
                          ),
                        ).then((_) {
                          if (mounted) _refreshStudents();
                        });
                      },
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFEFF6FF),
                        foregroundColor: const Color(0xFF2563EB),
                        fixedSize: const Size(38, 38),
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                    ),
                    const SizedBox(width: 5),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFF94A3B8),
                      size: 23,
                    ),
                  ],
                );

                if (compact) {
                  return Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          avatar,
                          const SizedBox(width: 12),
                          details,
                        ],
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: actions,
                      ),
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    avatar,
                    const SizedBox(width: 14),
                    details,
                    const SizedBox(width: 10),
                    actions,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _studentInfoTag(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFF64748B)),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              color: Color(0xFF475569),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _studentSecondaryInfo(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 13, color: const Color(0xFF94A3B8)),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }

  Widget _noSearchResults() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.search_off_rounded,
              size: 54,
              color: Color(0xFF94A3B8),
            ),
            const SizedBox(height: 12),
            const Text(
              'No matching students',
              style: TextStyle(
                color: Color(0xFF172B4D),
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Try another name, roll number, or filter.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => setState(() {
                _searchQuery = '';
                _selectedClassFilter = null;
                _selectedSectionFilter = null;
              }),
              child: const Text('Clear search and filters'),
            ),
          ],
        ),
      ),
    );
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text("Filter Students"),
        content: StatefulBuilder(
          builder: (context, setStateDialog) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String?>(
                  value: _selectedClassFilter,
                  hint: const Text("All Classes"),
                  decoration: const InputDecoration(
                    labelText: "Class",
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text("All Classes"),
                    ),
                    ..._availableClasses.map((className) {
                      return DropdownMenuItem(
                        value: className,
                        child: Text(className),
                      );
                    }).toList(),
                  ],
                  onChanged: (value) {
                    setStateDialog(() {
                      _selectedClassFilter = value;
                    });
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String?>(
                  value: _selectedSectionFilter,
                  hint: const Text("All Sections"),
                  decoration: const InputDecoration(
                    labelText: "Section",
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text("All Sections"),
                    ),
                    ..._availableSections.map((section) {
                      return DropdownMenuItem(
                        value: section,
                        child: Text(section),
                      );
                    }).toList(),
                  ],
                  onChanged: (value) {
                    setStateDialog(() {
                      _selectedSectionFilter = value;
                    });
                  },
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                _selectedClassFilter = null;
                _selectedSectionFilter = null;
              });
              Navigator.pop(context);
            },
            child: const Text("Clear All"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Apply"),
          ),
        ],
      ),
    );
  }

  void _showSortDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text("Sort By"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children:
          _sortOptions.map((option) {
            return RadioListTile<String>(
              title: Text(option),
              value: option,
              groupValue: _selectedSortBy,
              activeColor: const Color(0xFF2563EB),
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _selectedSortBy = value;
                  });
                  Navigator.pop(context);
                }
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 92,
                width: 92,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: const Icon(
                  Icons.school_rounded,
                  size: 42,
                  color: Color(0xFF2563EB),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'No students yet',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF172B4D),
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Add your first student to start managing profiles, classes, and records.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _openAddStudent,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Add first student'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
