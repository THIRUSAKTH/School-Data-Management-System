import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:schoolprojectjan/screens/teacher/teacher_add_student_page.dart';
import 'mark_attendance_page.dart';

class SelectClassAttendancePage extends StatefulWidget {
  final String schoolId;
  final VoidCallback? onBackToDashboard;

  const SelectClassAttendancePage({
    super.key,
    required this.schoolId,
    this.onBackToDashboard,
  });

  @override
  State<SelectClassAttendancePage> createState() =>
      _SelectClassAttendancePageState();
}

class _SelectClassAttendancePageState extends State<SelectClassAttendancePage> {
  final classController = TextEditingController();
  final sectionController = TextEditingController();

  List<String> _availableClasses = [];
  List<String> _availableSections = [];
  bool _isLoadingClasses = true;

  String? _selectedClass;
  String? _selectedSection;

  @override
  void initState() {
    super.initState();
    _loadAvailableClasses();
  }

  @override
  void dispose() {
    classController.dispose();
    sectionController.dispose();
    super.dispose();
  }

  Future<void> _loadAvailableClasses() async {
    setState(() => _isLoadingClasses = true);

    try {
      final studentsSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .get();

      final Set<String> classesSet = {};
      final Map<String, Set<String>> classSectionsMap = {};

      for (var doc in studentsSnapshot.docs) {
        final data = doc.data();
        final className = data['class'] as String?;
        final section = data['section'] as String?;

        if (className != null && className.isNotEmpty) {
          classesSet.add(className);

          if (section != null && section.isNotEmpty) {
            if (!classSectionsMap.containsKey(className)) {
              classSectionsMap[className] = {};
            }
            classSectionsMap[className]!.add(section);
          }
        }
      }

      setState(() {
        _availableClasses = classesSet.toList()..sort();
        _isLoadingClasses = false;
      });
    } catch (e) {
      debugPrint('Error loading classes: $e');
      setState(() => _isLoadingClasses = false);
    }
  }

  Future<void> _loadSectionsForClass(String className) async {
    setState(() {
      _availableSections = [];
      _selectedSection = null;
      sectionController.clear();
    });

    try {
      final studentsSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .where('class', isEqualTo: className)
          .get();

      final Set<String> sectionsSet = {};

      for (var doc in studentsSnapshot.docs) {
        final data = doc.data();
        final section = data['section'] as String?;
        if (section != null && section.isNotEmpty) {
          sectionsSet.add(section);
        }
      }

      setState(() {
        _availableSections = sectionsSet.toList()..sort();
      });
    } catch (e) {
      debugPrint('Error loading sections: $e');
    }
  }

