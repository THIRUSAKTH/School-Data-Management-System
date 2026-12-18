import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../app_config.dart';

class AdminAddTeacherPage extends StatefulWidget {
  final String schoolId;

  const AdminAddTeacherPage({super.key, required this.schoolId});

  @override
  State<AdminAddTeacherPage> createState() => _AdminAddTeacherPageState();
}

class _AdminAddTeacherPageState extends State<AdminAddTeacherPage> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _qualificationController = TextEditingController();
  final TextEditingController _experienceController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  // Data variables
  List<String> _selectedSubjects = [];
  List<String> _availableSubjects = [];
  List<Map<String, String>> _assignedClasses = [];

  bool _isLoading = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;
  DateTime? _joiningDate;
  String? _gender;
  String? _selectedDepartment;

  // Constants
  final List<String> _genders = ['Male', 'Female', 'Other'];
  List<String> _departments = [
    'Tamil',
    'English',
    'Mathematics',
    'Science',
    'Physics',
    'Chemistry',
    'Biology',
    'History',
    'Geography',
    'Computer Science',
    'Accountancy',
    'Commerce',
    'Economics',
    'Physical Education',
    'Arts',
    'Music',
  ];

  @override
  void initState() {
    super.initState();
    _loadAvailableSubjects();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _qualificationController.dispose();
    _experienceController.dispose();
    _addressController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _loadAvailableSubjects() async {
    try {
      final subjectsSnapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('subjects')
          .get();

      final departmentsSnapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('departments')
          .get();

      if (!mounted) return;
      if (subjectsSnapshot.docs.isNotEmpty) {
        setState(() {
          _availableSubjects = subjectsSnapshot.docs
              .map((doc) => doc['name'] as String)
              .toList();
        });
      } else {
        // Seed the school's default subjects so future additions/removals persist.
        final defaults = [
          "Tamil", "English", "Mathematics", "Physics", "Chemistry",
          "Biology", "History", "Geography", "Computer Science",
          "Accountancy", "Commerce", "Economics", "Physical Education",
          "Art", "Music",
        ];
        final subjectCollection = FirebaseFirestore.instance
            .collection('schools')
            .doc(widget.schoolId)
            .collection('subjects');
        final batch = FirebaseFirestore.instance.batch();
        for (final subject in defaults) {
          batch.set(subjectCollection.doc(), {
            'name': subject,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();
        if (!mounted) return;
        setState(() => _availableSubjects = defaults);
      }

      if (!mounted) return;
      if (departmentsSnapshot.docs.isNotEmpty) {
        setState(() {
          _departments = departmentsSnapshot.docs
              .map((doc) => doc.data()['name'] as String)
              .toSet()
              .toList()
            ..sort();
        });
      } else {
        // Seed default departments so department management persists.
        final departmentCollection = FirebaseFirestore.instance
            .collection('schools')
            .doc(widget.schoolId)
            .collection('departments');
        final batch = FirebaseFirestore.instance.batch();
        for (final department in _departments) {
          batch.set(departmentCollection.doc(), {
            'name': department,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();
      }
    } catch (e) {
      debugPrint('Error loading subjects: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF172033),
        elevation: 0,
        surfaceTintColor: Colors.white,
        centerTitle: false,
        titleSpacing: 20,
        toolbarHeight: 72,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Add Teacher', style: TextStyle(
              fontSize: 19, fontWeight: FontWeight.w800,
              color: Color(0xFF172033), letterSpacing: -0.4,
            )),
            SizedBox(height: 3),
            Text('Staff management  /  New profile', style: TextStyle(
              fontSize: 11, color: Color(0xFF8993A4), fontWeight: FontWeight.w500,
            )),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: IconButton(
              tooltip: 'Refresh subjects and departments',
              onPressed: _isLoading ? null : _loadAvailableSubjects,
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFFF3F5FA),
                foregroundColor: const Color(0xFF5267C8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 20),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final horizontalPadding = constraints.maxWidth >= 900 ? 28.0 : 16.0;
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  22,
                  horizontalPadding,
                  32,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildIntroBanner(),
                        const SizedBox(height: 22),
                        _buildSectionCard(
                          title: 'Personal information',
                          subtitle: 'Basic details and contact information',
                          icon: Icons.person_outline_rounded,
                          children: [
                            _responsivePair(
                              _buildTextField(
                                _nameController,
                                'Full Name *',
                                Icons.person_outline_rounded,
                              ),
                              _buildGenderDropdown(),
                            ),
                            const SizedBox(height: 16),
                            _responsivePair(
                              _buildTextField(
                                _emailController,
                                'Email Address *',
                                Icons.mail_outline_rounded,
                                keyboardType: TextInputType.emailAddress,
                              ),
                              _buildTextField(
                                _phoneController,
                                'Phone Number *',
                                Icons.phone_outlined,
                                keyboardType: TextInputType.phone,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildDatePickerField(),
                          ],
                        ),
                        const SizedBox(height: 18),
                        _buildSectionCard(
                          title: 'Professional information',
                          subtitle: 'Department, subjects and teaching background',
                          icon: Icons.work_outline_rounded,
                          children: [
                            _buildDepartmentSelection(),
                            const SizedBox(height: 16),
                            _buildSubjectsMultiselect(),
                            const SizedBox(height: 16),
                            _responsivePair(
                              _buildTextField(
                                _qualificationController,
                                'Qualification',
                                Icons.school_outlined,
                              ),
                              _buildTextField(
                                _experienceController,
                                'Years of Experience',
                                Icons.timeline_rounded,
                                keyboardType: TextInputType.number,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildTextField(
                              _addressController,
                              'Address',
                              Icons.location_on_outlined,
                              maxLines: 2,
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        _buildSectionCard(
                          title: 'Account security',
                          subtitle: 'Create secure login credentials for the teacher',
                          icon: Icons.shield_outlined,
                          children: [
                            _responsivePair(
                              _buildTextField(
                                _passwordController,
                                'Temporary Password *',
                                Icons.lock_outline_rounded,
                                isPassword: true,
                              ),
                              _buildTextField(
                                _confirmPasswordController,
                                'Confirm Password *',
                                Icons.lock_reset_rounded,
                                isPassword: true,
                                isConfirmPassword: true,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildInfoCard(),
                          ],
                        ),
                        const SizedBox(height: 22),
                        _buildSubmitButton(),
                        const SizedBox(height: 10),
                        const Center(
                          child: Text(
                            'Please review the details before creating the account.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF8792A2),
                              fontSize: 11,
                            ),
                          ),
                        ),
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

  Widget _buildIntroBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF172554), Color(0xFF334A9B), Color(0xFF5267C8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(color: Color(0x20283B80), blurRadius: 24, offset: Offset(0, 10)),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18, top: -30,
            child: Container(
              width: 125, height: 125,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.09), width: 22),
              ),
            ),
          ),
          Row(
            children: [
              Container(
                height: 58, width: 58,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                ),
                child: const Icon(Icons.badge_outlined, color: Colors.white, size: 29),
              ),
              const SizedBox(width: 18),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Build your teaching team',
                        style: TextStyle(color: Colors.white, fontSize: 20,
                            fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                    SizedBox(height: 7),
                    Text('Create a staff profile, assign academic responsibilities, and set up secure access.',
                        style: TextStyle(color: Color(0xFFDCE4FF), fontSize: 12, height: 1.55)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8ECF3)),
        boxShadow: const [
          BoxShadow(color: Color(0x080F172A), blurRadius: 22, offset: Offset(0, 7)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 44, width: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: const Color(0xFF465BC0), size: 22),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(
                        color: Color(0xFF182230), fontSize: 15,
                        fontWeight: FontWeight.w800, letterSpacing: -0.2)),
                    const SizedBox(height: 4),
                    Text(subtitle, style: const TextStyle(
                        color: Color(0xFF8993A4), fontSize: 11, height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Divider(height: 1, color: Color(0xFFF0F2F6)),
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _responsivePair(Widget first, Widget second) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 620) {
          return Column(
            children: [
              first,
              const SizedBox(height: 16),
              second,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 16),
            Expanded(child: second),
          ],
        );
      },
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Container(
          height: 38,
          width: 38,
          decoration: BoxDecoration(
            color: const Color(0xFFEEF2FF),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: const Color(0xFF465BC0), size: 20),
        ),
        const SizedBox(width: 11),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Color(0xFF1D2939),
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
        bool isPassword = false,
        bool isConfirmPassword = false,
      }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: isPassword
          ? (label.contains('Temporary') ? !_showPassword : !_showConfirmPassword)
          : false,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 13, color: Color(0xFF182230), fontWeight: FontWeight.w600),
      validator: (value) {
        if (label.contains('*') && (value == null || value.isEmpty)) return 'This field is required';
        if (label.contains('Email') && value != null && value.isNotEmpty &&
            (!value.contains('@') || !value.contains('.'))) return 'Enter a valid email';
        if (label.contains('Phone') && value != null && value.isNotEmpty && value.length < 10) {
          return 'Enter a valid phone number (min 10 digits)';
        }
        if (isPassword && value != null && value.isNotEmpty && value.length < 6) {
          return 'Password must be at least 6 characters';
        }
        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 12, color: Color(0xFF7C8798), fontWeight: FontWeight.w500),
        floatingLabelStyle: const TextStyle(color: Color(0xFF465BC0), fontWeight: FontWeight.w700),
        prefixIcon: Icon(icon, color: const Color(0xFF7B87B8), size: 19),
        suffixIcon: isPassword ? IconButton(
          icon: Icon(
            (label.contains('Temporary') ? _showPassword : _showConfirmPassword)
                ? Icons.visibility_rounded : Icons.visibility_off_rounded,
            color: const Color(0xFF8A94A6), size: 19,
          ),
          onPressed: () => setState(() {
            if (label.contains('Temporary')) {
              _showPassword = !_showPassword;
            } else {
              _showConfirmPassword = !_showConfirmPassword;
            }
          }),
        ) : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: Color(0xFFE3E8F0))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: Color(0xFFE3E8F0))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: Color(0xFF5267C8), width: 1.5)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: Color(0xFFD9485F))),
        focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: Color(0xFFD9485F), width: 1.3)),
        filled: true,
        fillColor: const Color(0xFFFCFDFE),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      ),
    );
  }

  Widget _buildGenderDropdown() {
    return DropdownButtonFormField<String>(
      value: _gender,
      hint: const Text("Select Gender *"),
      isExpanded: true,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.people_alt_outlined, color: Color(0xFF7B87B8), size: 19),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFFE3E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFF5267C8), width: 1.5),
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      items: _genders.map((gender) {
        return DropdownMenuItem(
          value: gender,
          child: Text(gender),
        );
      }).toList(),
      onChanged: (value) {
        setState(() {
          _gender = value;
        });
      },
      validator: (value) => value == null ? "Please select gender" : null,
    );
  }


  Widget _buildDepartmentSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDepartmentDropdown(),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 9,
          children: [
            OutlinedButton.icon(
              onPressed: _isLoading ? null : _addDepartment,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Add department'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF465BC0),
                side: const BorderSide(color: Color(0xFFD9E0FA)),
                backgroundColor: const Color(0xFFF7F8FF),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _selectedDepartment == null || _isLoading ? null : _removeSelectedDepartment,
              icon: const Icon(Icons.delete_outline_rounded, size: 17),
              label: const Text('Remove selected'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFCC3D4A),
                side: const BorderSide(color: Color(0xFFF1D5D9)),
                backgroundColor: const Color(0xFFFFF9FA),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        const Text('Manage the departments available for teacher assignment.',
            style: TextStyle(fontSize: 11, color: Color(0xFF929BAB))),
      ],
    );
  }

  Widget _buildDepartmentDropdown() {
    return DropdownButtonFormField<String>(
      value: _selectedDepartment,
      hint: const Text("Select Department"),
      isExpanded: true,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.apartment_rounded, color: Color(0xFF7B87B8), size: 19),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFFE3E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFF5267C8), width: 1.5),
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      items: [
        const DropdownMenuItem<String>(
          value: null,
          child: Text("Select Department"),
        ),
        ..._departments.map((dept) {
          return DropdownMenuItem(
            value: dept,
            child: Text(dept),
          );
        }).toList(),
      ],
      onChanged: (value) {
        setState(() {
          _selectedDepartment = value;
        });
      },
    );
  }

  Widget _buildSubjectsMultiselect() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFBFE),
        border: Border.all(color: const Color(0xFFE5EAF2)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Teaching subjects *', style: TextStyle(
                        color: Color(0xFF263247), fontWeight: FontWeight.w800, fontSize: 13)),
                    SizedBox(height: 4),
                    Text('Select every subject this teacher can teach.',
                        style: TextStyle(color: Color(0xFF8A94A6), fontSize: 11)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(20)),
                child: Text('${_selectedSubjects.length} selected',
                    style: const TextStyle(color: Color(0xFF465BC0), fontSize: 10, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 40,
            child: Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _isLoading ? null : _addSubject,
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Add new subject'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF465BC0),
                  side: const BorderSide(color: Color(0xFFD9E0FA)),
                  backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (_availableSubjects.isEmpty)
            const Text('No subjects available. Add a subject to continue.',
                style: TextStyle(color: Color(0xFF929BAB), fontSize: 12))
          else
            Wrap(
              spacing: 9,
              runSpacing: 9,
              children: _availableSubjects.map((subject) {
                final isSelected = _selectedSubjects.contains(subject);
                return Container(
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFFEEF2FF) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isSelected ? const Color(0xFFC9D3FF) : const Color(0xFFE5EAF2)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() {
                          if (isSelected) {
                            _selectedSubjects.remove(subject);
                          } else {
                            _selectedSubjects.add(subject);
                          }
                        }),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
                                  size: 15, color: isSelected ? const Color(0xFF465BC0) : const Color(0xFFABB3C1)),
                              const SizedBox(width: 7),
                              Text(subject, style: TextStyle(fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: isSelected ? const Color(0xFF34458F) : const Color(0xFF596579))),
                            ],
                          ),
                        ),
                      ),
                      Container(width: 1, height: 22, color: const Color(0xFFE1E6EF)),
                      InkWell(
                        borderRadius: const BorderRadius.horizontal(right: Radius.circular(11)),
                        onTap: _isLoading ? null : () => _removeSubject(subject),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                          child: Icon(Icons.close_rounded, size: 14, color: Color(0xFFCC5360)),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          if (_selectedSubjects.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 13),
              child: Row(children: [
                Icon(Icons.info_outline_rounded, color: Color(0xFFD18B32), size: 15),
                SizedBox(width: 6),
                Text('Select at least one subject to continue.',
                    style: TextStyle(color: Color(0xFFB47727), fontSize: 11, fontWeight: FontWeight.w600)),
              ]),
            ),
        ],
      ),
    );
  }

  Future<String?> _askForOptionName({
    required String title,
    required String hint,
  }) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            hintText: hint,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onSubmitted: (value) {
            if (value.trim().isNotEmpty) {
              Navigator.pop(dialogContext, value.trim());
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                Navigator.pop(dialogContext, controller.text.trim());
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _addSubject() async {
    final name = await _askForOptionName(
      title: 'Add subject',
      hint: 'Enter subject name',
    );
    if (name == null || !mounted) return;

    if (_availableSubjects.any((item) => item.toLowerCase() == name.toLowerCase())) {
      _showError('This subject already exists.');
      return;
    }

    try {
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('subjects')
          .add({
        'name': name,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      setState(() => _availableSubjects.add(name));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$name subject added.')),
      );
    } catch (e) {
      _showError('Unable to add subject: $e');
    }
  }

  Future<void> _removeSubject(String subject) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove subject?'),
        content: Text('Remove "$subject" from the available subjects?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('subjects')
          .where('name', isEqualTo: subject)
          .get();
      final batch = FirebaseFirestore.instance.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      if (!mounted) return;
      setState(() {
        _availableSubjects.remove(subject);
        _selectedSubjects.remove(subject);
      });
    } catch (e) {
      _showError('Unable to remove subject: $e');
    }
  }

  Future<void> _addDepartment() async {
    final name = await _askForOptionName(
      title: 'Add department',
      hint: 'Enter department name',
    );
    if (name == null || !mounted) return;

    if (_departments.any((item) => item.toLowerCase() == name.toLowerCase())) {
      _showError('This department already exists.');
      return;
    }

    try {
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('departments')
          .add({
        'name': name,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      setState(() {
        _departments.add(name);
        _departments.sort();
        _selectedDepartment = name;
      });
    } catch (e) {
      _showError('Unable to add department: $e');
    }
  }

  Future<void> _removeSelectedDepartment() async {
    final department = _selectedDepartment;
    if (department == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove department?'),
        content: Text('Remove "$department" from the available departments?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('departments')
          .where('name', isEqualTo: department)
          .get();
      final batch = FirebaseFirestore.instance.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      if (!mounted) return;
      setState(() {
        _departments.remove(department);
        _selectedDepartment = null;
      });
    } catch (e) {
      _showError('Unable to remove department: $e');
    }
  }

  Widget _buildDatePickerField() {
    final dateText = _joiningDate == null
        ? ''
        : '${_joiningDate!.day.toString().padLeft(2, "0")}/${_joiningDate!.month.toString().padLeft(2, "0")}/${_joiningDate!.year}';

    return InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _joiningDate ?? DateTime.now(),
          firstDate: DateTime(2000),
          lastDate: DateTime.now(),
        );
        if (picked != null && mounted) {
          setState(() => _joiningDate = picked);
        }
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Joining Date',
          prefixIcon: const Icon(
            Icons.calendar_month_outlined,
            color: Color(0xFF6574C9),
            size: 20,
          ),
          suffixIcon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: Color(0xFF7B8798),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: Color(0xFFE3E8F0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: const BorderSide(color: Color(0xFFE3E8F0)),
          ),
          filled: true,
          fillColor: const Color(0xFFFCFDFE),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 17,
          ),
        ),
        child: Text(
          dateText.isEmpty ? 'Select joining date' : dateText,
          style: TextStyle(
            color: dateText.isEmpty
                ? const Color(0xFF7B8798)
                : const Color(0xFF1D2939),
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5FF),
        border: Border.all(color: const Color(0xFFDCE4FF)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 38,
            width: 38,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.verified_user_outlined,
              color: Color(0xFF465BC0),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Teacher account information',
                  style: TextStyle(
                    color: Color(0xFF293B78),
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'The teacher will receive an email verification request. '
                      'Ask them to keep their login details private and change '
                      'their temporary password after the first login.',
                  style: TextStyle(
                    color: Color(0xFF66749B),
                    fontSize: 11,
                    height: 1.5,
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
      width: double.infinity,
      height: 58,
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : _addTeacher,
        icon: _isLoading
            ? const SizedBox(height: 19, width: 19,
            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
            : const Icon(Icons.person_add_alt_1_rounded, size: 20),
        label: Text(
          _isLoading ? 'Creating teacher account...' : 'Create Teacher Account',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 0.1),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF354AAB),
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF9AA6D8),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        ),
      ),
    );
  }

  Future<void> _addTeacher() async {
    // Validate form
    if (!_formKey.currentState!.validate()) return;

    // Validate subjects
    if (_selectedSubjects.isEmpty) {
      _showError("Please select at least one subject");
      return;
    }

    // Validate password match
    final String password = _passwordController.text.trim();
    final String confirmPassword = _confirmPasswordController.text.trim();

    if (password != confirmPassword) {
      _showError("Passwords do not match");
      return;
    }

    if (password.length < 6) {
      _showError("Password must be at least 6 characters");
      return;
    }

    setState(() => _isLoading = true);

    try {
      final String email = _emailController.text.trim().toLowerCase();

      // Create Firebase Auth user
      final UserCredential userCredential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final String uid = userCredential.user!.uid;

      // Send email verification
      await userCredential.user!.sendEmailVerification();

      // Prepare teacher data
      final Map<String, dynamic> teacherData = {
        'uid': uid,
        'name': _nameController.text.trim(),
        'email': email,
        'phone': _phoneController.text.trim(),
        'gender': _gender,
        'qualification': _qualificationController.text.trim(),
        'experience': _experienceController.text.trim(),
        'address': _addressController.text.trim(),
        'subjects': _selectedSubjects,
        'department': _selectedDepartment,
        'joiningDate': _joiningDate != null
            ? "${_joiningDate!.year}-${_joiningDate!.month.toString().padLeft(2, '0')}-${_joiningDate!.day.toString().padLeft(2, '0')}"
            : null,
        'assignedClasses': [], // Initially no classes assigned
        'firstLogin': true, // Force password change on first login
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Save teacher in school collection
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('teachers')
          .doc(uid)
          .set(teacherData);

      if (mounted) {
        await _showTeacherCreatedDialog(email: email, password: password);

        if (!mounted) return;
        _clearForm();
        Navigator.pop(context, true);
      }
    } on FirebaseAuthException catch (e) {
      String errorMessage = "";
      switch (e.code) {
        case 'email-already-in-use':
          errorMessage = "Email already in use. Please use a different email.";
          break;
        case 'invalid-email':
          errorMessage = "Invalid email format.";
          break;
        case 'weak-password':
          errorMessage = "Password is too weak. Use at least 6 characters.";
          break;
        default:
          errorMessage = "Error: ${e.message}";
      }
      _showError(errorMessage);
    } catch (e) {
      debugPrint('Error adding teacher: $e');
      _showError("Error: ${e.toString()}");
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _clearForm() {
    _nameController.clear();
    _emailController.clear();
    _phoneController.clear();
    _qualificationController.clear();
    _experienceController.clear();
    _addressController.clear();
    _passwordController.clear();
    _confirmPasswordController.clear();
    setState(() {
      _selectedSubjects = [];
      _gender = null;
      _selectedDepartment = null;
      _joiningDate = null;
      _showPassword = false;
      _showConfirmPassword = false;
    });
  }


  Future<void> _showTeacherCreatedDialog({
    required String email,
    required String password,
  }) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 12,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 68,
                  width: 68,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5EE),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: Color(0xFF218653),
                    size: 38,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Teacher Added Successfully',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF20242C),
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'The teacher account has been created and saved successfully.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF687180),
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F8FA),
                    border: Border.all(color: const Color(0xFFE7EAF0)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'LOGIN DETAILS',
                        style: TextStyle(
                          color: Color(0xFF8992A0),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Email address',
                        style: TextStyle(
                          color: Color(0xFF687180),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      SelectableText(
                        email,
                        style: const TextStyle(
                          color: Color(0xFF252B35),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Temporary password',
                        style: TextStyle(
                          color: Color(0xFF687180),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      SelectableText(
                        password,
                        style: const TextStyle(
                          color: Color(0xFF252B35),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Please share these login details securely. The teacher should change the password after the first login.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF8992A0),
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF218653),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Done',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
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