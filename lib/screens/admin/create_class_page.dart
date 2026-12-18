import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'class_management_page.dart';

class CreateClassPage extends StatefulWidget {
  final String schoolId;

  const CreateClassPage({super.key, required this.schoolId});

  @override
  State<CreateClassPage> createState() => _CreateClassPageState();
}

class _CreateClassPageState extends State<CreateClassPage> {
  final TextEditingController _classController = TextEditingController();
  final TextEditingController _sectionController = TextEditingController();
  final TextEditingController _roomNoController = TextEditingController();

  String? _selectedClassTeacher;
  bool _isLoading = false;
  bool _isDuplicate = false;
  bool _sectionNotApplicable = false;
  String? _selectedNameFormat;

  List<String> _existingClasses = [];

  @override
  void initState() {
    super.initState();
    _loadExistingClasses();
  }

  @override
  void dispose() {
    _classController.dispose();
    _sectionController.dispose();
    _roomNoController.dispose();
    super.dispose();
  }

  Future<void> _loadExistingClasses() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('classes')
          .get();

      _existingClasses = snapshot.docs.map((doc) => doc.id).toList();
    } catch (e) {
      debugPrint('Error loading existing classes: $e');
    }
  }

  // Pre-primary classes do not use the standard class-name format selector.
  bool get _isEarlyYearsClass {
    final normalized = _classController.text
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[-\\s]+'), ' ');
    return const {'PRE KG', 'LKG', 'UKG'}.contains(normalized);
  }

  String? get _classNameFormatError {
    final name = _classController.text.trim();

    if (name.isEmpty || _isEarlyYearsClass) return null;
    if (_selectedNameFormat == null) {
      return 'Please select a class name format.';
    }

    final patterns = <String, RegExp>{
      'Grade 10': RegExp(r'^Grade\s+\d{1,2}$'),
      'Class 10': RegExp(r'^Class\s+\d{1,2}$'),
      '10': RegExp(r'^\d{1,2}$'),
      '10th Std': RegExp(
        r'^\d{1,2}(st|nd|rd|th)\s+Std$',
      ),
      'Class X': RegExp(r'^Class\s+[IVXLCDM]+$'),
    };

    if (_selectedNameFormat == 'Other') return null;

    final pattern = patterns[_selectedNameFormat];
    if (pattern == null || !pattern.hasMatch(name)) {
      return 'Enter the class name in the selected format: '
          '$_selectedNameFormat (example: ${_formatExample(_selectedNameFormat!)}).';
    }

    if (_selectedNameFormat == '10th Std') {
      final match = RegExp(r'^(\d{1,2})(st|nd|rd|th)\s+Std$')
          .firstMatch(name);
      if (match != null) {
        final number = int.parse(match.group(1)!);
        final suffix = match.group(2)!;
        final expectedSuffix = number % 100 >= 11 && number % 100 <= 13
            ? 'th'
            : number % 10 == 1
            ? 'st'
            : number % 10 == 2
            ? 'nd'
            : number % 10 == 3
            ? 'rd'
            : 'th';
        if (suffix != expectedSuffix) {
          return 'Use the correct ordinal format (example: '
              '${_formatExample(_selectedNameFormat!)}).';
        }
      }
    }

    return null;
  }

  String _formatExample(String format) {
    switch (format) {
      case 'Grade 10':
        return 'Grade 10';
      case 'Class 10':
        return 'Class 10';
      case '10':
        return '10';
      case '10th Std':
        return '10th Std';
      case 'Class X':
        return 'Class X';
      default:
        return 'your custom class name';
    }
  }

  void _checkDuplicate() {
    final className = _classController.text.trim();
    final section = _sectionNotApplicable
        ? 'NA'
        : _sectionController.text.trim().toUpperCase();

    if (className.isNotEmpty && section.isNotEmpty) {
      final classId = "${className}_$section";
      setState(() {
        _isDuplicate = _existingClasses.contains(classId);
      });
    } else {
      setState(() {
        _isDuplicate = false;
      });
    }
  }

  Future<void> _createClass() async {
    final className = _classController.text.trim();
    final section = _sectionNotApplicable
        ? 'NA'
        : _sectionController.text.trim().toUpperCase();
    final roomNo = _roomNoController.text.trim();

    // Validation
    if (className.isEmpty) {
      _showError("Please enter class name");
      return;
    }

    if (!_isEarlyYearsClass && _selectedNameFormat == null) {
      _showError("Please select a class name format");
      return;
    }

    final formatError = _classNameFormatError;
    if (formatError != null) {
      setState(() {});
      _showError(formatError);
      return;
    }

    if (section.isEmpty) {
      _showError("Please enter section or choose Not Applicable");
      return;
    }

    final classId = "${className}_$section";

    // Check for duplicate
    if (_existingClasses.contains(classId)) {
      _showError("Class $className - $section already exists!");
      return;
    }

    setState(() => _isLoading = true);

    try {
      final schoolRef = FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId);

      // Create class document
      await schoolRef
          .collection('classes')
          .doc(classId)
          .set({
        "class": className,
        "section": section,
        "roomNo": roomNo.isEmpty ? null : roomNo,
        "classTeacherId": _selectedClassTeacher,
        "subjectTeachers": {},
        "createdAt": FieldValue.serverTimestamp(),
        "updatedAt": FieldValue.serverTimestamp(),
        "isActive": true,
      });

      // Update teacher's assigned classes if a class teacher is selected
      if (_selectedClassTeacher != null && _selectedClassTeacher!.isNotEmpty) {
        final teacherRef = schoolRef
            .collection('teachers')
            .doc(_selectedClassTeacher);

        final teacherDoc = await teacherRef.get();
        if (teacherDoc.exists) {
          List<dynamic> currentAssignments = teacherDoc['assignedClasses'] ?? [];

          // Check if already assigned
          if (!currentAssignments.contains(classId)) {
            await teacherRef.update({
              "assignedClasses": FieldValue.arrayUnion([classId]),
              "updatedAt": FieldValue.serverTimestamp(),
            });
          }
        }
      }

      // Clear the class details after success, but preserve the user's
      // Not Applicable choice. This checkbox changes only when the user
      // manually taps it.
      _classController.clear();
      _roomNoController.clear();

      setState(() {
        _sectionController.text = _sectionNotApplicable ? 'NA' : '';
        _selectedClassTeacher = null;
        _isDuplicate = false;
      });

      // Refresh existing classes list
      await _loadExistingClasses();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Class created successfully"),
            backgroundColor: Colors.green,
          ),
        );
        // Stay on the Create Class page so another class can be added.
      }
    } catch (e) {
      if (mounted) {
        _showError("Error creating class: $e");
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }

  static const Color _primary = Color(0xFF243B73);
  static const Color _accent = Color(0xFF3B65C9);
  static const Color _pageBg = Color(0xFFF4F6FB);
  static const Color _ink = Color(0xFF17233D);
  static const Color _muted = Color(0xFF718096);

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    required IconData icon,
    String? helper,
    String? error,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      errorText: error,
      prefixIcon: Icon(icon, color: _muted, size: 20),
      filled: true,
      fillColor: const Color(0xFFFAFBFE),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE4E9F2))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE4E9F2))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _accent, width: 1.6)),
      disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE9EDF4))),
    );
  }

  Widget _sectionHeading(String title, String subtitle, IconData icon) {
    return Row(children: [
      Container(width: 42, height: 42, decoration: BoxDecoration(color: const Color(0xFFEDF2FF), borderRadius: BorderRadius.circular(13)), child: Icon(icon, color: _accent, size: 21)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink)),
        const SizedBox(height: 3),
        Text(subtitle, style: const TextStyle(fontSize: 12, color: _muted)),
      ])),
    ]);
  }

  Widget _surfaceCard({required Widget child, EdgeInsets padding = const EdgeInsets.all(22)}) {
    return Container(width: double.infinity, padding: padding, decoration: BoxDecoration(
      color: Colors.white, borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xFFE9EDF4)),
      boxShadow: [BoxShadow(color: const Color(0xFF182B50).withValues(alpha: 0.045), blurRadius: 22, offset: const Offset(0, 8))],
    ), child: child);
  }

  @override
  Widget build(BuildContext context) {
    final isValid = _classController.text.trim().isNotEmpty &&
        (_isEarlyYearsClass || _selectedNameFormat != null) &&
        _classNameFormatError == null &&
        (_sectionNotApplicable || _sectionController.text.trim().isNotEmpty) &&
        !_isDuplicate;

    return Scaffold(
      backgroundColor: _pageBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 20,
        title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Create Class', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _ink)),
          SizedBox(height: 2),
          Text('Set up a class and assign its teacher', style: TextStyle(fontSize: 11, color: _muted, fontWeight: FontWeight.w400)),
        ]),
        actions: [
          IconButton(
            tooltip: 'Class management',
            style: IconButton.styleFrom(backgroundColor: const Color(0xFFF1F4FA), foregroundColor: _primary),
            icon: const Icon(Icons.view_list_rounded, size: 20),
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ClassManagementPage(schoolId: widget.schoolId))),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Refresh classes',
            style: IconButton.styleFrom(backgroundColor: const Color(0xFFF1F4FA), foregroundColor: _primary),
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: _loadExistingClasses,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _buildHeaderCard(),
            const SizedBox(height: 20),
            _buildFormCard(),
            const SizedBox(height: 16),
            _buildInfoCard(),
            const SizedBox(height: 22),
            _buildCreateButton(isValid),
            const SizedBox(height: 8),
            const Center(child: Text('You can add another class after saving this one.', style: TextStyle(fontSize: 11, color: _muted))),
          ]),
        ),
      ))),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(23),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_primary, Color(0xFF365DB0)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: _primary.withValues(alpha: 0.20), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Row(children: [
        Container(width: 54, height: 54, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(17), border: Border.all(color: Colors.white.withValues(alpha: 0.18))), child: const Icon(Icons.school_rounded, color: Colors.white, size: 28)),
        const SizedBox(width: 16),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Build your classroom', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
          SizedBox(height: 6),
          Text('Add class details, choose a section and optionally assign a class teacher.', style: TextStyle(color: Color(0xFFE2E9FA), fontSize: 12, height: 1.45)),
        ])),
      ]),
    );
  }

  Widget _buildFormCard() {
    return _surfaceCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sectionHeading('Class information', 'Enter the details used to identify this class.', Icons.edit_note_rounded),
      const SizedBox(height: 24),
      if (!_isEarlyYearsClass) ...[
        DropdownButtonFormField<String>(
          value: _selectedNameFormat,
          isExpanded: true,
          decoration: _fieldDecoration(label: 'Class name format *', hint: 'Choose a naming convention', icon: Icons.rule_rounded, helper: 'Use one consistent format throughout your school.'),
          items: const [
            DropdownMenuItem(value: 'Grade 10', child: Text('Grade 10')),
            DropdownMenuItem(value: 'Class 10', child: Text('Class 10')),
            DropdownMenuItem(value: '10', child: Text('10')),
            DropdownMenuItem(value: '10th Std', child: Text('10th Std')),
            DropdownMenuItem(value: 'Class X', child: Text('Class X')),
            DropdownMenuItem(value: 'Other', child: Text('Other (Custom name)')),
          ],
          onChanged: (value) { setState(() => _selectedNameFormat = value); _checkDuplicate(); },
        ),
        const SizedBox(height: 17),
      ],
      TextField(
        controller: _classController,
        onChanged: (_) => _checkDuplicate(),
        decoration: _fieldDecoration(
          label: 'Class name *',
          hint: _isEarlyYearsClass ? 'Enter Pre KG, LKG or UKG' : 'Example: Grade 10',
          icon: Icons.class_rounded,
          error: _isDuplicate ? 'This class and section already exist.' : _classNameFormatError,
        ),
      ),
      const SizedBox(height: 17),
      TextField(
        controller: _sectionController,
        enabled: !_sectionNotApplicable,
        onChanged: (_) => _checkDuplicate(),
        decoration: _fieldDecoration(label: 'Section *', hint: 'Example: A, B or C', icon: Icons.groups_rounded, helper: 'Choose Not Applicable if this class has no sections.'),
      ),
      const SizedBox(height: 7),
      Container(
        decoration: BoxDecoration(color: const Color(0xFFF7F9FD), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE9EDF4))),
        child: CheckboxListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          controlAffinity: ListTileControlAffinity.leading,
          value: _sectionNotApplicable,
          activeColor: _accent,
          title: const Text('Section not applicable (NA)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _ink)),
          subtitle: const Text('Save this class with the section value NA.', style: TextStyle(fontSize: 11, color: _muted)),
          onChanged: (value) {
            setState(() {
              _sectionNotApplicable = value ?? false;
              if (_sectionNotApplicable) { _sectionController.text = 'NA'; } else { _sectionController.clear(); }
            });
            _checkDuplicate();
          },
        ),
      ),
      const SizedBox(height: 17),
      TextField(controller: _roomNoController, decoration: _fieldDecoration(label: 'Room number (optional)', hint: 'Example: 101 or Ground Floor', icon: Icons.meeting_room_outlined)),
      const SizedBox(height: 24),
      _sectionHeading('Class teacher', 'Assign a teacher now or leave this for later.', Icons.person_pin_circle_outlined),
      const SizedBox(height: 14),
      _buildTeacherDropdown(),
      if (_classController.text.trim().isNotEmpty && (_sectionNotApplicable || _sectionController.text.trim().isNotEmpty) && !_isDuplicate) ...[
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(color: const Color(0xFFEEF3FF), borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFFD9E3FF))),
          child: Row(children: [
            const Icon(Icons.check_circle_outline_rounded, color: _accent),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Class ID preview', style: TextStyle(fontSize: 11, color: _muted, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text('${_classController.text.trim()}_${_sectionNotApplicable ? 'NA' : _sectionController.text.trim().toUpperCase()}', style: const TextStyle(fontSize: 14, color: _primary, fontWeight: FontWeight.w800, fontFamily: 'monospace')),
            ])),
          ]),
        ),
      ],
    ]));
  }

  Widget _buildTeacherDropdown() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('schools').doc(widget.schoolId).collection('teachers').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(padding: EdgeInsets.all(14), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
        }
        if (snapshot.hasError) {
          return _noticeBox('Unable to load teachers. Please try again.', Icons.error_outline_rounded, const Color(0xFFFFF1F0), const Color(0xFFB9382E));
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return _noticeBox('No teachers available. You can assign a class teacher later.', Icons.info_outline_rounded, const Color(0xFFFFF7E8), const Color(0xFF9A6500));
        }
        final teachers = snapshot.data!.docs;
        final validIds = teachers.map((doc) => doc.id).toSet();
        final selectedValue = validIds.contains(_selectedClassTeacher) ? _selectedClassTeacher : null;
        return DropdownButtonFormField<String>(
          value: selectedValue,
          hint: const Text('Select class teacher (optional)'),
          isExpanded: true,
          decoration: _fieldDecoration(label: 'Class teacher', hint: 'Choose a teacher', icon: Icons.person_outline_rounded),
          items: [
            const DropdownMenuItem<String>(value: null, child: Text('None')),
            ...teachers.map((doc) {
              final teacherData = doc.data() as Map<String, dynamic>;
              return DropdownMenuItem<String>(value: doc.id, child: Text((teacherData['name'] ?? 'Unknown').toString(), overflow: TextOverflow.ellipsis));
            }),
          ],
          onChanged: (value) => setState(() => _selectedClassTeacher = value),
        );
      },
    );
  }

  Widget _noticeBox(String message, IconData icon, Color background, Color foreground) {
    return Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(14)), child: Row(children: [Icon(icon, color: foreground, size: 20), const SizedBox(width: 10), Expanded(child: Text(message, style: TextStyle(color: foreground, fontSize: 12, height: 1.4)))]));
  }

  Widget _buildInfoCard() {
    return _surfaceCard(padding: const EdgeInsets.all(18), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(width: 40, height: 40, decoration: BoxDecoration(color: const Color(0xFFEFF4FF), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.lightbulb_outline_rounded, color: _accent)),
      const SizedBox(width: 13),
      const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Good to know', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _ink)),
        SizedBox(height: 6),
        Text('• A unique class ID is generated automatically.\n• You can assign a class teacher later.\n• Subject teachers can be added after class creation.', style: TextStyle(fontSize: 11, height: 1.65, color: _muted)),
      ])),
    ]));
  }

  Widget _buildCreateButton(bool isValid) {
    return SizedBox(width: double.infinity, height: 56, child: ElevatedButton.icon(
      onPressed: _isLoading || !isValid ? null : _createClass,
      icon: _isLoading ? const SizedBox(width: 19, height: 19, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.add_rounded, size: 22),
      label: Text(_isLoading ? 'Creating class...' : 'Create class', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
      style: ElevatedButton.styleFrom(backgroundColor: _primary, disabledBackgroundColor: const Color(0xFFB9C3D7), foregroundColor: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
    ));
  }
}