  void _handleBackToDashboard() {
    final callback = widget.onBackToDashboard;
    if (callback != null) {
      callback();
      return;
    }

    // Safe fallback: pop this page only when it was pushed onto a route.
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FC),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Back to teacher dashboard',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _handleBackToDashboard,
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Mark Attendance', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text('Class selection', style: TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w400)),
          ],
        ),
        backgroundColor: const Color(0xFF252B63),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeaderCard(),
                  const SizedBox(height: 22),
                  _buildClassSelector(),
                  const SizedBox(height: 14),
                  _buildSectionSelector(),
                  const SizedBox(height: 22),
                  _buildSubmitButton(),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final className = classController.text.trim();
                        final section = sectionController.text.trim().toUpperCase();
                        if (className.isEmpty || section.isEmpty) {
                          _showErrorSnackBar('Please select class and section first');
                          return;
                        }
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TeacherAddStudentPage(
                              className: className,
                              section: section,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
                      label: const Text('Add New Student to this Class', style: TextStyle(fontWeight: FontWeight.w700)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF5146B8),
                        side: const BorderSide(color: Color(0xFFD5D2F2)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                        backgroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  _buildRecentAttendanceCard(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF343A86), Color(0xFF6258C9), Color(0xFF8A7DEB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(color: const Color(0xFF5146B8).withValues(alpha: 0.20), blurRadius: 22, offset: const Offset(0, 10)),
        ],
      ),
      child: Stack(
        children: [
          Positioned(right: -18, top: -24, child: Icon(Icons.fact_check_rounded, size: 132, color: Colors.white.withValues(alpha: 0.08))),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(15)),
                child: const Icon(Icons.fact_check_rounded, size: 27, color: Colors.white),
              ),
              const SizedBox(height: 18),
              const Text('Take attendance with ease', style: TextStyle(color: Colors.white, fontSize: 22, height: 1.2, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text("Choose your class and section to view the student list and record today's attendance.", style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 13, height: 1.5)),
              const SizedBox(height: 18),
              Row(
                children: [
                  _buildStepPill('01', 'Class'),
                  const Padding(padding: EdgeInsets.symmetric(horizontal: 9), child: Icon(Icons.chevron_right_rounded, color: Colors.white70, size: 18)),
                  _buildStepPill('02', 'Section'),
                  const Padding(padding: EdgeInsets.symmetric(horizontal: 9), child: Icon(Icons.chevron_right_rounded, color: Colors.white70, size: 18)),
                  _buildStepPill('03', 'Students'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepPill(String number, String label) {
    return Expanded(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(radius: 12, backgroundColor: Colors.white, child: Text(number, style: const TextStyle(color: Color(0xFF5146B8), fontSize: 9, fontWeight: FontWeight.w800))),
          const SizedBox(width: 5),
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }

  Widget _buildClassSelector() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(Icons.school_rounded, 'Select class', 'Choose the class you are taking attendance for'),
          const SizedBox(height: 17),
          if (_isLoadingClasses)
            const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator(color: Color(0xFF5146B8))))
          else if (_availableClasses.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: const Color(0xFFFFF7E8), borderRadius: BorderRadius.circular(14)),
              child: const Column(children: [Icon(Icons.info_outline_rounded, color: Color(0xFFB7791F), size: 26), SizedBox(height: 8), Text('No classes found', style: TextStyle(fontWeight: FontWeight.w700)), SizedBox(height: 3), Text('Add students to your school to see available classes.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54, fontSize: 12))]),
            )
          else
            DropdownButtonFormField<String>(
              value: _selectedClass,
              isExpanded: true,
              hint: const Text('Select a class'),
              decoration: _selectorDecoration('Class', Icons.menu_book_rounded),
              items: _availableClasses.map((className) => DropdownMenuItem(value: className, child: Text(className))).toList(),
              onChanged: (value) {
                setState(() {
                  _selectedClass = value;
                  classController.text = value ?? '';
                  if (value != null) _loadSectionsForClass(value);
                });
              },
            ),
        ],
      ),
    );
  }

  Widget _buildSectionSelector() {
    final canChooseSection = _selectedClass != null && _availableSections.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(Icons.groups_rounded, 'Select section', 'Choose or enter the section for this class'),
          const SizedBox(height: 17),
          if (canChooseSection)
            DropdownButtonFormField<String>(
              value: _selectedSection,
              isExpanded: true,
              hint: const Text('Select a section'),
              decoration: _selectorDecoration('Section', Icons.group_outlined),
              items: _availableSections.map((section) => DropdownMenuItem(value: section, child: Text('Section $section'))).toList(),
              onChanged: (value) => setState(() {
                _selectedSection = value;
                sectionController.text = value ?? '';
              }),
            )
          else
            TextFormField(
              controller: sectionController,
              textCapitalization: TextCapitalization.characters,
              decoration: _selectorDecoration('Section', Icons.group_outlined).copyWith(hintText: _selectedClass == null ? 'Select a class first' : 'e.g. A, B or C'),
              onChanged: (_) => setState(() => _selectedSection = null),
            ),
          if (_selectedClass == null) ...[
            const SizedBox(height: 9),
            const Text('Select a class first to load its available sections.', style: TextStyle(fontSize: 11, color: Colors.black45)),
          ],
        ],
      ),
    );
  }

  Widget _sectionHeading(IconData icon, String title, String subtitle) {
    return Row(
      children: [
        Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFFEFEEFC), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: const Color(0xFF5146B8), size: 21)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF252746))), const SizedBox(height: 3), Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.black54))])),
      ],
    );
  }

  InputDecoration _selectorDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: const Color(0xFF7772B5), size: 20),
      filled: true,
      fillColor: const Color(0xFFF8F8FD),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE5E4F2))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE5E4F2))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF6258C9), width: 1.5)),
    );
  }

  Widget _buildRecentAttendanceCard() {
    return FutureBuilder<QuerySnapshot>(
      future:
      FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('attendance_summary')
          .orderBy('date', descending: true)
          .limit(5)
          .get(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const SizedBox.shrink();
        }

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: _cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.history_rounded, color: Color(0xFF5146B8)),
                  SizedBox(width: 8),
                  Text(
                    "Recent attendance",
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...snapshot.data!.docs.take(3).map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final dateStr = data['date'] ?? '';
                final className = data['className'] ?? '';
                final section = data['section'] ?? '';
                final present = data['present'] ?? 0;
                final total = data['totalStudents'] ?? 0;
                final rate = total > 0 ? (present / total) * 100 : 0;

                // FIXED: Safely parse date
                String formattedDate = '';
                if (dateStr.isNotEmpty) {
                  try {
                    final date = DateFormat('yyyy-MM-dd').parse(dateStr);
                    formattedDate = DateFormat('dd MMM yyyy').format(date);
                  } catch (e) {
                    formattedDate = dateStr;
                  }
                }

                return Container(
                    margin: const EdgeInsets.only(bottom: 7),
                    decoration: BoxDecoration(color: const Color(0xFFF8F8FD), borderRadius: BorderRadius.circular(13)),
                    child: ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFEAE8FA),
                        child: Text(
                          present.toString(),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                      ),
                      title: Text("$className - $section"),
                      subtitle: Text(formattedDate),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(color: (rate >= 75 ? const Color(0xFFE4F4EA) : const Color(0xFFFFF1DD)), borderRadius: BorderRadius.circular(20)),
                        child: Text("${rate.toStringAsFixed(0)}%", style: TextStyle(fontWeight: FontWeight.w800, color: rate >= 75 ? const Color(0xFF5146B8) : const Color(0xFFB7791F))),
                      ),
                    ));
              }).toList(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton.icon(
        onPressed: _isLoadingClasses ? null : _validateAndNavigate,
        icon: const Icon(Icons.arrow_forward_rounded, size: 20),
        label: const Text('Load students & mark attendance', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF5146B8),
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFFB9B5E3),
          elevation: 3,
          shadowColor: const Color(0xFF5146B8).withValues(alpha: 0.25),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        ),
      ),
    );
  }

  Future<void> _validateAndNavigate() async {
    String className = classController.text.trim();
    String section = sectionController.text.trim().toUpperCase();

    if (className.isEmpty) {
      _showErrorSnackBar("Please select a class");
      return;
    }

    if (section.isEmpty) {
      _showErrorSnackBar("Please enter or select a section");
      return;
    }

    setState(() => _isLoadingClasses = true);

    try {
      final studentsSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .where('class', isEqualTo: className)
          .where('section', isEqualTo: section)
          .limit(1)
          .get();

      if (studentsSnapshot.docs.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "No students found in $className - $section",
                style: const TextStyle(color: Colors.white),
              ),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 3),
            ),
          );
        }
        setState(() => _isLoadingClasses = false);
        return;
      }

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder:
                (_) => MarkAttendancePage(
              schoolId: widget.schoolId,
              className: className,
              section: section,
              onBackToDashboard: widget.onBackToDashboard,
            ),
          ),
        );
      }
    } catch (e) {
      _showErrorSnackBar("Error: $e");
    } finally {
      if (mounted) setState(() => _isLoadingClasses = false);
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE7EEE9)),
      boxShadow: [
        BoxShadow(color: const Color(0xFF34305F).withValues(alpha: 0.045), blurRadius: 18, offset: const Offset(0, 6)),
      ],
    );
  }
}
