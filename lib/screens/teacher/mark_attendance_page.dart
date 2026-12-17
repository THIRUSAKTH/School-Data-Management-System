import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:schoolprojectjan/services/notification_service.dart';
import '../../services/attendance_service.dart';

class MarkAttendancePage extends StatefulWidget {
  final String schoolId;
  final String className;
  final String section;
  final VoidCallback? onBackToDashboard;

  const MarkAttendancePage({
    super.key,
    required this.schoolId,
    required this.className,
    required this.section,
    this.onBackToDashboard,
  });

  @override
  State<MarkAttendancePage> createState() => _MarkAttendancePageState();
}

class _MarkAttendancePageState extends State<MarkAttendancePage> {
  final Map<String, String> _attendanceStatus = {};
  final Map<String, String> _remarks = {};
  final Map<String, String> _checkInTimes = {};
  final Map<String, String> _checkOutTimes = {};
  final Map<String, String> _studentNames = {};
  final Map<String, String> _studentRollNos = {};
  final Map<String, String> _studentParentUids = {}; // NEW: Store parent UIDs

  bool _isSaving = false;
  bool _isEditing = false;
  bool _isLoading = true;
  DateTime _selectedDate = DateTime.now();
  List<QueryDocumentSnapshot> _students = [];

  final List<String> _statusOptions = ['Present', 'Absent', 'Late'];
  final Map<String, Color> _statusColors = {
    'Present': Colors.green,
    'Absent': Colors.red,
    'Late': Colors.orange,
  };
  final Map<String, IconData> _statusIcons = {
    'Present': Icons.check_circle,
    'Absent': Icons.cancel,
    'Late': Icons.access_time,
  };

  void _handleBackToDashboard() {
    // Return to SelectClassAttendancePage (the previous route).
    // Do not invoke the dashboard callback from this screen.
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    await _loadStudents();
    await _loadExistingAttendance();
    if (!mounted) return;
    setState(() => _isLoading = false);
  }

  Future<void> _loadStudents() async {
    try {
      final snapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .where('class', isEqualTo: widget.className)
          .where('section', isEqualTo: widget.section)
          .get();

      _students = snapshot.docs;

      for (var doc in _students) {
        final data = doc.data() as Map<String, dynamic>;
        _studentNames[doc.id] = data['name'] ?? 'Unknown';
        _studentRollNos[doc.id] = data['rollNo']?.toString() ?? '';

        // FIXED: Try both parentUID and parentUid field names
        String parentUid = '';
        if (data['parentUID'] != null &&
            data['parentUID'].toString().isNotEmpty) {
          parentUid = data['parentUID'].toString();
        } else if (data['parentUid'] != null &&
            data['parentUid'].toString().isNotEmpty) {
          parentUid = data['parentUid'].toString();
        }
        _studentParentUids[doc.id] = parentUid;

        if (!_attendanceStatus.containsKey(doc.id)) {
          _attendanceStatus[doc.id] = 'Present';
        }
      }

      print('✅ Loaded ${_students.length} students');
      print('📱 Parent UIDs: $_studentParentUids');
    } catch (e) {
      debugPrint('Error loading students: $e');
    }
  }

  Future<void> _loadExistingAttendance() async {
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);

