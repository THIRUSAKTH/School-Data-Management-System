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
  final ScrollController _assignedScrollController = ScrollController();

  final List<Map<String, dynamic>> _assigned = <Map<String, dynamic>>[];
  List<String> _availableClasses = [];
  final List<String> _availableSections = ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'];
  List<String> _availableSubjects = [];

  bool _isLoading = true;
  bool _isSaving = false;
  bool _sectionNotApplicable = false;
  bool _isClassTeacherAssignment = false;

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
    _assignedScrollController.dispose();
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

      if (!mounted) return;
      if (teacherDoc.exists) {
        final data = teacherDoc.data();
        final rawAssignments = data?['assignedClasses'];

        // Older versions of the app may have saved assignedClasses as a
        // List of maps, a List of strings, or a Map keyed by "class_section".
        // Normalize all supported formats before displaying them.
        final List<Map<String, dynamic>> normalizedAssignments = [];

        void addNormalizedAssignment(dynamic raw, {dynamic mapKey}) {
          if (raw is Map) {
            final itemMap = Map<String, dynamic>.from(raw);
            final key = (mapKey ?? '').toString();
            final keyParts = key.split('_');
            final classFromKey = keyParts.isNotEmpty ? keyParts.first : '';
            final sectionFromKey =
            keyParts.length > 1 ? keyParts.sublist(1).join('_') : '';

            final className =
            (itemMap['className'] ?? itemMap['class'] ?? classFromKey)
                .toString()
                .trim();
            final section =
            (itemMap['section'] ?? sectionFromKey).toString().trim();

            if (className.isNotEmpty) {
              normalizedAssignments.add(<String, dynamic>{
                'class': className,
                'section': section.isEmpty ? 'NA' : section,
                'subject': (itemMap['subject'] ?? itemMap['subjectName'] ?? 'General')
                    .toString(),
                'isClassTeacher': itemMap['isClassTeacher'] == true,
                if (itemMap['assignedAt'] != null)
                  'assignedAt': itemMap['assignedAt'],
              });
            }
          } else if (raw is String) {
            // Legacy string format: "6_NA" or "6_A".
            final parts = raw.split('_');
            if (parts.isNotEmpty && parts.first.trim().isNotEmpty) {
              normalizedAssignments.add(<String, dynamic>{
                'class': parts.first.trim(),
                'section': parts.length > 1
                    ? parts.sublist(1).join('_').trim()
                    : 'NA',
                'subject': 'General',
                'isClassTeacher': false,
              });
            }
          }
        }

        if (rawAssignments is List) {
          for (final item in rawAssignments) {
            addNormalizedAssignment(item);
          }
        } else if (rawAssignments is Map) {
          rawAssignments.forEach((key, value) {
            addNormalizedAssignment(value, mapKey: key);
          });
        }

        setState(() {
          _assigned
            ..clear()
            ..addAll(normalizedAssignments);
        });
      }
    } catch (e) {
      debugPrint('Error loading data: $e');
      if (context.mounted) {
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
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              children: [
                _buildTeacherInfoCard(),
                // Keep the form compact on screen. If its contents need more
                // room, the form itself can scroll, leaving more height for
                // the assigned-classes list below.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.36,
                  ),
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: _buildAssignmentForm(),
                  ),
                ),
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
                Expanded(
                  flex: 1,
                  child: _buildAssignedList(),
                ),
                _buildSaveButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTeacherInfoCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 10),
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
      margin: const EdgeInsets.symmetric(horizontal: 12),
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
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFEFF6FF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFBFDBFE)),
          ),
          child: CheckboxListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 10),
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: const Color(0xFF2563EB),
            title: const Text(
              'Set as Class Teacher',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xFF172554),
              ),
            ),
            subtitle: const Text(
              'This teacher will be the primary class teacher for this class and section.',
              style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
            ),
            value: _isClassTeacherAssignment,
            onChanged: (value) {
              setState(() => _isClassTeacherAssignment = value ?? false);
            },
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, height: 48,
            child: ElevatedButton.icon(
              onPressed: _isSaving
                  ? null
                  : () {
                FocusManager.instance.primaryFocus?.unfocus();
                _addAssignment();
              },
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
      initialValue: _selectedClass,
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
      items: _availableClasses.map((className) {
        return DropdownMenuItem<String>(
          value: className,
          child: Text(className),
        );
      }).toList(),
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
      initialValue: _sectionNotApplicable ? null : _selectedSection,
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
      items: _sectionNotApplicable
          ? const <DropdownMenuItem<String>>[]
          : _availableSections.map(
            (section) => DropdownMenuItem<String>(
          value: section,
          child: Text(section),
        ),
      ).toList(),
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
      initialValue: _selectedSubject,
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
      items: _availableSubjects.map((subject) {
        return DropdownMenuItem<String>(value: subject, child: Text(subject));
      }).toList(),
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
    return Scrollbar(
      controller: _assignedScrollController,
      thumbVisibility: true,
      trackVisibility: true,
      interactive: true,
      thickness: 6,
      radius: const Radius.circular(12),
      child: ListView.builder(
        controller: _assignedScrollController,
        primary: false,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 4, 20, 18),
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
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const Icon(Icons.menu_book_outlined, size: 13,
                            color: Color(0xFF64748B)),
                        const SizedBox(width: 5),
                        Expanded(child: Text(
                          (item['subject'] ?? 'No subject').toString(),
                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        )),
                      ]),
                      if (item['isClassTeacher'] == true) ...[
                        const SizedBox(height: 5),
                        const Text(
                          'CLASS TEACHER',
                          style: TextStyle(
                            fontSize: 9,
                            letterSpacing: .5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                trailing: SizedBox(
                  width: 112,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Tooltip(
                        message: 'Set as Class Teacher',
                        child: Checkbox(
                          value: item['isClassTeacher'] == true,
                          activeColor: const Color(0xFF2563EB),
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          onChanged: _isSaving
                              ? null
                              : (checked) =>
                              _toggleClassTeacher(index, checked ?? false),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove assignment',
                        onPressed: () async {
                          final confirm = await _showDeleteConfirmation(index);
                          if (confirm == true && context.mounted) {
                            setState(() => _assigned.removeAt(index));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Class removed')),
                            );
                          }
                        },
                        icon: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            Icons.delete_outline_rounded,
                            color: Color(0xFFDC2626),
                            size: 19,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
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

  Future<void> _toggleClassTeacher(int index, bool enabled) async {
    if (index < 0 || index >= _assigned.length || _isSaving) return;

    final previous = _assigned
        .map((item) => Map<String, dynamic>.from(item))
        .toList();

    setState(() {
      if (enabled) {
        for (final assignment in _assigned) {
          assignment['isClassTeacher'] = false;
        }
      }
      _assigned[index]['isClassTeacher'] = enabled;
    });

    // Persist manual enable/disable immediately.
    await _saveAssignments(
      closeAfterSave: false,
      showSuccess: false,
      rollbackOnFailure: previous,
    );
  }

  void _addAssignment() {
    if (!mounted || _isSaving) return;

    // Controllers are updated by the dropdown callbacks. Prefer their current
    // text, then fall back to the selected values to avoid stale form state.
    final className = _classController.text.trim().isNotEmpty
        ? _classController.text.trim()
        : (_selectedClass ?? '').trim();

    final section = _sectionNotApplicable
        ? 'NA'
        : (_sectionController.text.trim().isNotEmpty
        ? _sectionController.text.trim()
        : (_selectedSection ?? '').trim());

    final subject = _subjectController.text.trim().isNotEmpty
        ? _subjectController.text.trim()
        : (_selectedSubject ?? '').trim();

    debugPrint(
      'ADD_ASSIGNMENT tapped: class=$className, section=$section, '
          'subject=$subject, na=$_sectionNotApplicable',
    );

    if (className.isEmpty) {
      _showAssignmentMessage('Please select a class.', Colors.orange);
      return;
    }

    if (section.isEmpty) {
      _showAssignmentMessage(
        'Please select a section or enable Section not applicable (NA).',
        Colors.orange,
      );
      return;
    }

    final subjectName = subject.isEmpty ? 'General' : subject;
    final normalizedClass = className.toLowerCase();
    final normalizedSection = section.toLowerCase();
    final normalizedSubject = subjectName.toLowerCase();

    final isDuplicate = _assigned.any((item) {
      final existingClass = (item['class'] ?? item['className'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      final existingSection =
      (item['section'] ?? '').toString().trim().toLowerCase();
      final existingSubject =
      (item['subject'] ?? 'General').toString().trim().toLowerCase();

      return existingClass == normalizedClass &&
          existingSection == normalizedSection &&
          existingSubject == normalizedSubject;
    });

    if (isDuplicate) {
      _showAssignmentMessage(
        'This subject is already assigned to this class and section.',
        Colors.orange,
      );
      return;
    }

    final makeClassTeacher = _isClassTeacherAssignment;

    setState(() {
      if (makeClassTeacher) {
        for (final assignment in _assigned) {
          assignment['isClassTeacher'] = false;
        }
      }

      _assigned.add(<String, dynamic>{
        'class': className,
        'section': section,
        'subject': subjectName,
        'isClassTeacher': makeClassTeacher,
        'assignedAt': Timestamp.now(),
      });

      _selectedClass = null;
      _selectedSection = null;
      _selectedSubject = null;
      _classController.clear();
      _sectionController.clear();
      _subjectController.clear();
      _sectionNotApplicable = false;
      _isClassTeacherAssignment = false;
    });

    debugPrint('ADD_ASSIGNMENT success. Total assignments: ${_assigned.length}');
    _showAssignmentMessage(
      '$className - $section ($subjectName) added successfully.',
      Colors.green,
    );
  }

  void _showAssignmentMessage(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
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

  Future<void> _saveAssignments({
    bool closeAfterSave = true,
    bool showSuccess = true,
    List<Map<String, dynamic>>? rollbackOnFailure,
  }) async {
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
          'isClassTeacher': item['isClassTeacher'] == true,
          'assignedAt': item['assignedAt'] ?? Timestamp.now(),
        };
      }).toList();

      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('teachers')
          .doc(widget.teacherId)
          .set({
        'assignedClasses': formattedAssignments,
        'classTeacherAssignment': _assigned.any(
                (item) => item['isClassTeacher'] == true)
            ? {
          'className': _assigned.firstWhere(
                (item) => item['isClassTeacher'] == true,
          )['class'],
          'section': _assigned.firstWhere(
                (item) => item['isClassTeacher'] == true,
          )['section'],
        }
            : null,
        'teacherType': _assigned.any(
                (item) => item['isClassTeacher'] == true)
            ? (_assigned.any((item) =>
        (item['subject'] ?? 'General').toString().trim().isNotEmpty &&
            (item['subject'] ?? 'General').toString().trim().toLowerCase() !=
                'general')
            ? 'Both'
            : 'Class Teacher')
            : 'Subject Teacher',
        'updatedAt': Timestamp.now(),
      }, SetOptions(merge: true));

      if (context.mounted) {
        if (showSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Classes assigned successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
        if (closeAfterSave) Navigator.pop(context, true);
      }
    } catch (e) {
      debugPrint('Error saving assignments: $e');
      if (context.mounted) {
        if (rollbackOnFailure != null) {
          setState(() {
            _assigned
              ..clear()
              ..addAll(
                rollbackOnFailure.map<Map<String, dynamic>>(
                      (item) => Map<String, dynamic>.from(item),
                ),
              );
          });
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save class-teacher status: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }
}