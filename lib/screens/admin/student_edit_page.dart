import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class StudentEditPage extends StatefulWidget {
  final String schoolId;
  final String studentId;

  const StudentEditPage({
    super.key,
    required this.schoolId,
    required this.studentId,
  });

  @override
  State<StudentEditPage> createState() => _StudentEditPageState();
}

class _StudentEditPageState extends State<StudentEditPage> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _classController = TextEditingController();
  final _sectionController = TextEditingController();
  final _rollController = TextEditingController();
  final _admissionNoController = TextEditingController();
  final _parentNameController = TextEditingController();
  final _parentPhoneController = TextEditingController();
  final _parentEmailController = TextEditingController();
  final _addressController = TextEditingController();
  final _dobController = TextEditingController();

  DateTime? _dob;
  String? _selectedGender;
  String? _selectedClass;
  String? _selectedSection;
  String? _selectedBloodGroup;
  bool _isLoading = true;
  bool _isUpdating = false;
  String? _loadError;

  final List<String> _genders = ['Male', 'Female', 'Other'];
  final List<String> _bloodGroups = [
    'A+', 'A-', 'B+', 'B-', 'O+', 'O-', 'AB+', 'AB-',
  ];
  List<String> _availableClasses = [];
  // NA is available when a class does not use sections.
  // Existing section names are retained when loading older student records.
  final List<String> _availableSections = ['A', 'B', 'C', 'D', 'NA'];

  CollectionReference<Map<String, dynamic>> get _studentsCollection =>
      FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students');

  @override
  void initState() {
    super.initState();
    _loadStudent();
    _loadAvailableClasses();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _classController.dispose();
    _sectionController.dispose();
    _rollController.dispose();
    _admissionNoController.dispose();
    _parentNameController.dispose();
    _parentPhoneController.dispose();
    _parentEmailController.dispose();
    _addressController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  Future<void> _loadAvailableClasses() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('classes')
          .get();
      final classes = snapshot.docs
          .map((doc) =>
          (doc.data()['name'] ?? doc.data()['class'] ?? '').toString())
          .where((name) => name.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
      if (!mounted) return;
      setState(() {
        _availableClasses = classes;
        if (_selectedClass != null &&
            _selectedClass!.isNotEmpty &&
            !_availableClasses.contains(_selectedClass)) {
          _availableClasses.add(_selectedClass!);
        }
      });
    } catch (e) {
      debugPrint('Error loading classes: $e');
    }
  }

  String _normalizeBloodGroup(String? value) {
    if (value == null) return '';
    return value.replaceAll('+ve', '+').replaceAll('-ve', '-').trim();
  }

  Future<void> _loadStudent() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }
    try {
      final doc = await _studentsCollection.doc(widget.studentId).get();
      if (!mounted) return;
      if (!doc.exists) {
        setState(() {
          _isLoading = false;
          _loadError = 'Student record could not be found.';
        });
        return;
      }

      final data = doc.data() ?? <String, dynamic>{};
      _nameController.text = (data['name'] ?? '').toString();
      _selectedClass = data['class']?.toString();
      _classController.text = _selectedClass ?? '';
      _selectedSection = data['section']?.toString();
      _sectionController.text = _selectedSection ?? '';
      // Keep any previously saved/custom section visible in the dropdown.
      if (_selectedSection != null &&
          _selectedSection!.trim().isNotEmpty &&
          !_availableSections.contains(_selectedSection)) {
        _availableSections.add(_selectedSection!);
      }
      _rollController.text = (data['rollNo'] ?? '').toString();
      _admissionNoController.text = (data['admissionNo'] ?? '').toString();
      _parentNameController.text = (data['parentName'] ?? '').toString();
      _parentPhoneController.text = (data['parentPhone'] ?? '').toString();
      _parentEmailController.text = (data['parentEmail'] ?? '').toString();
      _selectedBloodGroup =
          _normalizeBloodGroup(data['bloodGroup']?.toString());
      _addressController.text = (data['address'] ?? '').toString();
      _selectedGender = _genders.contains(data['gender']) ? data['gender'] : null;

      final rawDob = data['dob'];
      if (rawDob is Timestamp) {
        _dob = rawDob.toDate();
      } else if (rawDob is String && rawDob.isNotEmpty) {
        _dob = DateTime.tryParse(rawDob);
        if (_dob == null) {
          try {
            _dob = DateFormat('dd/MM/yyyy').parseStrict(rawDob);
          } catch (_) {}
        }
      }
      _dobController.text =
      _dob == null ? '' : DateFormat('dd MMM yyyy').format(_dob!);

      if (_selectedClass != null &&
          _selectedClass!.isNotEmpty &&
          !_availableClasses.contains(_selectedClass)) {
        _availableClasses.add(_selectedClass!);
      }
      setState(() => _isLoading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Unable to load student details. Please try again.';
      });
      _showMessage('Error loading student: $e', isError: true);
    }
  }

  Future<void> _updateStudent() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isUpdating = true);
    try {
      final updateData = <String, dynamic>{
        'name': _nameController.text.trim(),
        'class': _selectedClass ?? _classController.text.trim(),
        'section': _selectedSection ?? _sectionController.text.trim(),
        'rollNo': _rollController.text.trim(),
        'admissionNo': _admissionNoController.text.trim(),
        'parentName': _parentNameController.text.trim(),
        'parentPhone': _parentPhoneController.text.trim(),
        'parentEmail': _parentEmailController.text.trim(),
        'bloodGroup': _selectedBloodGroup,
        'address': _addressController.text.trim(),
        'gender': _selectedGender,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (_dob != null) {
        updateData['dob'] = Timestamp.fromDate(_dob!);
      }

      await _studentsCollection.doc(widget.studentId).update(updateData);
      if (!mounted) return;
      _showMessage('Student details updated successfully.');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Unable to update student: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  Future<void> _selectDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 10, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'SELECT DATE OF BIRTH',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: _primary,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: _ink,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _dob = picked;
        _dobController.text = DateFormat('dd MMM yyyy').format(picked);
      });
    }
  }

  Future<void> _confirmDelete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        icon: const Icon(Icons.delete_forever_outlined,
            color: Color(0xFFDC3545), size: 34),
        title: const Text('Delete student?'),
        content: const Text(
          'This will permanently remove this student record. This action cannot be undone.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC3545),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete student'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    setState(() => _isUpdating = true);
    try {
      await _studentsCollection.doc(widget.studentId).delete();
      final className = _selectedClass;
      if (className != null && className.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('schools')
            .doc(widget.schoolId)
            .collection('classes')
            .doc(className)
            .collection('students')
            .doc(widget.studentId)
            .delete();
      }
      if (!mounted) return;
      _showMessage('Student deleted successfully.');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Unable to delete student: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? _danger : _success,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ));
  }

  static const Color _primary = Color(0xFF3156A6);
  static const Color _primaryDark = Color(0xFF1C3266);
  static const Color _ink = Color(0xFF1D2939);
  static const Color _muted = Color(0xFF667085);
  static const Color _line = Color(0xFFE7ECF3);
  static const Color _canvas = Color(0xFFF5F7FB);
  static const Color _danger = Color(0xFFDC3545);
  static const Color _success = Color(0xFF16845B);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _canvas,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        titleSpacing: 8,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Edit student',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            Text('Update student information',
                style: TextStyle(fontSize: 11, color: _muted)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Delete student',
            onPressed: _isUpdating || _isLoading ? null : _confirmDelete,
            icon: const Icon(Icons.delete_outline_rounded, color: _danger),
          ),
          const SizedBox(width: 8),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _line),
        ),
      ),
      body: _isLoading
          ? const Center(
        child: CircularProgressIndicator(color: _primary),
      )
          : _loadError != null
          ? _buildErrorState()
          : AbsorbPointer(
        absorbing: _isUpdating,
        child: Form(
          key: _formKey,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: wide ? 32 : 16,
                  vertical: 24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1040),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildPageBanner(),
                        const SizedBox(height: 22),
                        if (wide)
                          Row(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _buildStudentInfoCard(),
                              ),
                              const SizedBox(width: 18),
                              Expanded(
                                child: Column(
                                  children: [
                                    _buildParentInfoCard(),
                                    const SizedBox(height: 18),
                                    _buildAdditionalInfoCard(),
                                  ],
                                ),
                              ),
                            ],
                          )
                        else ...[
                          _buildStudentInfoCard(),
                          const SizedBox(height: 18),
                          _buildParentInfoCard(),
                          const SizedBox(height: 18),
                          _buildAdditionalInfoCard(),
                        ],
                        const SizedBox(height: 24),
                        _buildUpdateButton(),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.person_off_outlined, size: 54, color: _muted),
            const SizedBox(height: 14),
            Text(_loadError!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _ink, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _loadStudent,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_primaryDark, _primary, Color(0xFF5278C5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: _primary.withValues(alpha: 0.18),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: const Icon(Icons.manage_accounts_rounded,
                color: Colors.white, size: 29),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Student details',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    )),
                SizedBox(height: 5),
                Text('Keep academic and family information accurate.',
                    style: TextStyle(
                        color: Colors.white70, fontSize: 12, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget child,
    Color accent = _primary,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF172B4D).withValues(alpha: 0.035),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: _ink,
                            fontSize: 16,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(subtitle,
                        style: const TextStyle(color: _muted, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }

  Widget _buildStudentInfoCard() {
    return _sectionCard(
      title: 'Student information',
      subtitle: 'Personal identity and academic placement',
      icon: Icons.school_rounded,
      child: Column(
        children: [
          _buildTextField(_nameController, 'Student name *',
              Icons.person_outline_rounded, required: true),
          const SizedBox(height: 14),
          _buildClassDropdown(),
          const SizedBox(height: 14),
          _buildSectionDropdown(),
          const SizedBox(height: 14),
          _buildTextField(_rollController, 'Roll number *',
              Icons.numbers_rounded, required: true, numeric: true),
          const SizedBox(height: 14),
          _buildTextField(_admissionNoController, 'Admission number',
              Icons.badge_outlined),
          const SizedBox(height: 14),
          _buildGenderDropdown(),
          const SizedBox(height: 14),
          _buildDatePickerField(),
        ],
      ),
    );
  }

  Widget _buildParentInfoCard() {
    return _sectionCard(
      title: 'Parent / guardian',
      subtitle: 'Primary contact information',
      icon: Icons.family_restroom_rounded,
      accent: const Color(0xFF16845B),
      child: Column(
        children: [
          _buildTextField(_parentNameController, 'Parent name',
              Icons.person_outline_rounded),
          const SizedBox(height: 14),
          _buildTextField(_parentPhoneController, 'Parent phone',
              Icons.phone_outlined, numeric: true, phone: true),
          const SizedBox(height: 14),
          _buildTextField(_parentEmailController, 'Parent email',
              Icons.mail_outline_rounded, email: true),
        ],
      ),
    );
  }

  Widget _buildAdditionalInfoCard() {
    return _sectionCard(
      title: 'Additional information',
      subtitle: 'Health and address details',
      icon: Icons.assignment_ind_outlined,
      accent: const Color(0xFF9864C8),
      child: Column(
        children: [
          _buildBloodGroupDropdown(),
          const SizedBox(height: 14),
          _buildTextField(_addressController, 'Residential address',
              Icons.location_on_outlined, maxLines: 3),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _muted, fontSize: 13),
      prefixIcon: Icon(icon, color: _muted, size: 19),
      filled: true,
      fillColor: const Color(0xFFFAFBFD),
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: _line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: _line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: _primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: _danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: _danger, width: 1.5),
      ),
    );
  }

  Widget _buildTextField(
      TextEditingController controller,
      String label,
      IconData icon, {
        bool required = false,
        bool numeric = false,
        bool phone = false,
        bool email = false,
        int maxLines = 1,
      }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: email
          ? TextInputType.emailAddress
          : (numeric ? TextInputType.phone : TextInputType.text),
      textCapitalization:
      email ? TextCapitalization.none : TextCapitalization.words,
      style: const TextStyle(color: _ink, fontSize: 13),
      decoration: _inputDecoration(label, icon),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (required && text.isEmpty) return 'This field is required';
        if (email && text.isNotEmpty &&
            !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
          return 'Enter a valid email address';
        }
        if (phone && text.isNotEmpty &&
            text.replaceAll(RegExp(r'\D'), '').length < 10) {
          return 'Enter a valid phone number';
        }
        if (label.toLowerCase().contains('roll number') &&
            text.isNotEmpty &&
            !RegExp(r'^[0-9]+$').hasMatch(text)) {
          return 'Use numbers only';
        }
        return null;
      },
    );
  }

  Widget _buildClassDropdown() {
    if (_availableClasses.isEmpty) {
      return _buildTextField(
        _classController, 'Class *', Icons.class_outlined, required: true,
      );
    }
    final value = _availableClasses.contains(_selectedClass)
        ? _selectedClass
        : null;
    return DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      decoration: _inputDecoration('Class *', Icons.class_outlined),
      hint: const Text('Select class'),
      items: _availableClasses
          .map((name) => DropdownMenuItem(value: name, child: Text(name)))
          .toList(),
      onChanged: (value) => setState(() {
        _selectedClass = value;
        _classController.text = value ?? '';
      }),
      validator: (value) =>
      (value ?? _classController.text).trim().isEmpty
          ? 'Please select a class'
          : null,
    );
  }

  Widget _buildSectionDropdown() {
    // Build a unique list so an existing value (even a legacy/custom one)
    // remains selectable and is not lost when this page is edited.
    final sections = <String>{..._availableSections};
    final previousSection = _sectionController.text.trim();
    if (previousSection.isNotEmpty) sections.add(previousSection);

    return DropdownButtonFormField<String>(
      value: sections.contains(_selectedSection) ? _selectedSection : null,
      isExpanded: true,
      decoration: _inputDecoration('Section *', Icons.groups_2_outlined),
      hint: const Text('Select section'),
      items: sections.map((section) {
        return DropdownMenuItem<String>(
          value: section,
          child: Text(section == 'NA' ? 'NA (No Section)' : 'Section $section'),
        );
      }).toList(),
      onChanged: (value) => setState(() {
        _selectedSection = value;
        _sectionController.text = value ?? '';
      }),
      validator: (value) =>
      (value ?? _sectionController.text).trim().isEmpty
          ? 'Please select a section or choose NA'
          : null,
    );
  }

  Widget _buildGenderDropdown() {
    return DropdownButtonFormField<String>(
      value: _selectedGender,
      isExpanded: true,
      decoration: _inputDecoration('Gender', Icons.wc_outlined),
      hint: const Text('Select gender'),
      items: _genders
          .map((value) => DropdownMenuItem(value: value, child: Text(value)))
          .toList(),
      onChanged: (value) => setState(() => _selectedGender = value),
    );
  }

  Widget _buildBloodGroupDropdown() {
    return DropdownButtonFormField<String>(
      value: _bloodGroups.contains(_selectedBloodGroup)
          ? _selectedBloodGroup
          : null,
      isExpanded: true,
      decoration: _inputDecoration('Blood group', Icons.bloodtype_outlined),
      hint: const Text('Select blood group'),
      items: _bloodGroups
          .map((value) => DropdownMenuItem(value: value, child: Text(value)))
          .toList(),
      onChanged: (value) => setState(() => _selectedBloodGroup = value),
    );
  }

  Widget _buildDatePickerField() {
    return TextFormField(
      controller: _dobController,
      readOnly: true,
      onTap: _selectDateOfBirth,
      style: const TextStyle(color: _ink, fontSize: 13),
      decoration: _inputDecoration(
        'Date of birth',
        Icons.calendar_month_outlined,
      ).copyWith(
        suffixIcon: IconButton(
          onPressed: _selectDateOfBirth,
          icon: const Icon(Icons.event_outlined, color: _primary),
        ),
      ),
    );
  }

  Widget _buildUpdateButton() {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton.icon(
        onPressed: _isUpdating ? null : _updateStudent,
        style: FilledButton.styleFrom(
          backgroundColor: _primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: _primary.withValues(alpha: 0.55),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          elevation: 0,
        ),
        icon: _isUpdating
            ? const SizedBox(
          width: 19,
          height: 19,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Colors.white,
          ),
        )
            : const Icon(Icons.save_outlined),
        label: Text(
          _isUpdating ? 'Saving changes...' : 'Save student changes',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
