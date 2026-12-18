import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminCreateTimetablePage extends StatefulWidget {
  final String schoolId;

  const AdminCreateTimetablePage({super.key, required this.schoolId});

  @override
  State<AdminCreateTimetablePage> createState() =>
      _AdminCreateTimetablePageState();
}

class _AdminCreateTimetablePageState extends State<AdminCreateTimetablePage> {
  String selectedDay = "Monday";
  int selectedPeriod = 1;
  String selectedTeacherId = "";
  String selectedTeacherName = "";
  String selectedClass = "";
  String selectedSection = "";
  bool _sectionNotApplicable = false;
  String selectedSubject = "";
  bool _isLoading = false;
  final TextEditingController _customSubjectController =
  TextEditingController();

  Map<int, Map<String, String>> _periodTimings = {
    1: {'start': '09:00 AM', 'end': '10:00 AM'},
    2: {'start': '10:00 AM', 'end': '11:00 AM'},
    3: {'start': '11:00 AM', 'end': '12:00 PM'},
    4: {'start': '12:00 PM', 'end': '01:00 PM'},
    5: {'start': '01:00 PM', 'end': '02:00 PM'},
    6: {'start': '02:00 PM', 'end': '03:00 PM'},
    7: {'start': '03:00 PM', 'end': '04:00 PM'},
    8: {'start': '04:00 PM', 'end': '05:00 PM'},
  };

  final List<String> defaultSubjects = [
    "Mathematics",
    "Physics",
    "Chemistry",
    "Biology",
    "English",
    "Tamil",
    "Social Science",
    "Computer Science",
    "Physical Education",
    "Art",
    "Music",
    "Hindi",
  ];

  List<String> _customSubjects = [];

  List<String> get allSubjects => [...defaultSubjects, ..._customSubjects];

  final List<String> classes = [
    "LKG",
    "UKG",
    "CLASS 1",
    "CLASS 2",
    "CLASS 3",
    "CLASS 4",
    "CLASS 5",
    "CLASS 6",
    "CLASS 7",
    "CLASS 8",
    "CLASS 9",
    "CLASS 10",
    "CLASS 11",
    "CLASS 12",
  ];
  final List<String> sections = ["A", "B", "C", "D"];
  final List<String> days = [
    "Monday",
    "Tuesday",
    "Wednesday",
    "Thursday",
    "Friday",
    "Saturday",
  ];
  final List<int> periods = List.generate(8, (i) => i + 1);

  @override
  void initState() {
    super.initState();
    _loadCustomSubjects();
    _loadPeriodTimings();
  }

  @override
  void dispose() {
    _customSubjectController.dispose();
    super.dispose();
  }

