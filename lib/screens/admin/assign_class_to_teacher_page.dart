import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AssignClassToTeacherPage extends StatefulWidget {
  final String schoolId;
  final String teacherId;
  final String teacherName;

  const AssignClassToTeacherPage({
    super.key,
    required this.schoolId,
    required this.teacherId,
    this.teacherName = '',
  });

  @override
  State<AssignClassToTeacherPage> createState() =>
      _AssignClassToTeacherPageState();
}

class _AssignClassToTeacherPageState extends State<AssignClassToTeacherPage> {
  final TextEditingController _classController = TextEditingController();
  final TextEditingController _sectionController = TextEditingController();
  final TextEditingController _subjectController = TextEditingController();

  List<Map<String, dynamic>> _assigned = [];
  List<String> _availableClasses = [];
  List<String> _availableSections = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'];
  List<String> _availableSubjects = [];

  bool _isLoading = true;
  bool _isSaving = false;
  bool _sectionNotApplicable = false;

  String? _selectedClass;
  String? _selectedSection;
  String? _selectedSubject;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _classController.dispose();
    _sectionController.dispose();
    _subjectController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (mounted) setState(() => _isLoading = true);

    try {
      // Load available classes
      final classesSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('classes')
          .get();

      _availableClasses =
          classesSnapshot.docs
              .map((doc) {
            final data = doc.data();
            return (data['class'] as String?) ??
                (data['className'] as String?) ??
                '';
          })
              .where((name) => name.isNotEmpty)
              .toList();

      // Load available subjects
      final subjectsSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('subjects')
          .get();

      if (subjectsSnapshot.docs.isNotEmpty) {
        _availableSubjects =
            subjectsSnapshot.docs
                .map((doc) {
              final data = doc.data();
              return data['name'] as String? ?? '';
            })
                .where((name) => name.isNotEmpty)
                .toList();
      } else {
        // Default subjects
        _availableSubjects = [
          'Mathematics',
          'Physics',
          'Chemistry',
          'Biology',
          'English',
          'History',
          'Geography',
          'Computer Science',
          'Tamil',
          'Hindi',
          'Physical Education',
          'Art',
        ];
      }

      // Load teacher's existing assignments
      final teacherDoc =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('teachers')
          .doc(widget.teacherId)
          .get();

      if (teacherDoc.exists) {
        final data = teacherDoc.data();
        final existingAssignments =
            data?['assignedClasses'] as List<dynamic>? ?? [];

        setState(() {
          _assigned =
              existingAssignments.map((item) {
                final itemMap = item as Map<String, dynamic>;
                return {
                  'class': itemMap['className'] ?? itemMap['class'] ?? '',
                  'section': itemMap['section'] ?? '',
                  'subject': itemMap['subject'] ?? '',
                };
              }).toList();
        });
      }
    } catch (e) {
      debugPrint('Error loading data: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading data: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }

    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF172554);
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: navy,
        elevation: 0,
        surfaceTintColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Class Assignment',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            Text(widget.teacherName.isNotEmpty
                ? 'Manage ${widget.teacherName}’s classes'
                : 'Manage teacher classes',
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isLoading ? null : _loadData,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
        child: Column(
          children: [
            _buildTeacherInfoCard(),
            _buildAssignmentForm(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Assigned classes',
                        style: TextStyle(fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF172554))),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('${_assigned.length} total',
                        style: const TextStyle(
                            color: Color(0xFF1D4ED8),
                            fontWeight: FontWeight.w700, fontSize: 11)),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildAssignedList()),
            _buildSaveButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildTeacherInfoCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF172554), Color(0xFF2563EB)],
          begin: Alignment.topLeft, end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: const Color(0xFF1D4ED8).withValues(alpha: .16),
              blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: Row(children: [
        Container(
          width: 52, height: 52,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .16),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: .25)),
          ),
          child: const Icon(Icons.person_rounded, color: Colors.white, size: 28),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('TEACHER PROFILE', style: TextStyle(
                  color: Color(0xFFBFDBFE), fontSize: 10,
                  letterSpacing: 1.2, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(widget.teacherName.isNotEmpty ? widget.teacherName : 'Teacher',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 18,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text('${_assigned.length} class${_assigned.length == 1 ? '' : 'es'} currently assigned',
                  style: const TextStyle(color: Color(0xFFDBEAFE), fontSize: 12)),
            ])),
      ]),
    );
  }

  Widget _buildAssignmentForm() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white, borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EDF5)),
        boxShadow: [BoxShadow(color: const Color(0xFF0F172A).withValues(alpha: .04),
            blurRadius: 16, offset: const Offset(0, 5))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 34, height: 34,
              decoration: BoxDecoration(color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(11)),
              child: const Icon(Icons.add_rounded, color: Color(0xFF2563EB), size: 20)),
          const SizedBox(width: 10),
          const Expanded(child: Text('Add new assignment',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800,
                  color: Color(0xFF172554)))),
        ]),
        const SizedBox(height: 16),
        _buildClassDropdown(),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12)),
          child: CheckboxListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 10),
            dense: true, controlAffinity: ListTileControlAffinity.leading,
            activeColor: const Color(0xFF2563EB),
            title: const Text('Section not applicable (NA)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                    color: Color(0xFF334155))),
            value: _sectionNotApplicable,
            onChanged: (checked) {
              setState(() {
                _sectionNotApplicable = checked ?? false;
                if (_sectionNotApplicable) {
                  _selectedSection = 'NA';
                  _sectionController.text = 'NA';
                } else {
                  _selectedSection = null;
                  _sectionController.clear();
                }
              });
            },
          ),
        ),
        const SizedBox(height: 10),
        _buildSectionDropdown(),
        const SizedBox(height: 10),
        _buildSubjectDropdown(),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, height: 48,
            child: ElevatedButton.icon(
              onPressed: _addAssignment,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
              label: const Text('Add to assignment list',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white,
                elevation: 0, shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13)),
              ),
            )),
      ]),
    );
  }

  Widget _buildClassDropdown() {
    if (_availableClasses.isEmpty) {
      return TextFormField(
        controller: _classController,
        decoration: InputDecoration(
          labelText: 'Class (e.g., CLASS 5)',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5)),
          prefixIcon: Icon(Icons.class_, size: 18),
          hintText: 'Enter class name',
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          isDense: true,
        ),
        style: const TextStyle(fontSize: 13),
      );
    }

    return DropdownButtonFormField<String>(
      value: _selectedClass,
      hint: const Text('Select Class'),
      isExpanded: true,
      decoration: InputDecoration(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5)),
        prefixIcon: Icon(Icons.class_, size: 18),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        isDense: true,
      ),
      items: [
        ..._availableClasses.map((className) {
          return DropdownMenuItem<String>(
            value: className,
            child: Text(className),
          );
        }).toList(),
      ],
      onChanged: (value) {
        setState(() {
          _selectedClass = value;
          _classController.text = value ?? '';
        });
      },
    );
  }

  Widget _buildSectionDropdown() {
    return DropdownButtonFormField<String>(
      value: _sectionNotApplicable ? null : _selectedSection,
      hint: Text(_sectionNotApplicable ? 'Section: NA' : 'Select Section'),
      isExpanded: true,
      decoration: InputDecoration(
        border: const OutlineInputBorder(),
        prefixIcon: const Icon(Icons.group, size: 18),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        isDense: true,
        filled: _sectionNotApplicable,
        fillColor: _sectionNotApplicable ? Colors.grey.shade100 : null,
      ),
      items:
      _sectionNotApplicable
          ? const <DropdownMenuItem<String>>[]
          : _availableSections
          .map(
            (section) => DropdownMenuItem<String>(
          value: section,
          child: Text(section),
        ),
      )
          .toList(),
      onChanged:
      _sectionNotApplicable
          ? null
          : (value) {
        setState(() {
          _selectedSection = value;
          _sectionController.text = value ?? '';
        });
      },
    );
  }

  Widget _buildSubjectDropdown() {
    if (_availableSubjects.isEmpty) {
      return TextFormField(
        controller: _subjectController,
        decoration: InputDecoration(
          labelText: 'Subject',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5)),
          prefixIcon: Icon(Icons.book, size: 18),
          hintText: 'Enter subject name',
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          isDense: true,
        ),
        style: const TextStyle(fontSize: 13),
      );
    }

    return DropdownButtonFormField<String>(
      value: _selectedSubject,
      hint: const Text('Select Subject'),
      isExpanded: true,
      decoration: InputDecoration(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF2563EB), width: 1.5)),
        prefixIcon: Icon(Icons.book, size: 18),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        isDense: true,
      ),
      items: [
        ..._availableSubjects.map((subject) {
          return DropdownMenuItem<String>(value: subject, child: Text(subject));
        }).toList(),
      ],
      onChanged: (value) {
        setState(() {
          _selectedSubject = value;
          _subjectController.text = value ?? '';
        });
      },
    );
  }

  Widget _buildAssignedList() {
    if (_assigned.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(width: 68, height: 68,
                decoration: BoxDecoration(color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(22)),
                child: const Icon(Icons.menu_book_rounded,
                    color: Color(0xFF3B82F6), size: 32)),
            const SizedBox(height: 14),
            const Text('No classes assigned yet',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700,
                    color: Color(0xFF334155))),
            const SizedBox(height: 5),
            const Text('Add a class using the form above.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
          ]),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
      itemCount: _assigned.length,
      itemBuilder: (context, index) {
        final item = _assigned[index];
        return Dismissible(
          key: Key('${item['class']}_${item['section']}_$index'),
          direction: DismissDirection.endToStart,
          background: Container(
            margin: const EdgeInsets.only(bottom: 10),
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            decoration: BoxDecoration(color: const Color(0xFFDC2626),
                borderRadius: BorderRadius.circular(16)),
            child: const Icon(Icons.delete_outline_rounded,
                color: Colors.white, size: 22),
          ),
          confirmDismiss: (_) => _showDeleteConfirmation(index),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE8EDF5)),
              boxShadow: [BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: .035),
                  blurRadius: 10, offset: const Offset(0, 3))],
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              leading: Container(width: 42, height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(13)),
                  child: Text('${index + 1}', style: const TextStyle(
                      color: Color(0xFF1D4ED8), fontWeight: FontWeight.w800))),
              title: Text('${item['class']}  •  ${item['section']}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800,
                      color: Color(0xFF172554))),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(children: [
                  const Icon(Icons.menu_book_outlined, size: 13,
                      color: Color(0xFF64748B)),
                  const SizedBox(width: 5),
                  Expanded(child: Text(item['subject'] ?? 'No subject',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)))),
                ]),
              ),
              trailing: IconButton(
                tooltip: 'Remove assignment',
                onPressed: () async {
                  final confirm = await _showDeleteConfirmation(index);
                  if (confirm == true && mounted) {
                    setState(() => _assigned.removeAt(index));
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Class removed')));
                  }
                },
                icon: Container(width: 36, height: 36,
                    decoration: BoxDecoration(color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(11)),
                    child: const Icon(Icons.delete_outline_rounded,
                        color: Color(0xFFDC2626), size: 19)),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSaveButton() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(color: Colors.white,
        border: const Border(top: BorderSide(color: Color(0xFFE8EDF5))),
        boxShadow: [BoxShadow(color: const Color(0xFF0F172A).withValues(alpha: .04),
            blurRadius: 14, offset: const Offset(0, -4))],
      ),
      child: SizedBox(width: double.infinity, height: 50,
        child: ElevatedButton(
          onPressed: _isSaving ? null : _saveAssignments,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF172554),
            foregroundColor: Colors.white, disabledBackgroundColor: const Color(0xFF94A3B8),
            elevation: 0, shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14)),
          ),
          child: _isSaving
              ? const SizedBox(width: 20, height: 20,
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.save_rounded, size: 18),
            SizedBox(width: 9),
            Text('Save assignments',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
          ]),
        ),
      ),
    );
  }

  void _addAssignment() {
    final className = _classController.text.trim();
    final section =
    _sectionNotApplicable ? 'NA' : _sectionController.text.trim();
    final subject = _subjectController.text.trim();

    if (className.isEmpty || section.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter class and section'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Check for duplicate
    final isDuplicate = _assigned.any(
          (item) => item['class'] == className && item['section'] == section,
    );

    if (isDuplicate) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This class-section is already assigned'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _assigned.add({
        'class': className,
        'section': section,
        'subject': subject.isEmpty ? 'General' : subject,
      });
    });

    // Clear form
    _classController.clear();
    _subjectController.clear();
    setState(() {
      _selectedClass = null;
      _selectedSection = _sectionNotApplicable ? 'NA' : null;
      _sectionController.text = _sectionNotApplicable ? 'NA' : '';
      _selectedSubject = null;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Class added to list'),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 1),
      ),
    );
  }

  Future<bool?> _showDeleteConfirmation(int index) async {
    return showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        title: const Text('Remove Assignment'),
        content: Text(
          'Remove ${_assigned[index]['class']} - ${_assigned[index]['section']} from this teacher?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveAssignments() async {
    if (_assigned.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one class assignment'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final formattedAssignments =
      _assigned.map((item) {
        return {
          'className': item['class'],
          'section': item['section'],
          'subject': item['subject'],
          'assignedAt': Timestamp.now(),
        };
      }).toList();

      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('teachers')
          .doc(widget.teacherId)
          .update({
        'assignedClasses': formattedAssignments,
        'updatedAt': Timestamp.now(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Classes assigned successfully'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      debugPrint('Error saving assignments: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }
}
