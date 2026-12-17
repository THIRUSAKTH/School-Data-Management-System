import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:schoolprojectjan/app_config.dart';

class TeacherViewTimetable extends StatefulWidget {
  final VoidCallback onBackToDashboard;

  const TeacherViewTimetable({super.key, required this.onBackToDashboard});

  @override
  State<TeacherViewTimetable> createState() => _TeacherViewTimetableState();
}

class _TeacherViewTimetableState extends State<TeacherViewTimetable> {
  static const Color _orange = Color(0xFFEF7D22);
  static const Color _background = Color(0xFFF4F6FA);

  static const List<String> _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  String _selectedDay = _currentDay();
  String? _teacherId;
  String? _teacherName;
  String? _errorMessage;
  bool _isLoading = true;

  Map<String, List<Map<String, dynamic>>> _timetable = {};
  Map<int, Map<String, String>> _periodTimings = {};

  static String _currentDay() {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return days[DateTime.now().weekday - 1];
  }

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    await Future.wait([_loadPeriodTimings(), _loadTeacherData()]);
  }

  Future<void> _loadPeriodTimings() async {
    try {
      final doc =
          await FirebaseFirestore.instance
              .collection('schools')
              .doc(AppConfig.schoolId)
              .collection('settings')
              .doc('timetable_settings')
              .get();

      if (!mounted || !doc.exists) return;
      final raw = doc.data()?['periodTimings'];
      if (raw is! Map) return;

      final result = <int, Map<String, String>>{};
      for (final entry in raw.entries) {
        final period = int.tryParse(entry.key.toString());
        final value = entry.value;
        if (period == null || value is! Map) continue;
        result[period] = {
          'start': value['start']?.toString() ?? 'N/A',
          'end': value['end']?.toString() ?? 'N/A',
        };
      }
      if (mounted) setState(() => _periodTimings = result);
    } catch (e) {
      debugPrint('Period timings load error: $e');
    }
  }

  Future<void> _loadTeacherData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMessage = 'Please sign in to view your timetable.';
          });
        }
        return;
      }

      final result =
          await FirebaseFirestore.instance
              .collection('schools')
              .doc(AppConfig.schoolId)
              .collection('teachers')
              .where('uid', isEqualTo: user.uid)
              .limit(1)
              .get();

      if (!mounted) return;
      if (result.docs.isEmpty) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Teacher profile not found. Please contact admin.';
        });
        return;
      }

      setState(() {
        _teacherId = result.docs.first.id;
        _teacherName =
            result.docs.first.data()['name']?.toString() ?? 'Teacher';
      });
      await _loadTimetable();
    } catch (e) {
      debugPrint('Teacher data load error: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Unable to load teacher information.';
        });
      }
    }
  }

  Future<void> _loadTimetable() async {
    final teacherId = _teacherId;
    if (teacherId == null) return;

    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final snapshot =
          await FirebaseFirestore.instance
              .collection('schools')
              .doc(AppConfig.schoolId)
              .collection('teacher_timetable')
              .doc(teacherId)
              .collection('entries')
              .get();

      if (!mounted) return;
      final result = <String, List<Map<String, dynamic>>>{};

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final day = data['day']?.toString();
        final rawPeriod = data['period'];
        final period =
            rawPeriod is num
                ? rawPeriod.toInt()
                : int.tryParse(rawPeriod?.toString() ?? '');

        if (day == null || day.isEmpty || period == null) continue;

        result.putIfAbsent(day, () => []);
        result[day]!.add({
          'period': period,
          'class': data['class']?.toString() ?? '',
          'section': data['section']?.toString() ?? '',
          'subject': data['subject']?.toString() ?? 'Subject',
          'startTime': data['startTime']?.toString(),
          'endTime': data['endTime']?.toString(),
        });
      }

      for (final list in result.values) {
        list.sort((a, b) => (a['period'] as int).compareTo(b['period'] as int));
      }

      setState(() {
        _timetable = result;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Timetable load error: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Unable to load timetable. Please try again.';
        });
      }
    }
  }

  Future<void> _refresh() async {
    await _loadTimetable();
    await _loadPeriodTimings();
  }

  void _backToDashboard() {
    // The parent TeacherHome owns the dashboard tabs.
    // Switch to its dashboard tab instead of popping/exiting the app.
    widget.onBackToDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final entries = _timetable[_selectedDay] ?? [];

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF253047),
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back to Dashboard',
          onPressed: _backToDashboard,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'My Timetable',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              _teacherName ?? 'Teacher Schedule',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _isLoading ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator(color: _orange))
              : _errorMessage != null
              ? _errorState()
              : Column(
                children: [
                  _header(entries.length),
                  _daySelector(),
                  Expanded(child: _content(entries)),
                ],
              ),
    );
  }

  Widget _header(int count) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF29A43), Color(0xFFEF6C35)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _orange.withOpacity(0.18),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'WEEKLY SCHEDULE',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  _selectedDay,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Your teaching schedule',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.menu_book_rounded,
                  color: Colors.white,
                  size: 24,
                ),
                const SizedBox(height: 4),
                Text(
                  '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Text(
                  'Periods',
                  style: TextStyle(color: Colors.white70, fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _daySelector() {
    return SizedBox(
      height: 62,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        scrollDirection: Axis.horizontal,
        itemCount: _days.length,
        separatorBuilder: (_, __) => const SizedBox(width: 9),
        itemBuilder: (context, index) {
          final day = _days[index];
          final selected = day == _selectedDay;
          final hasClasses = (_timetable[day] ?? []).isNotEmpty;

          return InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: () => setState(() => _selectedDay = day),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: selected ? _orange : Colors.white,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: selected ? _orange : const Color(0xFFE5E9F0),
                ),
              ),
              child: Row(
                children: [
                  if (hasClasses) ...[
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: selected ? Colors.white : Colors.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                  ],
                  Text(
                    day.substring(0, 3),
                    style: TextStyle(
                      color: selected ? Colors.white : const Color(0xFF374151),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _content(List<Map<String, dynamic>> entries) {
    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.calendar_month_rounded,
                size: 52,
                color: _orange.withOpacity(0.7),
              ),
              const SizedBox(height: 14),
              const Text(
                'No Classes Scheduled',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 7),
              Text(
                'There are no classes scheduled for $_selectedDay.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: entries.length,
      separatorBuilder: (_, __) => const SizedBox(height: 11),
      itemBuilder: (context, index) => _periodCard(entries[index]),
    );
  }

  Widget _periodCard(Map<String, dynamic> entry) {
    final period = entry['period'] as int;
    final start =
        entry['startTime'] ?? _periodTimings[period]?['start'] ?? 'N/A';
    final end = entry['endTime'] ?? _periodTimings[period]?['end'] ?? 'N/A';
    final subject = entry['subject']?.toString() ?? 'Subject';
    final className = entry['class']?.toString() ?? '';
    final section = entry['section']?.toString() ?? '';

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE9EDF3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _orange.withOpacity(0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              '$period',
              style: const TextStyle(
                color: _orange,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subject,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF263238),
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    const Icon(
                      Icons.access_time_rounded,
                      size: 14,
                      color: Colors.grey,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        '$start - $end',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.groups_rounded,
                      size: 14,
                      color: Colors.grey,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        section.isEmpty
                            ? 'Class: $className'
                            : 'Class: $className - $section',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF667085),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E8),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'P$period',
              style: const TextStyle(
                color: _orange,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 52,
              color: Colors.redAccent,
            ),
            const SizedBox(height: 14),
            const Text(
              'Unable to Load Timetable',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'Something went wrong.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _loadInitialData,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _orange,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