  Future<void> _loadCustomSubjects() async {
    try {
      final doc =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('settings')
          .doc('subjects')
          .get();

      if (doc.exists && doc.data()?['customSubjects'] != null) {
        if (mounted) {
          setState(() {
            _customSubjects = List<String>.from(doc.data()!['customSubjects']);
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading custom subjects: $e');
    }
  }

  Future<void> _loadPeriodTimings() async {
    try {
      final doc =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('settings')
          .doc('period_timings')
          .get();

      if (doc.exists && doc.data()?['timings'] != null) {
        final data = doc.data()!['timings'] as Map<String, dynamic>;
        for (var entry in data.entries) {
          final period = int.parse(entry.key);
          final timings = entry.value as Map<String, dynamic>;
          if (mounted) {
            setState(() {
              _periodTimings[period] = {
                'start': timings['start'] ?? _periodTimings[period]!['start']!,
                'end': timings['end'] ?? _periodTimings[period]!['end']!,
              };
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading period timings: $e');
    }
  }

  Future<void> _savePeriodTimings() async {
    final timingsMap = <String, Map<String, String>>{};
    for (var entry in _periodTimings.entries) {
      timingsMap[entry.key.toString()] = {
        'start': entry.value['start']!,
        'end': entry.value['end']!,
      };
    }

    await FirebaseFirestore.instance
        .collection('schools')
        .doc(widget.schoolId)
        .collection('settings')
        .doc('period_timings')
        .set({
      'timings': timingsMap,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  void _showPeriodTimingDialog() {
    final currentTimings = _periodTimings[selectedPeriod]!;
    TimeOfDay tempStart = _parseTimeOfDay(currentTimings['start']!);
    TimeOfDay tempEnd = _parseTimeOfDay(currentTimings['end']!);

    showDialog(
      context: context,
      builder:
          (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text("Period $selectedPeriod Timings"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "Set custom start and end time for this period",
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(
                    Icons.play_arrow,
                    color: Colors.green,
                  ),
                  title: const Text("Start Time"),
                  subtitle: Text(_formatTimeOfDay(tempStart)),
                  trailing: const Icon(Icons.access_time),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: tempStart,
                    );
                    if (picked != null) {
                      setDialogState(() {
                        tempStart = picked;
                      });
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.stop, color: Colors.red),
                  title: const Text("End Time"),
                  subtitle: Text(_formatTimeOfDay(tempEnd)),
                  trailing: const Icon(Icons.access_time),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: tempEnd,
                    );
                    if (picked != null) {
                      setDialogState(() {
                        tempEnd = picked;
                      });
                    }
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _periodTimings[selectedPeriod] = {
                      'start': _formatTimeOfDay(tempStart),
                      'end': _formatTimeOfDay(tempEnd),
                    };
                  });
                  _savePeriodTimings();
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        "Period $selectedPeriod timing updated!",
                      ),
                      backgroundColor: Colors.green,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.cyan,
                  foregroundColor: Colors.white,
                ),
                child: const Text("Save"),
              ),
            ],
          );
        },
      ),
    );
  }

  String _formatTimeOfDay(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? "AM" : "PM";
    return "$hour:$minute $period";
  }

  TimeOfDay _parseTimeOfDay(String timeStr) {
    try {
      final parts = timeStr.split(' ');
      final timeParts = parts[0].split(':');
      int hour = int.parse(timeParts[0]);
      final minute = int.parse(timeParts[1]);
      final isPM = parts[1] == 'PM';

      if (isPM && hour != 12) hour += 12;
      if (!isPM && hour == 12) hour = 0;

      return TimeOfDay(hour: hour, minute: minute);
    } catch (e) {
      return const TimeOfDay(hour: 9, minute: 0);
    }
  }

  Future<void> _saveCustomSubject(String subject) async {
    if (subject.trim().isEmpty) return;
    if (_customSubjects.contains(subject.trim())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Subject already exists!"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _customSubjects.add(subject.trim());
      _customSubjectController.clear();
    });

    try {
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('settings')
          .doc('subjects')
          .set({
        'customSubjects': _customSubjects,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Custom subject added successfully!"),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error saving subject: $e"),
          backgroundColor: Colors.red,
        ),
      );
      setState(() => _customSubjects.remove(subject.trim()));
    }
  }

  void _showAddSubjectDialog() {
    _customSubjectController.clear();
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text("Add Custom Subject"),
        content: TextField(
          controller: _customSubjectController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: "e.g., Economics, Psychology, etc.",
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.book),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () {
              if (_customSubjectController.text.isNotEmpty) {
                _saveCustomSubject(_customSubjectController.text);
                Navigator.pop(context);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.cyan,
              foregroundColor: Colors.white,
            ),
            child: const Text("Add"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        foregroundColor: const Color(0xFF17233D),
        titleSpacing: 20,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Timetable Management',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 2),
            Text(
              'Create and manage class schedules',
              style: TextStyle(fontSize: 11, color: Color(0xFF7B879B), fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              tooltip: 'Refresh',
              onPressed: () {
                setState(() {});
                _loadCustomSubjects();
                _loadPeriodTimings();
              },
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFFF0F4FA),
                foregroundColor: const Color(0xFF315B9B),
              ),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: const Color(0xFFE8EDF5)),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF142D5E), Color(0xFF2866B8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1C4F91).withValues(alpha: 0.16),
                        blurRadius: 22,
                        offset: const Offset(0, 9),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: const Text(
                                'ACADEMIC PLANNING',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(height: 13),
                            const Text(
                              'Build a smarter school day',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Assign subjects, teachers and periods with ease.',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.82),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                        ),
                        child: const Icon(Icons.calendar_month_rounded, color: Colors.white, size: 30),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                _buildFormCard(),
                const SizedBox(height: 20),
                _buildExistingEntriesCard(),
                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _professionalInputDecoration(
      String label,
      IconData icon, {
        Widget? suffixIcon,
        bool enabled = true,
      }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 19, color: const Color(0xFF5276A8)),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: enabled ? const Color(0xFFF9FBFE) : const Color(0xFFF0F2F5),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Color(0xFFE1E8F1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Color(0xFFE1E8F1)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Color(0xFF3478C8), width: 1.5),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Color(0xFFE5E9EF)),
      ),
    );
  }