    try {
      final snapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('attendance')
          .doc(dateStr)
          .collection('records')
          .get();

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final studentId = doc.id;
        _attendanceStatus[studentId] = data['status'] ?? 'Present';
        if (data['remark'] != null && data['remark'].toString().isNotEmpty) {
          _remarks[studentId] = data['remark'];
        }
        if (data['checkInTime'] != null &&
            data['checkInTime'].toString().isNotEmpty) {
          _checkInTimes[studentId] = data['checkInTime'];
        }
        if (data['checkOutTime'] != null &&
            data['checkOutTime'].toString().isNotEmpty) {
          _checkOutTimes[studentId] = data['checkOutTime'];
        }
      }
      if (!mounted) return;
      setState(() {
        _isEditing = snapshot.docs.isNotEmpty;
      });
    } catch (e) {
      debugPrint('No existing attendance found for $dateStr');
    }
  }

  Future<void> _saveAttendance() async {
    if (_students.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No students found'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final attendanceData = <String, Map<String, dynamic>>{};
      final dateStr = DateFormat('yyyy-MM-dd').format(_selectedDate);
      final List<Map<String, dynamic>> absentLateStudents = [];

      // First, collect all attendance data
      for (var student in _students) {
        final studentId = student.id;
        final status = _attendanceStatus[studentId] ?? 'Present';

        attendanceData[studentId] = {
          'studentId': studentId,
          'studentName': _studentNames[studentId] ?? '',
          'rollNo': _studentRollNos[studentId] ?? '',
          'className': widget.className,
          'section': widget.section,
          'date': dateStr, // ADD THIS LINE - CRITICAL!
          'status': status,
          'remark': status == 'Absent'
              ? (_remarks[studentId] ?? '')
              : (status == 'Late' ? (_remarks[studentId] ?? 'Late arrival') : ''),
          'checkInTime': _checkInTimes[studentId] ?? '',
          'checkOutTime': _checkOutTimes[studentId] ?? '',
          'updatedBy': FirebaseAuth.instance.currentUser?.uid ?? '',
          'updatedAt': FieldValue.serverTimestamp(),
        };

        if (status == 'Absent' || status == 'Late') {
          final parentUid = _studentParentUids[studentId];
          absentLateStudents.add({
            'studentId': studentId,
            'studentName': _studentNames[studentId] ?? 'Student',
            'rollNo': _studentRollNos[studentId] ?? '',
            'status': status,
            'remark': status == 'Absent'
                ? (_remarks[studentId] ?? 'No reason provided')
                : (_remarks[studentId] ?? 'Late arrival'),
            'checkInTime': _checkInTimes[studentId] ?? '',
            'checkOutTime': _checkOutTimes[studentId] ?? '',
            'parentUid': parentUid,
          });
        }
      }

      // Save attendance - Update to use the correct path with date
      final batch = FirebaseFirestore.instance.batch();
      final attendanceDocRef = FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('attendance')
          .doc(dateStr);

      for (var entry in attendanceData.entries) {
        batch.set(attendanceDocRef.collection('records').doc(entry.key), entry.value);
      }

      await batch.commit();
      debugPrint('✅ Attendance saved successfully for $dateStr');

      // Send notifications
      await _sendAttendanceNotifications(absentLateStudents);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ Attendance saved! ${absentLateStudents.length} notification(s) sent.',
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      print('❌ Error saving attendance: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
  Future<void> _sendAttendanceNotifications(
      List<Map<String, dynamic>> absentLateStudents,
      ) async {
    if (absentLateStudents.isEmpty) {
      print('📭 No absent or late students to notify');
      return;
    }

    final formattedDate = DateFormat('dd MMM yyyy').format(_selectedDate);
    final dayName = DateFormat('EEEE').format(_selectedDate);

    int notificationCount = 0;
    int failedCount = 0;

    for (var student in absentLateStudents) {
      final studentName = student['studentName'];
      final status = student['status'];
      final remark = student['remark'];
      final rollNo = student['rollNo'];
      final checkInTime = student['checkInTime'];
      final parentUid = student['parentUid'];

      // Skip if no parent UID
      if (parentUid == null || parentUid.isEmpty) {
        print('❌ No parent UID found for student: $studentName');
        failedCount++;
        continue;
      }

      try {
        String notificationTitle;
        String notificationBody;

        if (status == 'Absent') {
          notificationTitle = "⚠️ Absent Alert";
          notificationBody =
          "$studentName (Roll No: $rollNo) was marked ABSENT on $dayName, $formattedDate.";
          if (remark.isNotEmpty && remark != 'No reason provided') {
            notificationBody += "\n📝 Reason: $remark";
          }
        } else {
          notificationTitle = "⏰ Late Arrival Alert";
          notificationBody =
          "$studentName (Roll No: $rollNo) was marked LATE on $dayName, $formattedDate.";
          if (remark.isNotEmpty && remark != 'Late arrival') {
            notificationBody += "\n📝 Reason: $remark";
          }
          if (checkInTime.isNotEmpty) {
            notificationBody += "\n⏱️ Check-in Time: $checkInTime";
          }
        }

        notificationBody += "\n📅 Date: $formattedDate";
        notificationBody += "\n📚 Class: ${widget.className}-${widget.section}";

        print('📤 Sending notification to parent: $parentUid');
        print('   Title: $notificationTitle');
        print('   Body: $notificationBody');

        // Send push notification using NotificationService
        await NotificationService.sendToUser(
          userId: parentUid,
          title: notificationTitle,
          body: notificationBody,
          type: 'attendance',
          data: {
            'studentId': student['studentId'],
            'studentName': studentName,
            'status': status,
            'date': _selectedDate.toIso8601String(),
            'className': widget.className,
            'section': widget.section,
            'remark': remark,
            'checkInTime': checkInTime,
            'rollNo': rollNo,
          },
        );

        // Also create in-app notification in Firestore
        final notificationRef = await FirebaseFirestore.instance
            .collection('schools')
            .doc(widget.schoolId)
            .collection('notifications')
            .add({
          'studentId': student['studentId'],
          'parentId': parentUid,
          'title': notificationTitle,
          'message': notificationBody,
          'type': 'attendance',
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
          'deletedFor': [],
          'additionalData': {
            'status': status,
            'date': _selectedDate.toIso8601String(),
            'className': widget.className,
            'section': widget.section,
            'rollNo': rollNo,
          },
        });

        print(
          '✅ Notification sent to parent of $studentName (ID: ${notificationRef.id})',
        );
        notificationCount++;
      } catch (e) {
        print('❌ Error sending notification for student $studentName: $e');
        failedCount++;
      }
    }

    print('📊 Notification Summary:');
    print('   ✅ Success: $notificationCount');
    print('   ❌ Failed: $failedCount');
    print('   📱 Total: ${absentLateStudents.length}');
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
    );

    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
        _attendanceStatus.clear();
        _remarks.clear();
        _checkInTimes.clear();
        _checkOutTimes.clear();
        _isEditing = false;
      });
      await _loadExistingAttendance();
    }
  }

  void _markAll(String status) {
    setState(() {
      for (var student in _students) {
        _attendanceStatus[student.id] = status;
      }
    });
  }

  void _showRemarkDialog(String studentId, String studentName) {
    final remarkController = TextEditingController(text: _remarks[studentId]);

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text('Remark for $studentName'),
        content: TextField(
          controller: remarkController,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Enter remark (reason for absence/late)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                if (remarkController.text.isNotEmpty) {
                  _remarks[studentId] = remarkController.text;
                } else {
                  _remarks.remove(studentId);
                }
              });
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showTimePickerDialog(String studentId, bool isCheckIn) {
    showTimePicker(context: context, initialTime: TimeOfDay.now()).then((time) {
      if (time != null) {
        final timeStr =
            '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
        setState(() {
          if (isCheckIn) {
            _checkInTimes[studentId] = timeStr;
          } else {
            _checkOutTimes[studentId] = timeStr;
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F6),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Back to Teacher Dashboard',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _handleBackToDashboard,
        ),
        titleSpacing: 4,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Student Attendance',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            Text(
              'Class ${widget.className} • Section ${widget.section}',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withOpacity(0.85),
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF1D4D3B),
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        scrolledUnderElevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: 'Save attendance',
              icon: _isSaving
                  ? const SizedBox(
                width: 21,
                height: 21,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
                  : const Icon(Icons.save_rounded),
              onPressed: _isSaving ? null : _saveAttendance,
            ),
          ),
        ],
      ),
      body:
      _isLoading
          ? const Center(
        child: CircularProgressIndicator(color: Color(0xFF245B45)),
      )
          : _students.isEmpty
          ? _buildEmptyState()
          : Column(
        children: [
          _buildDateHeader(),
          _buildQuickActions(),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: _students.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(2, 8, 2, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Student list',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF20372D),
                          ),
                        ),
                        Text(
                          '${_students.length} students',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                final student = _students[index - 1];
                return _buildStudentCard(student.id);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF3EE),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(
                Icons.groups_2_outlined,
                size: 42,
                color: Color(0xFF245B45),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'No students found',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'There are no students assigned to Class ${widget.className} - ${widget.section}.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildDateHeader() {
    final formattedDate = DateFormat('EEEE, dd MMM yyyy').format(_selectedDate);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF245B45), Color(0xFF34866A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF245B45).withOpacity(0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(Icons.calendar_month_rounded,
                color: Colors.white, size: 25),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ATTENDANCE DATE',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.78),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    )),
                const SizedBox(height: 5),
                Text(formattedDate,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    )),
                if (_isEditing) ...[
                  const SizedBox(height: 5),
                  const Text('Previously saved attendance • Editing',
                      style: TextStyle(color: Colors.white70, fontSize: 11)),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Change date',
            onPressed: _selectDate,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withOpacity(0.16),
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.edit_calendar_rounded),
          ),
        ],
      ),
    );
  }



  Widget _buildQuickActions() {
    final present =
        _attendanceStatus.values.where((s) => s == 'Present').length;
    final absent = _attendanceStatus.values.where((s) => s == 'Absent').length;
    final late = _attendanceStatus.values.where((s) => s == 'Late').length;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE8EFEB)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF173D2F).withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Attendance overview',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF20372D))),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                  child: _buildStatChip(
                      'Present', present, const Color(0xFF168653),
                      Icons.check_circle_rounded)),
              const SizedBox(width: 8),
              Expanded(
                  child: _buildStatChip(
                      'Absent', absent, const Color(0xFFD94848),
                      Icons.cancel_rounded)),
              const SizedBox(width: 8),
              Expanded(
                  child: _buildStatChip(
                      'Late', late, const Color(0xFFE58A20),
                      Icons.schedule_rounded)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _quickActionButton(
                  label: 'All Present',
                  icon: Icons.done_all_rounded,
                  color: const Color(0xFF168653),
                  onPressed: () => _markAll('Present'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _quickActionButton(
                  label: 'All Absent',
                  icon: Icons.person_off_rounded,
                  color: const Color(0xFFD94848),
                  onPressed: () => _markAll('Absent'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _quickActionButton(
                  label: 'All Late',
                  icon: Icons.more_time_rounded,
                  color: const Color(0xFFE58A20),
                  onPressed: () => _markAll('Late'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quickActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 15),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withOpacity(0.25)),
        backgroundColor: color.withOpacity(0.06),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 11),
        textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }



  Widget _buildStatChip(
      String label, int count, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 11),
      decoration: BoxDecoration(
        color: color.withOpacity(0.075),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.12)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(height: 5),
          Text('$count',
              style: TextStyle(
                  color: color, fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: color, fontSize: 10, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }



  Widget _buildStudentCard(String studentId) {
    final studentName = _studentNames[studentId] ?? 'Unknown';
    final rollNo = _studentRollNos[studentId] ?? '';
    final currentStatus = _attendanceStatus[studentId] ?? 'Present';
    final isLate = currentStatus == 'Late';
    final isAbsent = currentStatus == 'Absent';
    final hasParent = (_studentParentUids[studentId] ?? '').isNotEmpty;
    final statusColor = _statusColors[currentStatus] ?? Colors.green;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EFEB)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF173D2F).withOpacity(0.045),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 12),
            child: Row(
              children: [
                Container(
                  height: 46,
                  width: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    rollNo.isNotEmpty ? rollNo : '?',
                    style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 14),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(studentName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14,
                              color: Color(0xFF20372D),
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text('Roll No. ${rollNo.isNotEmpty ? rollNo : "N/A"}',
                              style: TextStyle(
                                  fontSize: 11, color: Colors.grey.shade600)),
                          if (!hasParent) ...[
                            const SizedBox(width: 7),
                            Icon(Icons.info_outline_rounded,
                                size: 13, color: Colors.orange.shade700),
                            const SizedBox(width: 3),
                            Text('No parent link',
                                style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.orange.shade800)),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: statusColor.withOpacity(0.18)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: currentStatus,
                      isDense: true,
                      borderRadius: BorderRadius.circular(12),
                      icon: Icon(Icons.keyboard_arrow_down_rounded,
                          color: statusColor, size: 18),
                      items: _statusOptions.map((status) {
                        final color = _statusColors[status] ?? Colors.grey;
                        return DropdownMenuItem<String>(
                          value: status,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(_statusIcons[status],
                                  size: 15, color: color),
                              const SizedBox(width: 5),
                              Text(status,
                                  style: TextStyle(
                                      color: color,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700)),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() {
                          _attendanceStatus[studentId] = value;
                          if (value == 'Present') _remarks.remove(studentId);
                        });
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (isLate || isAbsent) ...[
            Divider(height: 1, color: Colors.grey.shade100),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 7, 10, 9),
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  _studentAction(
                    icon: Icons.edit_note_rounded,
                    label: _remarks[studentId] != null
                        ? 'Edit remark'
                        : 'Add remark',
                    onTap: () => _showRemarkDialog(studentId, studentName),
                  ),
                  if (isLate) ...[
                    _studentAction(
                      icon: Icons.login_rounded,
                      label: _checkInTimes[studentId] != null
                          ? 'In: ${_checkInTimes[studentId]}'
                          : 'Check in',
                      onTap: () => _showTimePickerDialog(studentId, true),
                    ),
                    _studentAction(
                      icon: Icons.logout_rounded,
                      label: _checkOutTimes[studentId] != null
                          ? 'Out: ${_checkOutTimes[studentId]}'
                          : 'Check out',
                      onTap: () => _showTimePickerDialog(studentId, false),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (_remarks[studentId] != null &&
              _remarks[studentId]!.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E9),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.sticky_note_2_outlined,
                      size: 15, color: Color(0xFFB7791F)),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(_remarks[studentId]!,
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFF75551D))),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _studentAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 15),
      label: Text(label, style: const TextStyle(fontSize: 11)),
      style: TextButton.styleFrom(
        foregroundColor: const Color(0xFF426B59),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        visualDensity: VisualDensity.compact,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

}