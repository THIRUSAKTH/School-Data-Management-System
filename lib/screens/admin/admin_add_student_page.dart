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
  final GlobalKey<FormFieldState<String>> _dobFieldKey =
  GlobalKey<FormFieldState<String>>();

  // Controllers
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _classController = TextEditingController();
  final TextEditingController _sectionController = TextEditingController();
  final TextEditingController _rollController = TextEditingController();
  final TextEditingController _parentEmailController = TextEditingController();
  final TextEditingController _fatherNameController = TextEditingController();
  final TextEditingController _motherNameController = TextEditingController();
  final TextEditingController _guardianNameController = TextEditingController();
  final TextEditingController _guardianRelationshipController = TextEditingController();
  final TextEditingController _guardianAddressController = TextEditingController();
  final TextEditingController _parentPhoneController = TextEditingController();
  final TextEditingController _admissionNoController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _bloodGroupController = TextEditingController();

  bool _isLoading = false;
  bool _isLoadingClasses = true;
  String? _selectedClass;
  String? _selectedSection;
  String _contactType = 'parents'; // parents, guardian, none
  String? _selectedBloodGroup;

  static const List<String> _bloodGroupOptions = [
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-',
  ];

  bool get _hasParentAccount => _contactType != 'none';
  String get _primaryContactName {
    if (_contactType == 'guardian') return _guardianNameController.text.trim();
    final father = _fatherNameController.text.trim();
    final mother = _motherNameController.text.trim();
    return [father, mother].where((name) => name.isNotEmpty).join(' & ');
  }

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
    _fatherNameController.dispose();
    _motherNameController.dispose();
    _guardianNameController.dispose();
    _guardianRelationshipController.dispose();
    _guardianAddressController.dispose();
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
      final classesSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('classes')
          .get();

      final Map<String, Set<String>> classSections = {};
      for (final doc in classesSnapshot.docs) {
        final data = doc.data();
        final className =
        (data['class'] ?? data['className'] ?? data['name'] ?? '')
            .toString()
            .trim();
        final section =
        (data['section'] ?? 'NA').toString().trim().toUpperCase();

        if (className.isEmpty) continue;
        classSections
            .putIfAbsent(className, () => <String>{})
            .add(section.isEmpty ? 'NA' : section);
      }

      if (!mounted) return;
      setState(() {
        _classSections
          ..clear()
          ..addAll(
            classSections.map(
                  (className, sections) =>
                  MapEntry(className, sections.toList()..sort()),
            ),
          );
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
    final sections =
    className == null
        ? <String>[]
        : List<String>.from(_classSections[className] ?? const <String>[]);
    final actualSections =
    sections.where((section) => section.toUpperCase() != 'NA').toList();

    setState(() {
      _selectedClass = className;
      _classController.text = className ?? '';
      _selectedSection = null;
      _sectionController.text = actualSections.isEmpty ? 'NA' : '';
      _availableSections = actualSections;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _dobFieldKey.currentState?.validate();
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
            Text(
              'Add Student',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            Text(
              'Create a student and parent account',
              style: TextStyle(
                fontSize: 11,
                color: Color(0xFF7B8495),
                fontWeight: FontWeight.w400,
              ),
            ),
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
                padding: EdgeInsets.symmetric(
                  horizontal: width < 500 ? 14 : 24,
                  vertical: 22,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildIntroCard(),
                    const SizedBox(height: 18),
                    _buildFormCard(
                      title: 'Student information',
                      subtitle:
                      'Enter the student’s personal and academic details.',
                      icon: Icons.school_rounded,
                      children: [
                        _buildTextField(
                          _nameController,
                          'Student Name *',
                          Icons.person_outline_rounded,
                        ),
                        _buildClassDropdown(),
                        if (_selectedClass != null) _buildSectionDropdown(),
                        _buildTextField(
                          _rollController,
                          'Roll Number *',
                          Icons.numbers_rounded,
                          keyboardType: TextInputType.number,
                        ),
                        _buildTextField(
                          _admissionNoController,
                          'Admission Number',
                          Icons.badge_outlined,
                        ),
                        _buildDatePickerField(),
                        _buildBloodGroupDropdown(),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildFormCard(
                      title: 'Parent / Guardian information',
                      subtitle:
                      "Enter parent details when available. If parent details are unavailable, enter the guardian's full details.",
                      icon: Icons.family_restroom_rounded,
                      children: [
                        _buildContactTypeSelector(),
                        if (_contactType == 'parents') ...[
                          _buildTextField(
                            _fatherNameController,
                            'Father Name *',
                            Icons.person_outline_rounded,
                          ),
                          _buildTextField(
                            _motherNameController,
                            'Mother Name *',
                            Icons.person_outline_rounded,
                          ),
                        ] else if (_contactType == 'guardian') ...[
                          _buildTextField(
                            _guardianNameController,
                            'Guardian Full Name *',
                            Icons.person_outline_rounded,
                          ),
                          _buildTextField(
                            _guardianRelationshipController,
                            'Relationship with Student *',
                            Icons.family_restroom_rounded,
                          ),
                          _buildTextField(
                            _guardianAddressController,
                            'Guardian Address',
                            Icons.location_on_outlined,
                            maxLines: 2,
                          ),
                        ],
                        if (_hasParentAccount) ...[
                          _buildTextField(
                            _parentEmailController,
                            'Login Email *',
                            Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                          ),
                          _buildTextField(
                            _parentPhoneController,
                            'Contact Phone *',
                            Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                          ),
                        ] else
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0F4FA),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'No parent or guardian account will be created. The student will be registered without a linked parent account.',
                              style: TextStyle(fontSize: 12, color: Color(0xFF607087), height: 1.4),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (_hasParentAccount) _buildInfoCard(),
                    const SizedBox(height: 22),
                    _buildSubmitButton(),
                    const SizedBox(height: 10),
                    const Text(
                      'Please review the information before creating the account.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 11, color: Color(0xFF8992A2)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContactTypeSelector() {
    return DropdownButtonFormField<String>(
      value: _contactType,
      isExpanded: true,
      decoration: _fieldDecoration('Registration Type *', Icons.family_restroom_rounded),
      items: const [
        DropdownMenuItem(value: 'parents', child: Text('Parent Details Available (Father & Mother)')),
        DropdownMenuItem(
          value: 'guardian',
          child: Text('Parent Details Not Available – Guardian Details'),
        ),
        DropdownMenuItem(value: 'none', child: Text('No Parent or Guardian Details Available')),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          _contactType = value;
          _fatherNameController.clear();
          _motherNameController.clear();
          _guardianNameController.clear();
          _guardianRelationshipController.clear();
          _guardianAddressController.clear();
          _parentEmailController.clear();
          _parentPhoneController.clear();
        });
      },
      validator: (value) => value == null ? 'Select a registration type' : null,
    );
  }

  Widget _buildIntroCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF243B70), Color(0xFF4268A8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF243B70).withValues(alpha: .16),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .14),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.person_add_alt_1_rounded,
              color: Colors.white,
              size: 25,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Student registration',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Complete the details below to add a student to your school.',
                  style: TextStyle(
                    color: Color(0xFFDCE6F7),
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8ECF3)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1D2B45).withValues(alpha: .035),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: _primaryColor.withValues(alpha: .09),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: _primaryColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF202B40),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF8992A2),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 620 ? 2 : 1;
              if (columns == 1) {
                return Column(
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      children[i],
                      if (i != children.length - 1) const SizedBox(height: 13),
                    ],
                  ],
                );
              }
              final rows = <Widget>[];
              for (var i = 0; i < children.length; i += 2) {
                rows.add(
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: children[i]),
                      const SizedBox(width: 14),
                      Expanded(
                        child:
                        i + 1 < children.length
                            ? children[i + 1]
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                );
                if (i + 2 < children.length)
                  rows.add(const SizedBox(height: 13));
              }
              return Column(children: rows);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: _primaryColor),
        const SizedBox(width: 9),
        Text(
          title,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: _primaryColor,
          ),
        ),
      ],
    );
  }

  InputDecoration _fieldDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(fontSize: 12, color: Color(0xFF7D8798)),
      prefixIcon: Icon(icon, color: _primaryColor, size: 19),
      filled: true,
      fillColor: const Color(0xFFFAFBFD),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE4E9F1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE4E9F1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _primaryColor, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD9534F)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD9534F), width: 1.5),
      ),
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
      style: const TextStyle(
        fontSize: 13,
        color: Color(0xFF263247),
        fontWeight: FontWeight.w500,
      ),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (label.contains('*') && text.isEmpty)
          return 'This field is required';
        if (label.contains('Email') &&
            text.isNotEmpty &&
            !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text))
          return 'Enter a valid email address';
        if (label.contains('Phone') &&
            text.isNotEmpty &&
            text.replaceAll(RegExp(r'\D'), '').length < 10)
          return 'Enter a valid phone number (min 10 digits)';
        if (label.contains('Roll Number') &&
            text.isNotEmpty &&
            !RegExp(r'^[0-9]+$').hasMatch(text))
          return 'Roll number should contain only numbers';
        return null;
      },
      decoration: _fieldDecoration(label, icon),
    );
  }

  Widget _buildBloodGroupDropdown() {
    return DropdownButtonFormField<String>(
      value: _selectedBloodGroup,
      isExpanded: true,
      decoration: _fieldDecoration(
        'Blood Group',
        Icons.bloodtype_outlined,
      ),
      hint: const Text('Select Blood Group', style: TextStyle(fontSize: 12)),
      items: _bloodGroupOptions
          .map(
            (bloodGroup) => DropdownMenuItem<String>(
          value: bloodGroup,
          child: Text(
            bloodGroup,
            style: const TextStyle(fontSize: 13),
          ),
        ),
      )
          .toList(),
      onChanged: (value) {
        setState(() {
          _selectedBloodGroup = value;
          _bloodGroupController.text = value ?? '';
        });
      },
      validator: (value) {
        if (value != null && !_bloodGroupOptions.contains(value)) {
          return 'Please select a valid blood group';
        }
        return null;
      },
    );
  }

  Widget _buildClassDropdown() {
    if (_isLoadingClasses) {
      return Container(
        height: 54,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFFAFBFD),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE4E9F1)),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 17,
              height: 17,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 12),
            Text(
              'Loading classes...',
              style: TextStyle(fontSize: 12, color: Color(0xFF7D8798)),
            ),
          ],
        ),
      );
    }
    return DropdownButtonFormField<String>(
      value: _selectedClass,
      hint: const Text('Select Class *', style: TextStyle(fontSize: 12)),
      isExpanded: true,
      decoration: _fieldDecoration('Class *', Icons.class_outlined),
      items:
      _availableClasses
          .map(
            (name) => DropdownMenuItem<String>(
          value: name,
          child: Text(
            name,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13),
          ),
        ),
      )
          .toList(),
      onChanged: _availableClasses.isEmpty ? null : _onClassChanged,
      validator: (value) => value == null ? 'Please select a class' : null,
    );
  }

  Widget _buildSectionDropdown() {
    if (_selectedClass == null) return const SizedBox.shrink();
    if (!_selectedClassHasSections) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F6FA),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE4E9F1)),
        ),
        child: const Row(
          children: [
            Icon(
              Icons.info_outline_rounded,
              size: 19,
              color: Color(0xFF778399),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Sections are not applicable for this class',
                style: TextStyle(fontSize: 12, color: Color(0xFF697589)),
              ),
            ),
            Text(
              'NA',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: Color(0xFF34415A),
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }
    return DropdownButtonFormField<String>(
      value: _selectedSection,
      hint: const Text('Select Section *', style: TextStyle(fontSize: 12)),
      isExpanded: true,
      decoration: _fieldDecoration('Section *', Icons.groups_rounded),
      items:
      _availableSections
          .map(
            (section) => DropdownMenuItem<String>(
          value: section,
          child: Text(section, style: const TextStyle(fontSize: 13)),
        ),
      )
          .toList(),
      onChanged:
          (value) => setState(() {
        _selectedSection = value;
        _sectionController.text = value ?? '';
      }),
      validator:
          (value) =>
      _selectedClassHasSections && value == null
          ? 'Please select a section'
          : null,
    );
  }

  // Age bands are inclusive. The comparison uses the exact calendar date,
  // including month and day, rather than the birth year alone.
  ({int minMonths, int maxMonths, String label})? _ageBandForSelectedClass() {
    final raw = (_selectedClass ?? _classController.text).trim().toUpperCase();
    final normalized = raw.replaceAll(RegExp(r'[^A-Z0-9]'), '');

    if (normalized.contains('PREKG') ||
        normalized.contains('PREKINDERGARTEN')) {
      return (minMonths: 30, maxMonths: 36, label: 'Pre-KG');
    }
    if (normalized.contains('LKG') ||
        normalized.contains('LOWERKINDERGARTEN')) {
      return (minMonths: 42, maxMonths: 48, label: 'LKG');
    }
    if (normalized.contains('UKG') ||
        normalized.contains('UPPERKINDERGARTEN')) {
      return (minMonths: 54, maxMonths: 60, label: 'UKG');
    }

    // Recognise common names for Class/Grade/Standard 1 without matching 10.
    final isFirstStandard = <String>{
      '1',
      '1ST',
      '1STSTANDARD',
      'FIRSTSTANDARD',
      'CLASS1',
      'CLASS1ST',
      'GRADE1',
      'GRADE1ST',
      'STANDARD1',
      'STANDARD1ST',
      'STD1',
      'STD1ST',
      'ISTANDARD',
      'I',
    }.contains(normalized);
    if (isFirstStandard) {
      return (minMonths: 66, maxMonths: 72, label: '1st Standard');
    }
    return null;
  }

  DateTime? _parseDateOfBirth() {
    final value = _dobController.text.trim();
    final parts = value.split('/');
    if (parts.length != 3) return null;

    final day = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final year = int.tryParse(parts[2]);
    if (day == null || month == null || year == null) return null;

    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  DateTime _dateMinusMonths(DateTime date, int months) {
    // Normalize to midnight so the time component cannot reject a valid DOB.
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final targetMonthIndex =
        normalizedDate.year * 12 + normalizedDate.month - 1 - months;
    final year = targetMonthIndex ~/ 12;
    final month = targetMonthIndex % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(
      year,
      month,
      normalizedDate.day > lastDay ? lastDay : normalizedDate.day,
    );
  }

  bool _isEligibleForSelectedClass(DateTime dob) {
    final band = _ageBandForSelectedClass();
    if (band == null) return true;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final normalizedDob = DateTime(dob.year, dob.month, dob.day);
    final earliestDob = _dateMinusMonths(today, band.maxMonths);
    final latestDob = _dateMinusMonths(today, band.minMonths);
    return !normalizedDob.isBefore(earliestDob) &&
        !normalizedDob.isAfter(latestDob);
  }

  String _ageEligibilityError() {
    final band = _ageBandForSelectedClass();
    if (band == null)
      return 'No age eligibility rule is configured for this class.';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final earliestDob = _dateMinusMonths(today, band.maxMonths);
    final latestDob = _dateMinusMonths(today, band.minMonths);
    String format(DateTime date) =>
        '${date.day.toString().padLeft(2, '0')}/'
            '${date.month.toString().padLeft(2, '0')}/${date.year}';
    return '${band.label} eligibility: age must be between '
        '${band.minMonths ~/ 12}.${(band.minMonths % 12) == 6 ? 5 : 0} and '
        '${band.maxMonths ~/ 12}.${(band.maxMonths % 12) == 6 ? 5 : 0} years. '
        'DOB must be from ${format(earliestDob)} to ${format(latestDob)}.';
  }

  Widget _buildDatePickerField() {
    final ageBand = _ageBandForSelectedClass();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          onTap: () async {
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final currentDob = _parseDateOfBirth();

            // For classes with an age rule, restrict the calendar itself to
            // eligible DOBs. This prevents selecting a date that will fail
            // the form validation afterwards.
            final DateTime firstAllowedDate =
            ageBand == null
                ? DateTime(1900, 1, 1)
                : _dateMinusMonths(today, ageBand.maxMonths);
            final DateTime lastAllowedDate =
            ageBand == null
                ? today
                : _dateMinusMonths(today, ageBand.minMonths);

            DateTime initialDate;
            if (currentDob != null &&
                !currentDob.isBefore(firstAllowedDate) &&
                !currentDob.isAfter(lastAllowedDate)) {
              initialDate = DateTime(
                currentDob.year,
                currentDob.month,
                currentDob.day,
              );
            } else if (ageBand != null) {
              // Start at the newest DOB that is still eligible.
              initialDate = lastAllowedDate;
            } else {
              initialDate = today;
            }

            final picked = await showDatePicker(
              context: context,
              initialDate: initialDate,
              firstDate: firstAllowedDate,
              lastDate: lastAllowedDate,
              initialDatePickerMode: DatePickerMode.day,
              builder:
                  (context, child) => Theme(
                data: Theme.of(context).copyWith(
                  colorScheme: ColorScheme.fromSeed(
                    seedColor: _primaryColor,
                  ),
                ),
                child: child!,
              ),
            );

            if (picked != null && mounted) {
              setState(() {
                _dobController.text =
                '${picked.day.toString().padLeft(2, '0')}/'
                    '${picked.month.toString().padLeft(2, '0')}/'
                    '${picked.year}';
              });
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _dobFieldKey.currentState?.validate();
              });
            }
          },
          child: AbsorbPointer(
            child: TextFormField(
              key: _dobFieldKey,
              controller: _dobController,
              style: const TextStyle(fontSize: 13, color: Color(0xFF263247)),
              decoration: _fieldDecoration(
                ageBand == null
                    ? 'Date of Birth'
                    : 'Date of Birth * (${ageBand.label} age criteria)',
                Icons.calendar_month_rounded,
              ).copyWith(
                suffixIcon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF8992A2),
                ),
              ),
              validator: (value) {
                if (ageBand == null &&
                    (value == null || value.trim().isEmpty)) {
                  return null;
                }
                if (value == null || value.trim().isEmpty) {
                  return 'Please select the date of birth for ${ageBand!.label}.';
                }
                final dob = _parseDateOfBirth();
                if (dob == null) return 'Please select a valid date of birth.';
                final now = DateTime.now();
                final today = DateTime(now.year, now.month, now.day);
                if (DateTime(dob.year, dob.month, dob.day).isAfter(today)) {
                  return 'Date of birth cannot be in the future.';
                }
                if (ageBand != null && !_isEligibleForSelectedClass(dob)) {
                  return _ageEligibilityError();
                }
                return null;
              },
            ),
          ),
        ),
        if (ageBand != null) ...[
          const SizedBox(height: 8),
          _buildAgeEligibilityAlert(),
        ],
      ],
    );
  }

  Widget _buildAgeEligibilityAlert() {
    final band = _ageBandForSelectedClass();
    if (band == null) return const SizedBox.shrink();

    final dob = _parseDateOfBirth();
    if (_dobController.text.trim().isEmpty || dob == null) {
      return _buildEligibilityMessage(
        message:
        'Select the date of birth to check ${band.label} age eligibility.',
        isEligible: null,
      );
    }
    if (dob.isAfter(DateTime.now())) {
      return _buildEligibilityMessage(
        message: 'Date of birth cannot be in the future.',
        isEligible: false,
      );
    }
    if (!_isEligibleForSelectedClass(dob)) {
      return _buildEligibilityMessage(
        message: _ageEligibilityError(),
        isEligible: false,
      );
    }
    return _buildEligibilityMessage(
      message: 'Eligible for ${band.label} admission. Age requirement is met.',
      isEligible: true,
    );
  }

  Widget _buildEligibilityMessage({
    required String message,
    required bool? isEligible,
  }) {
    final Color backgroundColor;
    final Color foregroundColor;
    final IconData icon;

    if (isEligible == true) {
      backgroundColor = const Color(0xFFEAF7EE);
      foregroundColor = const Color(0xFF237A3B);
      icon = Icons.check_circle_outline_rounded;
    } else if (isEligible == false) {
      backgroundColor = const Color(0xFFFFEEEE);
      foregroundColor = const Color(0xFFC62828);
      icon = Icons.warning_amber_rounded;
    } else {
      backgroundColor = const Color(0xFFF0F4FA);
      foregroundColor = const Color(0xFF607087);
      icon = Icons.info_outline_rounded;
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: Container(
        key: ValueKey('$isEligible-$message'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: foregroundColor.withValues(alpha: 0.22)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: foregroundColor, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: foregroundColor,
                  fontSize: 11,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F5FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFDCE7FA)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.lock_person_outlined,
            color: Color(0xFF4268A8),
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Parent / guardian account details',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF263B62),
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'A new parent or guardian account uses the temporary password below. Existing accounts keep their current password.',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.45,
                    color: Color(0xFF65748D),
                  ),
                ),
                const SizedBox(height: 9),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Temporary password  ',
                        style: TextStyle(
                          fontSize: 10,
                          color: Color(0xFF778399),
                        ),
                      ),
                      SelectableText(
                        defaultParentPassword,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF263B62),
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

  Widget _buildSubmitButton() {
    return SizedBox(
      height: 54,
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : _addStudent,
        icon:
        _isLoading
            ? const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            color: Colors.white,
            strokeWidth: 2,
          ),
        )
            : const Icon(Icons.person_add_alt_1_rounded, size: 19),
        label: Text(
          _isLoading
              ? 'Creating account...'
              : _contactType == 'none'
              ? 'Create Student'
              : 'Create Student & Parent / Guardian Account',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: _primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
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

    // Check the selected class age band before creating/linking any parent account.
    final ageBand = _ageBandForSelectedClass();
    if (ageBand != null) {
      final dob = _parseDateOfBirth();
      if (dob == null) {
        _showError('Please select a valid date of birth for ${ageBand.label}.');
        return;
      }
      if (!_isEligibleForSelectedClass(dob)) {
        _showError(_ageEligibilityError());
        return;
      }
    }

    // Section is required only when the selected class has sections enabled.
    final String section =
    _selectedClassHasSections ? (_selectedSection ?? '').trim() : 'NA';
    if (_selectedClassHasSections && section.isEmpty) {
      _showError('Please select a section');
      return;
    }

    final String parentEmail =
    _hasParentAccount ? _parentEmailController.text.trim().toLowerCase() : '';

    if (_hasParentAccount) {
      if (_primaryContactName.isEmpty) {
        _showError(_contactType == 'guardian'
            ? 'Guardian full name is required when parent details are unavailable.'
            : 'Please enter the father and mother names.');
        return;
      }
      if (_contactType == 'guardian' &&
          _guardianRelationshipController.text.trim().isEmpty) {
        _showError('Please enter the guardian relationship with the student.');
        return;
      }
      if (parentEmail.isEmpty) {
        _showError('Login email is required.');
        return;
      }
      if (_parentPhoneController.text.trim().replaceAll(RegExp(r'\D'), '').length < 10) {
        _showError('Enter a valid contact phone number (min 10 digits).');
        return;
      }
    }

    setState(() => _isLoading = true);

    try {
      final schoolRef = FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId);

      String? parentUid;
      bool isNewParent = false;

      if (_hasParentAccount) {
        if (FirebaseAuth.instance.currentUser == null) {
          _showError('Admin not logged in');
          return;
        }

        final parentQuery = await schoolRef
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
                'Parent email already registered in Authentication. Use the existing parent record or another email.',
              );
              return;
            }
            rethrow;
          }
        } else {
          parentUid = parentQuery.docs.first.id;
        }

        final parentProfile = <String, dynamic>{
          'email': parentEmail,
          'name': _primaryContactName,
          'phone': _parentPhoneController.text.trim(),
          'contactType': _contactType,
          'firstLogin': isNewParent,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (_contactType == 'parents') {
          parentProfile['fatherName'] = _fatherNameController.text.trim();
          parentProfile['motherName'] = _motherNameController.text.trim();
        } else {
          parentProfile['guardianName'] = _guardianNameController.text.trim();
          parentProfile['guardianRelationship'] = _guardianRelationshipController.text.trim();
          parentProfile['guardianAddress'] = _guardianAddressController.text.trim();
        }

        await schoolRef.collection('parents').doc(parentUid).set(
          parentProfile,
          SetOptions(merge: true),
        );
      }

      // Create student record
      final studentData = {
        'name': _nameController.text.trim(),
        'class': className,
        'section': section,
        'rollNo': _rollController.text.trim(),
        'admissionNo': _admissionNoController.text.trim(),
        'dob':
        _parseDateOfBirth() == null
            ? _dobController.text.trim()
            : '${_parseDateOfBirth()!.year.toString().padLeft(4, '0')}-'
            '${_parseDateOfBirth()!.month.toString().padLeft(2, '0')}-'
            '${_parseDateOfBirth()!.day.toString().padLeft(2, '0')}',
        'bloodGroup': _bloodGroupController.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'contactType': _contactType,
        if (_contactType == 'parents') ...{
          'fatherName': _fatherNameController.text.trim(),
          'motherName': _motherNameController.text.trim(),
        } else if (_contactType == 'guardian') ...{
          'guardianName': _guardianNameController.text.trim(),
          'guardianRelationship': _guardianRelationshipController.text.trim(),
          'guardianAddress': _guardianAddressController.text.trim(),
        },
        if (parentUid != null) 'parentUid': parentUid,
        if (parentEmail.isNotEmpty) 'parentEmail': parentEmail,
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
        if (parentUid != null) 'parentUid': parentUid,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        await _showStudentCreatedDialog(
          email: parentEmail,
          password: defaultParentPassword,
          isNewParent: isNewParent,
          noParent: !_hasParentAccount,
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
    required bool noParent,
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
                  noParent
                      ? 'The student record has been created without a parent or guardian account.'
                      : isNewParent
                      ? 'The student record and parent/guardian account have been created successfully.'
                      : 'The student has been added and linked to the existing parent/guardian account.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                if (!noParent) Container(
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
                        'PARENT / GUARDIAN LOGIN DETAILS',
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
                      if (isNewParent && !noParent) ...[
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
    _fatherNameController.clear();
    _motherNameController.clear();
    _guardianNameController.clear();
    _guardianRelationshipController.clear();
    _guardianAddressController.clear();
    _parentPhoneController.clear();
    _contactType = 'parents';
    _admissionNoController.clear();
    _dobController.clear();
    _bloodGroupController.clear();
    _selectedBloodGroup = null;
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
