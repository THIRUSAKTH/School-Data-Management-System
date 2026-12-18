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
    final width = MediaQuery.sizeOf(context).width;
    final contentWidth = width >= 1100 ? 980.0 : 760.0;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: const Color(0xFF17233C),
        titleSpacing: 20,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Add Student', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            Text('Create a student and parent account', style: TextStyle(fontSize: 11, color: Color(0xFF7B8495), fontWeight: FontWeight.w400)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _isLoadingClasses ? null : _loadAvailableClasses,
            tooltip: 'Refresh classes',
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: const Color(0xFFE9EDF4)),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: contentWidth),
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: width < 500 ? 14 : 24, vertical: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildIntroCard(),
                    const SizedBox(height: 18),
                    _buildFormCard(
                      title: 'Student information',
                      subtitle: 'Enter the student’s personal and academic details.',
                      icon: Icons.school_rounded,
                      children: [
                        _buildTextField(_nameController, 'Student Name *', Icons.person_outline_rounded),
                        _buildClassDropdown(),
                        if (_selectedClass != null) _buildSectionDropdown(),
                        _buildTextField(_rollController, 'Roll Number *', Icons.numbers_rounded, keyboardType: TextInputType.number),
                        _buildTextField(_admissionNoController, 'Admission Number', Icons.badge_outlined),
                        _buildDatePickerField(),
                        _buildTextField(_bloodGroupController, 'Blood Group', Icons.bloodtype_outlined),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildFormCard(
                      title: 'Parent / Guardian information',
                      subtitle: 'These details will be used to create or link the parent account.',
                      icon: Icons.family_restroom_rounded,
                      children: [
                        _buildTextField(_parentNameController, 'Parent Name *', Icons.person_outline_rounded),
                        _buildTextField(_parentEmailController, 'Parent Email *', Icons.email_outlined, keyboardType: TextInputType.emailAddress),
                        _buildTextField(_parentPhoneController, 'Parent Phone *', Icons.phone_outlined, keyboardType: TextInputType.phone),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildInfoCard(),
                    const SizedBox(height: 22),
                    _buildSubmitButton(),
                    const SizedBox(height: 10),
                    const Text('Please review the information before creating the account.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Color(0xFF8992A2))),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIntroCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF243B70), Color(0xFF4268A8)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: const Color(0xFF243B70).withValues(alpha: .16), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Row(children: [
        Container(width: 48, height: 48, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(15)), child: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white, size: 25)),
        const SizedBox(width: 14),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Student registration', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
          SizedBox(height: 4),
          Text('Complete the details below to add a student to your school.', style: TextStyle(color: Color(0xFFDCE6F7), fontSize: 12, height: 1.4)),
        ])),
      ]),
    );
  }

  Widget _buildFormCard({required String title, required String subtitle, required IconData icon, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE8ECF3)), boxShadow: [BoxShadow(color: const Color(0xFF1D2B45).withValues(alpha: .035), blurRadius: 14, offset: const Offset(0, 5))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 38, height: 38, decoration: BoxDecoration(color: _primaryColor.withValues(alpha: .09), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: _primaryColor, size: 20)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF202B40))),
            const SizedBox(height: 3),
            Text(subtitle, style: const TextStyle(fontSize: 11, color: Color(0xFF8992A2))),
          ])),
        ]),
        const SizedBox(height: 18),
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth >= 620 ? 2 : 1;
          if (columns == 1) {
            return Column(children: [for (var i = 0; i < children.length; i++) ...[children[i], if (i != children.length - 1) const SizedBox(height: 13)]]);
          }
          final rows = <Widget>[];
          for (var i = 0; i < children.length; i += 2) {
            rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: children[i]),
              const SizedBox(width: 14),
              Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox.shrink()),
            ]));
            if (i + 2 < children.length) rows.add(const SizedBox(height: 13));
          }
          return Column(children: rows);
        }),
      ]),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(children: [Icon(icon, color: _primaryColor), const SizedBox(width: 9), Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _primaryColor))]);
  }

  InputDecoration _fieldDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(fontSize: 12, color: Color(0xFF7D8798)),
      prefixIcon: Icon(icon, color: _primaryColor, size: 19),
      filled: true,
      fillColor: const Color(0xFFFAFBFD),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE4E9F1))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE4E9F1))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _primaryColor, width: 1.6)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD9534F))),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD9534F), width: 1.5)),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon, {TextInputType keyboardType = TextInputType.text, int maxLines = 1}) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 13, color: Color(0xFF263247), fontWeight: FontWeight.w500),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (label.contains('*') && text.isEmpty) return 'This field is required';
        if (label.contains('Email') && text.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) return 'Enter a valid email address';
        if (label.contains('Phone') && text.isNotEmpty && text.replaceAll(RegExp(r'\D'), '').length < 10) return 'Enter a valid phone number (min 10 digits)';
        if (label.contains('Roll Number') && text.isNotEmpty && !RegExp(r'^[0-9]+$').hasMatch(text)) return 'Roll number should contain only numbers';
        return null;
      },
      decoration: _fieldDecoration(label, icon),
    );
  }

  Widget _buildClassDropdown() {
    if (_isLoadingClasses) {
      return Container(height: 54, alignment: Alignment.centerLeft, padding: const EdgeInsets.symmetric(horizontal: 14), decoration: BoxDecoration(color: const Color(0xFFFAFBFD), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE4E9F1))), child: const Row(children: [SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 12), Text('Loading classes...', style: TextStyle(fontSize: 12, color: Color(0xFF7D8798)))]));
    }
    return DropdownButtonFormField<String>(
      value: _selectedClass,
      hint: const Text('Select Class *', style: TextStyle(fontSize: 12)),
      isExpanded: true,
      decoration: _fieldDecoration('Class *', Icons.class_outlined),
      items: _availableClasses.map((name) => DropdownMenuItem<String>(value: name, child: Text(name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)))).toList(),
      onChanged: _availableClasses.isEmpty ? null : _onClassChanged,
      validator: (value) => value == null ? 'Please select a class' : null,
    );
  }

  Widget _buildSectionDropdown() {
    if (_selectedClass == null) return const SizedBox.shrink();
    if (!_selectedClassHasSections) {
      return Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15), decoration: BoxDecoration(color: const Color(0xFFF3F6FA), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE4E9F1))), child: const Row(children: [Icon(Icons.info_outline_rounded, size: 19, color: Color(0xFF778399)), SizedBox(width: 10), Expanded(child: Text('Sections are not applicable for this class', style: TextStyle(fontSize: 12, color: Color(0xFF697589)))), Text('NA', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF34415A), fontSize: 12))]));
    }
    return DropdownButtonFormField<String>(
      value: _selectedSection,
      hint: const Text('Select Section *', style: TextStyle(fontSize: 12)),
      isExpanded: true,
      decoration: _fieldDecoration('Section *', Icons.groups_rounded),
      items: _availableSections.map((section) => DropdownMenuItem<String>(value: section, child: Text(section, style: const TextStyle(fontSize: 13)))).toList(),
      onChanged: (value) => setState(() { _selectedSection = value; _sectionController.text = value ?? ''; }),
      validator: (value) => _selectedClassHasSections && value == null ? 'Please select a section' : null,
    );
  }

  Widget _buildDatePickerField() {
    return GestureDetector(
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(context: context, initialDate: DateTime(now.year - 10, now.month, now.day), firstDate: DateTime(2000), lastDate: now, builder: (context, child) => Theme(data: Theme.of(context).copyWith(colorScheme: ColorScheme.fromSeed(seedColor: _primaryColor)), child: child!));
        if (picked != null && mounted) setState(() => _dobController.text = '${picked.day}/${picked.month}/${picked.year}');
      },
      child: AbsorbPointer(child: TextFormField(controller: _dobController, style: const TextStyle(fontSize: 13, color: Color(0xFF263247)), decoration: _fieldDecoration('Date of Birth', Icons.calendar_month_rounded).copyWith(suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF8992A2))))),
    );
  }

  Widget _buildInfoCard() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(color: const Color(0xFFF0F5FF), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFDCE7FA))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.lock_person_outlined, color: Color(0xFF4268A8), size: 22),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Parent account details', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF263B62))),
          const SizedBox(height: 5),
          const Text('A new parent account uses the temporary password below. Existing parent accounts keep their current password.', style: TextStyle(fontSize: 11, height: 1.45, color: Color(0xFF65748D))),
          const SizedBox(height: 9),
          Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)), child: Row(mainAxisSize: MainAxisSize.min, children: [const Text('Temporary password  ', style: TextStyle(fontSize: 10, color: Color(0xFF778399))), SelectableText(defaultParentPassword, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF263B62)))])),
        ])),
      ]),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      height: 54,
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : _addStudent,
        icon: _isLoading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.person_add_alt_1_rounded, size: 19),
        label: Text(_isLoading ? 'Creating account...' : 'Create Student & Parent Account', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
        style: ElevatedButton.styleFrom(backgroundColor: _primaryColor, foregroundColor: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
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