  Widget _formSectionHeading(String title, String subtitle, IconData icon) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFFEAF2FC),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: const Color(0xFF2866B8), size: 19),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF1B2942))),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(fontSize: 11, color: Color(0xFF7C899D))),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFormCard() {
    final currentTimings = _periodTimings[selectedPeriod]!;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7ECF4)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1D3557).withValues(alpha: 0.045),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _formSectionHeading(
            'Create timetable entry',
            'Complete the details below to schedule a class.',
            Icons.edit_calendar_rounded,
          ),
          const SizedBox(height: 22),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 650;
              final fieldWidth = wide ? (constraints.maxWidth - 14) / 2 : constraints.maxWidth;
              return Wrap(
                spacing: 14,
                runSpacing: 16,
                children: [
                  SizedBox(
                    width: fieldWidth,
                    child: DropdownButtonFormField<String>(
                      value: selectedDay,
                      isExpanded: true,
                      decoration: _professionalInputDecoration('Select day', Icons.calendar_today_rounded),
                      items: days.map((day) => DropdownMenuItem(value: day, child: Text(day))).toList(),
                      onChanged: (v) => setState(() => selectedDay = v ?? selectedDay),
                    ),
                  ),
                  SizedBox(
                    width: fieldWidth,
                    child: DropdownButtonFormField<int>(
                      value: selectedPeriod,
                      isExpanded: true,
                      decoration: _professionalInputDecoration('Select period', Icons.timelapse_rounded),
                      items: periods.map((period) => DropdownMenuItem(value: period, child: Text('Period $period'))).toList(),
                      onChanged: (v) => setState(() => selectedPeriod = v ?? selectedPeriod),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F6FD),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFDCE9F8)),
            ),
            child: Row(
              children: [
                const Icon(Icons.schedule_rounded, color: Color(0xFF2866B8), size: 21),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('PERIOD TIMING', style: TextStyle(fontSize: 9, letterSpacing: 1, fontWeight: FontWeight.w800, color: Color(0xFF6682A7))),
                      const SizedBox(height: 4),
                      Text(
                        '${currentTimings['start']}  –  ${currentTimings['end']}',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF1D477C)),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: _showPeriodTimingDialog,
                  icon: const Icon(Icons.edit_rounded, size: 15),
                  label: const Text('Edit'),
                  style: TextButton.styleFrom(foregroundColor: const Color(0xFF2866B8)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _formSectionHeading('Class details', 'Choose the class, section and subject.', Icons.menu_book_rounded),
          const SizedBox(height: 15),
          DropdownButtonFormField<String>(
            value: selectedSubject.isEmpty ? null : selectedSubject,
            isExpanded: true,
            decoration: _professionalInputDecoration(
              'Select subject',
              Icons.auto_stories_rounded,
              suffixIcon: IconButton(
                tooltip: 'Add custom subject',
                icon: const Icon(Icons.add_circle_rounded, color: Color(0xFF2866B8)),
                onPressed: _showAddSubjectDialog,
              ),
            ),
            items: allSubjects.map((subject) => DropdownMenuItem(value: subject, child: Text(subject))).toList(),
            onChanged: (value) => setState(() => selectedSubject = value ?? ''),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: selectedClass.isEmpty ? null : selectedClass,
            isExpanded: true,
            decoration: _professionalInputDecoration('Select class', Icons.class_rounded),
            items: classes.map((c) {
              final label = c.toUpperCase().startsWith('CLASS ') ? c : (c == 'LKG' || c == 'UKG' ? c : 'Class $c');
              return DropdownMenuItem(value: c, child: Text(label));
            }).toList(),
            onChanged: (value) {
              setState(() {
                selectedClass = value ?? '';
                selectedSection = _sectionNotApplicable ? 'NA' : '';
              });
            },
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFBFD),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0xFFE8EDF4)),
            ),
            child: CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('Section not applicable (NA)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF263650))),
              subtitle: const Text('Enable when this class does not use sections.', style: TextStyle(fontSize: 11, color: Color(0xFF8290A3))),
              value: _sectionNotApplicable,
              activeColor: const Color(0xFF2866B8),
              onChanged: (checked) {
                setState(() {
                  _sectionNotApplicable = checked ?? false;
                  selectedSection = _sectionNotApplicable ? 'NA' : '';
                });
              },
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: selectedSection.isEmpty ? null : selectedSection,
            isExpanded: true,
            decoration: _professionalInputDecoration(
              'Select section',
              Icons.groups_rounded,
              enabled: !_sectionNotApplicable,
            ),
            items: _sectionNotApplicable
                ? const [DropdownMenuItem<String>(value: 'NA', child: Text('Not Applicable (NA)'))]
                : sections.map((s) => DropdownMenuItem<String>(value: s, child: Text('Section $s'))).toList(),
            onChanged: _sectionNotApplicable ? null : (value) => setState(() => selectedSection = value ?? ''),
          ),
          const SizedBox(height: 20),
          _formSectionHeading('Teacher assignment', 'Select the teacher responsible for this period.', Icons.badge_rounded),
          const SizedBox(height: 15),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('schools').doc(widget.schoolId).collection('teachers').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: const Color(0xFFFFF3F1), borderRadius: BorderRadius.circular(12)),
                  child: const Text('Unable to load teachers. Please check your connection and try again.', style: TextStyle(color: Color(0xFFB54735), fontSize: 12)),
                );
              }
              if (!snapshot.hasData) {
                return const LinearProgressIndicator(minHeight: 2);
              }
              final teachers = snapshot.data!.docs;
              final teacherExists = teachers.any((doc) => doc.id == selectedTeacherId);
              return DropdownButtonFormField<String>(
                value: teacherExists ? selectedTeacherId : null,
                isExpanded: true,
                decoration: _professionalInputDecoration('Select teacher', Icons.person_outline_rounded),
                items: teachers.map((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  return DropdownMenuItem<String>(
                    value: doc.id,
                    child: Text(data['name']?.toString() ?? 'Unknown Teacher', overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value == null) return;
                  final doc = teachers.firstWhere((e) => e.id == value);
                  final data = doc.data() as Map<String, dynamic>;
                  setState(() {
                    selectedTeacherId = value;
                    selectedTeacherName = data['name']?.toString() ?? '';
                  });
                },
              );
            },
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _saveTimetable,
              icon: const Icon(Icons.save_rounded, size: 19),
              label: const Text('Save timetable entry', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF245DAA),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExistingEntriesCard() {
    if (selectedClass.isEmpty || selectedSection.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE7ECF4)),
        ),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: const Color(0xFFF0F5FC), borderRadius: BorderRadius.circular(15)),
              child: const Icon(Icons.view_list_rounded, color: Color(0xFF5276A8), size: 25),
            ),
            const SizedBox(height: 12),
            const Text('Existing timetable entries', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF1B2942))),
            const SizedBox(height: 5),
            const Text(
              'Select a class and section above to view its scheduled periods.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Color(0xFF7C899D)),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE7ECF4)),
        boxShadow: [
          BoxShadow(color: const Color(0xFF1D3557).withValues(alpha: 0.04), blurRadius: 16, offset: const Offset(0, 5)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: const Color(0xFFEAF2FC), borderRadius: BorderRadius.circular(11)),
                child: const Icon(Icons.view_agenda_rounded, color: Color(0xFF2866B8), size: 19),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Existing timetable entries', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF1B2942))),
                    SizedBox(height: 2),
                    Text('Review the periods already assigned to this class.', style: TextStyle(fontSize: 11, color: Color(0xFF7C899D))),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: const Color(0xFFF0F5FC), borderRadius: BorderRadius.circular(20)),
                child: Text(
                  '$selectedClass • ${selectedSection == 'NA' ? 'No section' : 'Section $selectedSection'}',
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF315B9B)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('schools')
                .doc(widget.schoolId)
                .collection('timetable')
                .where('class', isEqualTo: selectedClass)
                .where('section', isEqualTo: selectedSection)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: Text('Unable to load timetable entries.', style: TextStyle(color: Color(0xFFB54735)))),
                );
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final entries = snapshot.data!.docs.toList();
              entries.sort((a, b) {
                final aData = a.data() as Map<String, dynamic>;
                final bData = b.data() as Map<String, dynamic>;
                final dayOrder = days.indexOf(aData['day']?.toString() ?? '');
                final otherDayOrder = days.indexOf(bData['day']?.toString() ?? '');
                final dayCompare = dayOrder.compareTo(otherDayOrder);
                if (dayCompare != 0) return dayCompare;
                return ((aData['period'] as num?)?.toInt() ?? 0)
                    .compareTo((bData['period'] as num?)?.toInt() ?? 0);
              });

              if (entries.isEmpty) {
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: const Color(0xFFF8FAFD), borderRadius: BorderRadius.circular(14)),
                  child: const Column(
                    children: [
                      Icon(Icons.event_busy_rounded, size: 30, color: Color(0xFF9AA8BA)),
                      SizedBox(height: 8),
                      Text('No timetable entries yet', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF526176))),
                      SizedBox(height: 3),
                      Text('Newly created periods will appear here.', style: TextStyle(fontSize: 11, color: Color(0xFF8A96A8))),
                    ],
                  ),
                );
              }

              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: entries.length,
                separatorBuilder: (_, __) => const SizedBox(height: 9),
                itemBuilder: (context, index) {
                  final doc = entries[index];
                  final data = doc.data() as Map<String, dynamic>;
                  final day = data['day']?.toString() ?? 'Day';
                  final period = data['period']?.toString() ?? '-';
                  final timing = '${data['startTime'] ?? ''} – ${data['endTime'] ?? ''}';
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFBFD),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFEBEFF5)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _getDayColor(day).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(period, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _getDayColor(day))),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('$day  •  Period $period', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF263650))),
                              const SizedBox(height: 3),
                              Text(data['subject']?.toString() ?? 'Subject not set', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF526176))),
                              const SizedBox(height: 3),
                              Text('${data['teacherName'] ?? 'Teacher not assigned'}  ·  $timing', style: const TextStyle(fontSize: 10, color: Color(0xFF8793A5)), maxLines: 2, overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete timetable entry',
                          onPressed: () async {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (dialogContext) => AlertDialog(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                                title: const Text('Delete timetable entry?'),
                                content: const Text('This entry will be removed from the class timetable.'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
                                  FilledButton(
                                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB42318)),
                                    onPressed: () => Navigator.pop(dialogContext, true),
                                    child: const Text('Delete'),
                                  ),
                                ],
                              ),
                            );
                            if (confirm == true) {
                              await _deleteEntry(doc.id);
                            }
                          },
                          icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFB54735), size: 21),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _saveTimetable() async {
    if (selectedDay.isEmpty ||
        selectedClass.isEmpty ||
        selectedSection.isEmpty ||
        selectedSubject.isEmpty ||
        selectedTeacherId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please fill all fields"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final timings = _periodTimings[selectedPeriod]!;

      final existingQuery =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('timetable')
          .where('day', isEqualTo: selectedDay)
          .where('period', isEqualTo: selectedPeriod)
          .where('class', isEqualTo: selectedClass)
          .where('section', isEqualTo: selectedSection)
          .get();

      if (existingQuery.docs.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Entry already exists for Period $selectedPeriod on $selectedDay",
            ),
            backgroundColor: Colors.red,
          ),
        );
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('timetable')
          .add({
        "day": selectedDay,
        "period": selectedPeriod,
        "startTime": timings['start'],
        "endTime": timings['end'],
        "class": selectedClass,
        "section": selectedSection,
        "subject": selectedSubject,
        "isCustomSubject": _customSubjects.contains(selectedSubject),
        "teacherId": selectedTeacherId,
        "teacherName": selectedTeacherName,
        "createdAt": FieldValue.serverTimestamp(),
      });

      final teacherDocRef = FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('teacher_timetable')
          .doc(selectedTeacherId);

      await teacherDocRef.set({
        'teacherId': selectedTeacherId,
        'teacherName': selectedTeacherName,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await teacherDocRef
          .collection('entries')
          .doc(
        "${selectedDay}_${selectedPeriod}_${selectedClass}_${selectedSection}",
      )
          .set({
        "day": selectedDay,
        "period": selectedPeriod,
        "startTime": timings['start'],
        "endTime": timings['end'],
        "class": selectedClass,
        "section": selectedSection,
        "subject": selectedSubject,
        "isCustomSubject": _customSubjects.contains(selectedSubject),
        "createdAt": FieldValue.serverTimestamp(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Timetable entry saved successfully!"),
          backgroundColor: Colors.green,
        ),
      );
      setState(() {
        selectedSubject = "";
        selectedTeacherId = "";
        selectedTeacherName = "";
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteEntry(String docId) async {
    await FirebaseFirestore.instance
        .collection('schools')
        .doc(widget.schoolId)
        .collection('timetable')
        .doc(docId)
        .delete();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Entry deleted"),
        backgroundColor: Colors.green,
      ),
    );
  }

  Color _getDayColor(String day) {
    switch (day) {
      case "Monday":
        return Colors.blue;
      case "Tuesday":
        return Colors.green;
      case "Wednesday":
        return Colors.orange;
      case "Thursday":
        return Colors.purple;
      case "Friday":
        return Colors.red;
      case "Saturday":
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }
}
