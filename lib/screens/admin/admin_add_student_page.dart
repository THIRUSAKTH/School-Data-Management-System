import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../app_config.dart';

class AdminAddStudentPage extends StatefulWidget {
  final String schoolId;

  const AdminAddStudentPage({super.key, required this.schoolId});

  @override
  State<AdminAddStudentPage> createState() => _AdminAddStudentPageState();
}

class _AdminAddStudentPageState extends State<AdminAddStudentPage> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _classController = TextEditingController();
  final TextEditingController _sectionController = TextEditingController();
  final TextEditingController _rollController = TextEditingController();
  final TextEditingController _parentEmailController = TextEditingController();
  final TextEditingController _parentNameController = TextEditingController();
  final TextEditingController _parentPhoneController = TextEditingController();
  final TextEditingController _admissionNoController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _bloodGroupController = TextEditingController();

  bool _isLoading = false;
  bool _isLoadingClasses = true;
  String? _selectedClass;
  String? _selectedSection;

  // Class and section options are loaded from the school's Firestore records.
  // Create Class stores documents as <className>_<section>, with section "NA"
  // when that class does not use sections.
  List<String> _availableClasses = [];
  final Map<String, List<String>> _classSections = {};
  List<String> _availableSections = [];

  bool get _selectedClassHasSections =>
      _availableSections.isNotEmpty &&
          !_availableSections.every((section) => section.toUpperCase() == 'NA');

  String get _selectedClassSectionValue =>
      _selectedClassHasSections ? (_selectedSection ?? '') : 'NA';

  // Default password for new parent accounts
  static const String defaultParentPassword = "Parent@123";

  // Get theme color from AppConfig or use default
  Color get _primaryColor => AppConfig.primaryColor;

  @override
  void initState() {
    super.initState();
    _loadAvailableClasses();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _classController.dispose();
    _sectionController.dispose();
    _rollController.dispose();
    _parentEmailController.dispose();
    _parentNameController.dispose();
    _parentPhoneController.dispose();
    _admissionNoController.dispose();
    _dobController.dispose();
    _bloodGroupController.dispose();
    super.dispose();
  }

  Future<void> _loadAvailableClasses() async {
    if (!mounted) return;
    setState(() => _isLoadingClasses = true);

    try {
      final classesSnapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('classes')
          .get();

      final Map<String, Set<String>> classSections = {};
      for (final doc in classesSnapshot.docs) {
        final data = doc.data();
        final className = (data['class'] ??
            data['className'] ??
            data['name'] ??
            '')
            .toString()
            .trim();
        final section = (data['section'] ?? 'NA')
            .toString()
            .trim()
            .toUpperCase();

        if (className.isEmpty) continue;
        classSections.putIfAbsent(className, () => <String>{}).add(
          section.isEmpty ? 'NA' : section,
        );
      }

      if (!mounted) return;
      setState(() {
        _classSections
          ..clear()
          ..addAll(classSections.map(
                (className, sections) => MapEntry(
              className,
              sections.toList()..sort(),
            ),
          ));
        _availableClasses = _classSections.keys.toList()..sort();
        _selectedClass = null;
        _selectedSection = null;
        _availableSections = [];
        _classController.clear();
        _sectionController.clear();
      });
    } catch (e) {
      debugPrint('Error loading classes: $e');
      if (mounted) {
        _showError('Unable to load classes. Please refresh and try again.');
      }
    } finally {
      if (mounted) setState(() => _isLoadingClasses = false);
    }
  }

  void _onClassChanged(String? className) {
    final sections = className == null
        ? <String>[]
        : List<String>.from(_classSections[className] ?? const <String>[]);
    final actualSections = sections
        .where((section) => section.toUpperCase() != 'NA')
        .toList();

    setState(() {
      _selectedClass = className;
      _classController.text = className ?? '';
      _selectedSection = null;
      _sectionController.text = actualSections.isEmpty ? 'NA' : '';
      _availableSections = actualSections;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: const Text(
          "Add New Student",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: _primaryColor,
        foregroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAvailableClasses,
            tooltip: "Refresh Classes",
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Student Information Section
              _buildSectionHeader("Student Information", Icons.person),
              const SizedBox(height: 12),
              _buildTextField(
                _nameController,
                "Student Name *",
                Icons.person_outline,
              ),
              const SizedBox(height: 12),
              _buildClassDropdown(),
              const SizedBox(height: 12),
              _buildSectionDropdown(),
              const SizedBox(height: 12),
              _buildTextField(_rollController, "Roll Number *", Icons.numbers),
              const SizedBox(height: 12),
              _buildTextField(
                _admissionNoController,
                "Admission Number",
                Icons.badge,
              ),
              const SizedBox(height: 12),
              _buildDatePickerField(),
              const SizedBox(height: 12),
              _buildTextField(
                _bloodGroupController,
                "Blood Group",
                Icons.bloodtype,
              ),

              const SizedBox(height: 24),

              // Parent Information Section
              _buildSectionHeader("Parent Information", Icons.family_restroom),
              const SizedBox(height: 12),
              _buildTextField(
                _parentNameController,
                "Parent Name *",
                Icons.person,
              ),
              const SizedBox(height: 12),
              _buildTextField(
                _parentEmailController,
                "Parent Email *",
                Icons.email,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 12),
              _buildTextField(
                _parentPhoneController,
                "Parent Phone *",
                Icons.phone,
                keyboardType: TextInputType.phone,
              ),

              const SizedBox(height: 24),

              // Info Card
              _buildInfoCard(),

              const SizedBox(height: 24),

              // Submit Button
              _buildSubmitButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: _primaryColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: _primaryColor, size: 20),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: _primaryColor,
          ),
        ),
      ],
    );
  }

  Widget _buildTextField(
      TextEditingController controller,
      String label,
      IconData icon, {
        TextInputType keyboardType = TextInputType.text,
        int maxLines = 1,
      }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 14),
      validator: (value) {
        if (label.contains('*') && (value == null || value.isEmpty)) {
          return "This field is required";
        }
        if (label.contains('Email') && value != null && value.isNotEmpty) {
          if (!value.contains('@') || !value.contains('.')) {
            return "Enter a valid email";
          }
        }
        if (label.contains('Phone') && value != null && value.isNotEmpty) {
          if (value.length < 10) {
            return "Enter a valid phone number (min 10 digits)";
          }
        }
        if (label.contains('Roll Number') &&
            value != null &&
            value.isNotEmpty) {
          if (!RegExp(r'^[0-9]+$').hasMatch(value)) {
            return "Roll number should contain only numbers";
          }
        }
        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 13),
        prefixIcon: Icon(icon, color: _primaryColor, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _primaryColor, width: 2),
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
    );
  }

  Widget _buildClassDropdown() {
    if (_isLoadingClasses) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    return DropdownButtonFormField<String>(
      value: _selectedClass,
      hint: const Text('Select Class *'),
      isExpanded: true,
      decoration: InputDecoration(
        prefixIcon: Icon(Icons.class_, color: _primaryColor, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _primaryColor, width: 2),
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      items: _availableClasses
          .map((className) => DropdownMenuItem<String>(
        value: className,
        child: Text(className),
      ))
          .toList(),
      onChanged: _availableClasses.isEmpty ? null : _onClassChanged,
      validator: (value) => value == null ? 'Please select a class' : null,
    );
  }

  Widget _buildSectionDropdown() {
    if (_selectedClass == null) return const SizedBox.shrink();

    // Classes created with Not Applicable (NA) do not require a section.
    if (!_selectedClassHasSections) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F3F5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: Colors.grey.shade600, size: 20),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Sections are not applicable for this class',
                style: TextStyle(fontSize: 13, color: Color(0xFF616161)),
              ),
            ),
            const Text('NA', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      );
    }

    return DropdownButtonFormField<String>(
      value: _selectedSection,
      hint: const Text('Select Section *'),
      isExpanded: true,
      decoration: InputDecoration(
        prefixIcon: Icon(Icons.group, color: _primaryColor, size: 20),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _primaryColor, width: 2),
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      items: _availableSections
          .map((section) => DropdownMenuItem<String>(
        value: section,
        child: Text(section),
      ))
          .toList(),
      onChanged: (value) {
        setState(() {
          _selectedSection = value;
          _sectionController.text = value ?? '';
        });
      },
      validator: (value) {
        if (_selectedClassHasSections && value == null) {
          return 'Please select a section';
        }
        return null;
      },
    );
  }

  Widget _buildDatePickerField() {
    return GestureDetector(
      onTap: () async {
        final DateTime? picked = await showDatePicker(
          context: context,
          initialDate: DateTime.now().subtract(const Duration(days: 365 * 10)),
          firstDate: DateTime(2000),
          lastDate: DateTime.now(),
        );
        if (picked != null) {
          setState(() {
            _dobController.text =
            "${picked.day}/${picked.month}/${picked.year}";
          });
        }
      },
      child: AbsorbPointer(
        child: TextFormField(
          controller: _dobController,
          decoration: InputDecoration(
            labelText: "Date of Birth",
            prefixIcon: Icon(Icons.cake, color: _primaryColor, size: 20),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: _primaryColor, width: 2),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _primaryColor.withValues(alpha: 0.1),
            _primaryColor.withValues(alpha: 0.2),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _primaryColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.info_outline, color: _primaryColor, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Parent Account Information",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 4),
                RichText(
                  text: TextSpan(
                    style: const TextStyle(fontSize: 11),
                    children: [
                      const TextSpan(
                        text: "Default Password: ",
                        style: TextStyle(color: Colors.grey),
                      ),
                      TextSpan(
                        text: defaultParentPassword,
                        style: TextStyle(
                          color: _primaryColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  "Parent can change password after first login",
                  style: TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _addStudent,
        style: ElevatedButton.styleFrom(
          backgroundColor: _primaryColor,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 2,
        ),
        child:
        _isLoading
            ? const SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(
            color: Colors.white,
            strokeWidth: 2,
          ),
        )
            : const Text(
          "Create Student & Parent Account",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Future<void> _addStudent() async {
    // Validate form
    if (!_formKey.currentState!.validate()) return;

    // Get class name
    final String className = _selectedClass ?? _classController.text.trim();
    if (className.isEmpty) {
      _showError("Please select a class");
      return;
    }

    // Section is required only when the selected class has sections enabled.
    final String section = _selectedClassHasSections
        ? (_selectedSection ?? '').trim()
        : 'NA';
    if (_selectedClassHasSections && section.isEmpty) {
      _showError('Please select a section');
      return;
    }

    // Validate parent email
    final String parentEmail = _parentEmailController.text.trim().toLowerCase();
    if (parentEmail.isEmpty) {
      _showError("Parent email is required");
      return;
    }

    setState(() => _isLoading = true);

    try {
      final schoolRef = FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId);

      final adminUser = FirebaseAuth.instance.currentUser;
      if (adminUser == null) {
        _showError("Admin not logged in");
        setState(() => _isLoading = false);
        return;
      }

      String parentUid;
      bool isNewParent = false;

      // Check if parent already exists
      final parentQuery =
      await schoolRef
          .collection('parents')
          .where('email', isEqualTo: parentEmail)
          .limit(1)
          .get();

      if (parentQuery.docs.isEmpty) {
        isNewParent = true;

        try {
          final userCredential = await FirebaseAuth.instance
              .createUserWithEmailAndPassword(
            email: parentEmail,
            password: defaultParentPassword,
          );
          parentUid = userCredential.user!.uid;
          await userCredential.user!.sendEmailVerification();
        } catch (authError) {
          if (authError.toString().contains('email-already-in-use')) {
            _showError(
              "Parent email already registered. Please use a different email.",
            );
            setState(() => _isLoading = false);
            return;
          }
          rethrow;
        }
      } else {
        parentUid = parentQuery.docs.first.id;
      }

      // Create/Update parent profile in Firestore
      await schoolRef.collection('parents').doc(parentUid).set({
        'email': parentEmail,
        'name': _parentNameController.text.trim(),
        'phone': _parentPhoneController.text.trim(),
        'firstLogin': isNewParent,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // Create student record
      final studentData = {
        'name': _nameController.text.trim(),
        'class': className,
        'section': section,
        'rollNo': _rollController.text.trim(),
        'parentUid': parentUid,
        'parentEmail': parentEmail,
        'admissionNo': _admissionNoController.text.trim(),
        'dob': _dobController.text.trim(),
        'bloodGroup': _bloodGroupController.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      final studentRef = await schoolRef
          .collection('students')
          .add(studentData);

      // Also add to class-specific collection
      final classDocumentId = '${className}_$section';
      await schoolRef
          .collection('classes')
          .doc(classDocumentId)
          .collection('students')
          .doc(studentRef.id)
          .set({
        'studentId': studentRef.id,
        'name': _nameController.text.trim(),
        'rollNo': _rollController.text.trim(),
        'parentUid': parentUid,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        await _showStudentCreatedDialog(
          email: parentEmail,
          password: defaultParentPassword,
          isNewParent: isNewParent,
        );

        // Keep the Add Student page open so the admin can add another student.
        // The success dialog is dismissed by its Done button; then reset the form.
        if (mounted) {
          _clearForm();
        }
      }
    } catch (e) {
      debugPrint('Error adding student: $e');
      _showError("Error: ${e.toString()}");
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _showStudentCreatedDialog({
    required String email,
    required String password,
    required bool isNewParent,
  }) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          elevation: 12,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE8F5E9),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: Color(0xFF2E7D32),
                    size: 42,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Student Added Successfully',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF202124),
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isNewParent
                      ? 'The student record and parent account have been created successfully.'
                      : 'The student has been added and linked to the existing parent account.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F6F8),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PARENT LOGIN DETAILS',
                        style: TextStyle(
                          color: Color(0xFF6B7280),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Email',
                        style: TextStyle(
                          color: Color(0xFF6B7280),
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 3),
                      SelectableText(
                        email,
                        style: const TextStyle(
                          color: Color(0xFF202124),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (isNewParent) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Temporary Password',
                          style: TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 3),
                        SelectableText(
                          password,
                          style: const TextStyle(
                            color: Color(0xFF202124),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 10),
                        const Text(
                          'This email belongs to an existing parent account. The existing login password remains unchanged.',
                          style: TextStyle(
                            color: Color(0xFF6B7280),
                            fontSize: 11,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (isNewParent) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'The parent can change the temporary password after signing in.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF6B7280),
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Done',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _clearForm() {
    _nameController.clear();
    _classController.clear();
    _sectionController.clear();
    _rollController.clear();
    _parentEmailController.clear();
    _parentNameController.clear();
    _parentPhoneController.clear();
    _admissionNoController.clear();
    _dobController.clear();
    _bloodGroupController.clear();
    setState(() {
      _selectedClass = null;
      _selectedSection = null;
      _availableSections = [];
    });
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }
}
