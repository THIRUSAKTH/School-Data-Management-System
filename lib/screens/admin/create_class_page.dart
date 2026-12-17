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

  @override
  Widget build(BuildContext context) {
    final isValid = _classController.text.trim().isNotEmpty &&
        (_isEarlyYearsClass || _selectedNameFormat != null) &&
        _classNameFormatError == null &&
        (_sectionNotApplicable || _sectionController.text.trim().isNotEmpty) &&
        !_isDuplicate;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: const Text(
          "Create New Class",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.list_alt_rounded),
            tooltip: 'All Classes / Class Management',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (context) =>
                      ClassManagementPage(schoolId: widget.schoolId),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadExistingClasses,
            tooltip: "Refresh",
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeaderCard(),
            const SizedBox(height: 20),
            _buildFormCard(),
            const SizedBox(height: 20),
            _buildInfoCard(),
            const SizedBox(height: 24),
            _buildCreateButton(isValid),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.deepPurple, Colors.purple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.deepPurple.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.add_comment,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Add New Class",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Create a new class with section and assign teacher",
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Class Information",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),

          // Pre KG, LKG and UKG do not require a class-name format.
          if (!_isEarlyYearsClass) ...[
            // Class Name Format Selector
            DropdownButtonFormField<String>(
              value: _selectedNameFormat,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Class Name Format *',
                helperText: 'Choose one format and use it consistently.',
                prefixIcon: const Icon(
                  Icons.rule,
                  color: Colors.deepPurple,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: Colors.deepPurple,
                    width: 2,
                  ),
                ),
              ),
              items: const [
                DropdownMenuItem(value: 'Grade 10', child: Text('Grade 10')),
                DropdownMenuItem(value: 'Class 10', child: Text('Class 10')),
                DropdownMenuItem(value: '10', child: Text('10')),
                DropdownMenuItem(value: '10th Std', child: Text('10th Std')),
                DropdownMenuItem(value: 'Class X', child: Text('Class X')),
                DropdownMenuItem(value: 'Other', child: Text('Other (Custom name)')),
              ],
              onChanged: (value) {
                setState(() {
                  _selectedNameFormat = value;
                });
                _checkDuplicate();
              },
            ),
            const SizedBox(height: 16),
          ],

          // Class Name Field
          TextField(
            controller: _classController,
            onChanged: (_) => _checkDuplicate(),
            decoration: InputDecoration(
              labelText: "Class Name *",
              hintText: _isEarlyYearsClass
                  ? "Enter Pre KG, LKG or UKG"
                  : "Enter a name matching the selected format",
              prefixIcon: const Icon(Icons.class_, color: Colors.deepPurple),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.deepPurple, width: 2),
              ),
              errorText: _isDuplicate
                  ? "Class already exists"
                  : _classNameFormatError,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
          const SizedBox(height: 16),

          // Section Field
          TextField(
            controller: _sectionController,
            enabled: !_sectionNotApplicable,
            onChanged: (_) => _checkDuplicate(),
            decoration: InputDecoration(
              labelText: "Section *",
              hintText: "e.g., A, B, C (or choose NA below)",
              prefixIcon: const Icon(Icons.group, color: Colors.deepPurple),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.deepPurple, width: 2),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _sectionNotApplicable,
            activeColor: Colors.deepPurple,
            title: const Text(
              'Not Applicable (NA)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Choose this if the class does not use sections.',
              style: TextStyle(fontSize: 11),
            ),
            onChanged: (value) {
              setState(() {
                _sectionNotApplicable = value ?? false;
                if (_sectionNotApplicable) {
                  _sectionController.text = 'NA';
                } else {
                  _sectionController.clear();
                }
              });
              _checkDuplicate();
            },
          ),
          const SizedBox(height: 16),

          // Room Number Field
          TextField(
            controller: _roomNoController,
            decoration: InputDecoration(
              labelText: "Room Number (Optional)",
              hintText: "e.g., 101, Ground Floor",
              prefixIcon: const Icon(Icons.meeting_room, color: Colors.deepPurple),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.deepPurple, width: 2),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
          const SizedBox(height: 20),

          // Class Teacher Dropdown
          const Text(
            "Assign Class Teacher (Optional)",
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          _buildTeacherDropdown(),

          // Preview Section
          if (_classController.text.isNotEmpty && _sectionController.text.isNotEmpty && !_isDuplicate)
            Container(
              margin: const EdgeInsets.only(top: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.deepPurple.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.deepPurple.shade200),
              ),
              child: Row(
                children: [
                  const Icon(Icons.preview, color: Colors.deepPurple),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Class ID Preview",
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                        Text(
                          "${_classController.text.trim()}_${_sectionNotApplicable ? 'NA' : _sectionController.text.trim().toUpperCase()}",
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTeacherDropdown() {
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
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.error_outline, color: Colors.red),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "Error loading teachers",
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.warning, color: Colors.orange),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "No teachers available. Please add teachers first.",
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          );
        }

        final teachers = snapshot.data!.docs;

        return DropdownButtonFormField<String>(
          value: _selectedClassTeacher,
          hint: const Text("Select Class Teacher (Optional)"),
          isExpanded: true,
          decoration: InputDecoration(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.deepPurple, width: 2),
            ),
            prefixIcon: const Icon(Icons.person, color: Colors.deepPurple),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          ),
          items: [
            const DropdownMenuItem<String>(
              value: null,
              child: Text("None"),
            ),
            ...teachers.map((doc) {
              final teacherData = doc.data() as Map<String, dynamic>;
              return DropdownMenuItem<String>(
                value: doc.id,
                child: Text(teacherData['name'] ?? 'Unknown'),
              );
            }).toList(),
          ],
          onChanged: (value) {
            setState(() {
              _selectedClassTeacher = value;
            });
          },
        );
      },
    );
  }

  Widget _buildInfoCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.info_outline, color: Colors.blue.shade700, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Important Note",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  "• Class ID will be generated automatically\n• Class Teacher can be assigned later\n• You can add subject teachers after creation",
                  style: TextStyle(fontSize: 11, color: Colors.blue.shade700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreateButton(bool isValid) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: _isLoading || !isValid ? null : _createClass,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.deepPurple,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 2,
        ),
        child: _isLoading
            ? const SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(
            color: Colors.white,
            strokeWidth: 2,
          ),
        )
            : const Text(
          "Create Class",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}