import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';

class AdminMonthlyAttendancePage extends StatefulWidget {
  final String schoolId;
  final String className;
  final String section;
  final int month;
  final int year;

  const AdminMonthlyAttendancePage({
    super.key,
    required this.schoolId,
    required this.className,
    required this.section,
    required this.month,
    required this.year,
  });

  @override
  State<AdminMonthlyAttendancePage> createState() =>
      _AdminMonthlyAttendancePageState();
}

class _AdminMonthlyAttendancePageState
    extends State<AdminMonthlyAttendancePage> {
  List<Map<String, dynamic>> _attendanceData = [];
  bool _isLoading = true;
  double _classAverage = 0;
  int _totalDays = 0;
  int _totalStudents = 0;
  String _errorMessage = '';

  @override
  void initState() {
    super.initState();
    _calculateAttendance();
  }

  Future<void> _calculateAttendance() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        setState(() {
          _errorMessage = 'Please log in to view attendance data';
          _isLoading = false;
        });
        return;
      }

      debugPrint('=== Starting Monthly Attendance Calculation ===');
      debugPrint('Class: ${widget.className}, Section: ${widget.section}');
      debugPrint('Month: ${widget.month}, Year: ${widget.year}');

      // Get all students in the class
      QuerySnapshot studentsSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .where('class', isEqualTo: widget.className)
          .where('section', isEqualTo: widget.section)
          .get();

      if (studentsSnapshot.docs.isEmpty) {
        studentsSnapshot =
        await FirebaseFirestore.instance
            .collection('schools')
            .doc(widget.schoolId)
            .collection('students')
            .where('className', isEqualTo: widget.className)
            .where('section', isEqualTo: widget.section)
            .get();
      }

      if (studentsSnapshot.docs.isEmpty) {
        setState(() {
          _errorMessage =
          'No students found in class ${widget.className}-${widget.section}';
          _isLoading = false;
        });
        return;
      }

      // Build student data map
      Map<String, Map<String, dynamic>> studentData = {};
      for (var doc in studentsSnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        studentData[doc.id] = {
          'name': data['name'] ?? data['studentName'] ?? 'Unknown',
          'rollNo':
          data['rollNo']?.toString() ??
              data['rollNumber']?.toString() ??
              '',
          'present': 0,
          'absent': 0,
          'late': 0,
        };
      }
      _totalStudents = studentData.length;
      debugPrint('✅ Students found: $_totalStudents');

      // Use Collection Group query
      final recordsSnapshot =
      await FirebaseFirestore.instance.collectionGroup('records').get();

      debugPrint(
        '📊 Collection group total records: ${recordsSnapshot.docs.length}',
      );

      if (recordsSnapshot.docs.isEmpty) {
        setState(() {
          _errorMessage =
          'No attendance records found. Please mark attendance first.';
          _isLoading = false;
        });
        return;
      }

      // Filter and group records
      Map<String, List<Map<String, dynamic>>> recordsByDate = {};

      for (var doc in recordsSnapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final date = data['date'] ?? '';
        final className = data['className'] ?? '';
        final section = data['section'] ?? '';

        if (className != widget.className || section != widget.section) {
          continue;
        }

        if (date.isEmpty) continue;

        final dateParts = date.split('-');
        if (dateParts.length >= 3) {
          final recordYear = int.tryParse(dateParts[0]);
          final recordMonth = int.tryParse(dateParts[1]);

          if (recordYear == widget.year && recordMonth == widget.month) {
            if (!recordsByDate.containsKey(date)) {
              recordsByDate[date] = [];
            }
            recordsByDate[date]!.add(data);
            debugPrint(
              '✅ Date: $date, Student: ${data['studentName']}, Status: ${data['status']}',
            );
          }
        }
      }

      _totalDays = recordsByDate.keys.length;
      debugPrint('📅 Days in selected month: $_totalDays');

      if (_totalDays == 0) {
        setState(() {
          _errorMessage =
          'No attendance records for ${DateFormat('MMMM yyyy').format(DateTime(widget.year, widget.month))}';
          _isLoading = false;
        });
        return;
      }

      // Process attendance
      for (var entry in recordsByDate.entries) {
        final records = entry.value;
        final studentsPresentOnDay = <String>{};

        for (var record in records) {
          final studentId = record['studentId'];
          final status = record['status'] ?? 'Absent';

          if (studentId != null && studentData.containsKey(studentId)) {
            studentsPresentOnDay.add(studentId);

            if (status == 'Present') {
              studentData[studentId]!['present'] =
                  (studentData[studentId]!['present'] as int) + 1;
            } else if (status == 'Late') {
              studentData[studentId]!['late'] =
                  (studentData[studentId]!['late'] as int) + 1;
            } else {
              studentData[studentId]!['absent'] =
                  (studentData[studentId]!['absent'] as int) + 1;
            }
          }
        }

        for (var studentId in studentData.keys) {
          if (!studentsPresentOnDay.contains(studentId)) {
            studentData[studentId]!['absent'] =
                (studentData[studentId]!['absent'] as int) + 1;
          }
        }
      }

      // Calculate percentages
      List<Map<String, dynamic>> result = [];
      double totalPercentage = 0;

      for (var entry in studentData.entries) {
        final present = entry.value['present'] as int;
        final percentage = _totalDays > 0 ? (present / _totalDays) * 100 : 0;
        totalPercentage += percentage;

        result.add({
          'studentId': entry.key,
          'name': entry.value['name'],
          'rollNo': entry.value['rollNo'],
          'present': present,
          'absent': entry.value['absent'],
          'late': entry.value['late'],
          'percentage': percentage,
        });
      }

      result.sort(
            (a, b) =>
            (b['percentage'] as double).compareTo(a['percentage'] as double),
      );
      _classAverage = _totalStudents > 0 ? totalPercentage / _totalStudents : 0;

      debugPrint('✅ Class Average: ${_classAverage.toStringAsFixed(1)}%');
      debugPrint('✅ Total days: $_totalDays');

      setState(() {
        _attendanceData = result;
        _isLoading = false;
        _errorMessage = '';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ Found $_totalDays days of attendance records'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      debugPrint('❌ Error: $e');
      setState(() {
        _errorMessage = 'Error: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _exportPDF() async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build:
            (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Monthly Attendance Report',
              style: pw.TextStyle(
                fontSize: 24,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Text(
              '${widget.className} - ${widget.section}',
              style: pw.TextStyle(fontSize: 16),
            ),
            pw.Text(
              DateFormat(
                'MMMM yyyy',
              ).format(DateTime(widget.year, widget.month)),
              style: pw.TextStyle(fontSize: 14, color: PdfColors.grey),
            ),
            pw.Divider(),
            pw.SizedBox(height: 20),
            pw.Text(
              'Summary',
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  children: [
                    pw.Text('Total Students'),
                    pw.Text(
                      '${_attendanceData.length}',
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text('Working Days'),
                    pw.Text(
                      '$_totalDays',
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text('Class Average'),
                    pw.Text(
                      '${_classAverage.toStringAsFixed(1)}%',
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Text(
              'Student-wise Attendance',
              style: pw.TextStyle(
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Table(
              border: pw.TableBorder.all(),
              children: [
                pw.TableRow(
                  children: [
                    _pdfHeaderCell('Roll No'),
                    _pdfHeaderCell('Student Name'),
                    _pdfHeaderCell('Present'),
                    _pdfHeaderCell('Percentage'),
                  ],
                ),
                ..._attendanceData.map((student) {
                  final double percentage = student['percentage'];
                  return pw.TableRow(
                    children: [
                      _pdfCell(student['rollNo']?.toString() ?? ''),
                      _pdfCell(student['name']?.toString() ?? 'Unknown'),
                      _pdfCell('${student['present']}/$_totalDays'),
                      _pdfCell('${percentage.toStringAsFixed(1)}%'),
                    ],
                  );
                }).toList(),
              ],
            ),
          ],
        ),
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  pw.Widget _pdfHeaderCell(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(text, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
    );
  }

  pw.Widget _pdfCell(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(text),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: Text(
          "Attendance Report",
          style: const TextStyle(
            color: Color(0xFF172554),
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        backgroundColor: const Color(0xFFF5F7FB),
        foregroundColor: const Color(0xFF172554),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed:
            _attendanceData.isNotEmpty && _totalDays > 0
                ? _exportPDF
                : null,
            tooltip: "Export PDF",
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _calculateAttendance,
            tooltip: "Refresh",
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 64, color: Colors.red.shade400),
              const SizedBox(height: 16),
              Text(_errorMessage, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _calculateAttendance,
                icon: const Icon(Icons.refresh),
                label: const Text("Retry"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_attendanceData.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history, size: 80, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            const Text(
              "No Attendance Data",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              "No attendance records found for ${DateFormat('MMMM yyyy').format(DateTime(widget.year, widget.month))}",
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _calculateAttendance,
              icon: const Icon(Icons.refresh),
              label: const Text("Refresh"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _calculateAttendance,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(),
            const SizedBox(height: 16),
            _buildStats(),
            const SizedBox(height: 20),
            _buildChart(),
            const SizedBox(height: 20),
            const _SectionHeading(
              title: 'Student attendance',
              subtitle: 'Select a student to view their monthly summary',
              icon: Icons.groups_rounded,
            ),
            const SizedBox(height: 14),
            _buildStudentList(),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final monthLabel =
    DateFormat('MMMM yyyy').format(DateTime(widget.year, widget.month));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF172554), Color(0xFF1D4ED8), Color(0xFF3B82F6)],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1D4ED8).withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: const Icon(
                  Icons.fact_check_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ATTENDANCE ANALYTICS',
                      style: TextStyle(
                        color: Color(0xFFBFDBFE),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'Monthly report',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.insights_rounded, color: Colors.white70, size: 26),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            '${widget.className}  •  Section ${widget.section}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _HeaderPill(icon: Icons.calendar_month_rounded, label: monthLabel),
              _HeaderPill(
                icon: Icons.event_available_rounded,
                label: '$_totalDays attendance days',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStats() {
    final totalPresent = _attendanceData.fold<int>(
      0,
          (sum, student) => sum + (student['present'] as int),
    );
    final totalAbsent = _attendanceData.fold<int>(
      0,
          (sum, student) => sum + (student['absent'] as int),
    );
    final totalLate = _attendanceData.fold<int>(
      0,
          (sum, student) => sum + (student['late'] as int),
    );

    final metrics = [
      _MetricData(
        title: 'Class average',
        value: '${_classAverage.toStringAsFixed(1)}%',
        icon: Icons.analytics_rounded,
        color: const Color(0xFF3157C8),
        caption: 'Overall attendance',
      ),
      _MetricData(
        title: 'Total present',
        value: totalPresent.toString(),
        icon: Icons.check_circle_rounded,
        color: const Color(0xFF15966A),
        caption: 'Student attendances',
      ),
      _MetricData(
        title: 'Total absent',
        value: totalAbsent.toString(),
        icon: Icons.cancel_rounded,
        color: const Color(0xFFDC5252),
        caption: 'Student absences',
      ),
      _MetricData(
        title: 'Total late',
        value: totalLate.toString(),
        icon: Icons.schedule_rounded,
        color: const Color(0xFFD58A24),
        caption: 'Late arrivals',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 520 ? 2 : 4;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: metrics.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 132,
          ),
          itemBuilder: (context, index) =>
              _AttendanceMetricCard(data: metrics[index]),
        );
      },
    );
  }

  Widget _buildChart() {
    final topStudents = _attendanceData.take(10).toList();
    final barGroups = <BarChartGroupData>[];

    for (int i = 0; i < topStudents.length; i++) {
      final percentage = (topStudents[i]['percentage'] as num).toDouble();
      final color = percentage >= 75
          ? const Color(0xFF15966A)
          : percentage >= 50
          ? const Color(0xFFD58A24)
          : const Color(0xFFDC5252);

      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: percentage,
              color: color,
              width: 22,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(7),
              ),
              backDrawRodData: BackgroundBarChartRodData(
                show: true,
                toY: 100,
                color: const Color(0xFFF0F3F8),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeading(
            title: 'Attendance performance',
            subtitle: 'Top 10 students ranked by attendance percentage',
            icon: Icons.bar_chart_rounded,
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 250,
            child: BarChart(
              BarChartData(
                barGroups: barGroups,
                alignment: BarChartAlignment.spaceAround,
                maxY: 100,
                minY: 0,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 25,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: const Color(0xFFE9EDF4),
                    strokeWidth: 1,
                    dashArray: [4, 4],
                  ),
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 38,
                      interval: 25,
                      getTitlesWidget: (value, meta) => Text(
                        '${value.toInt()}%',
                        style: const TextStyle(
                          color: Color(0xFF8993A5),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 30,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index >= 0 && index < topStudents.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 9),
                            child: Text(
                              topStudents[index]['rollNo']?.toString() ?? '',
                              style: const TextStyle(
                                color: Color(0xFF687386),
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                borderData: FlBorderData(show: false),
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final studentName =
                          topStudents[groupIndex]['name']?.toString() ?? 'Unknown';
                      final percentage =
                      (topStudents[groupIndex]['percentage'] as num).toDouble();
                      return BarTooltipItem(
                        '$studentName\n${percentage.toStringAsFixed(1)}%',
                        const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _ChartLegend(color: Color(0xFF15966A), label: '75% and above'),
              _ChartLegend(color: Color(0xFFD58A24), label: '50%–74%'),
              _ChartLegend(color: Color(0xFFDC5252), label: 'Below 50%'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStudentList() {
    return Container(
      decoration: _cardDecoration(),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        itemCount: _attendanceData.length,
        separatorBuilder: (_, __) => const Divider(
          height: 1,
          indent: 54,
          color: Color(0xFFEEF1F5),
        ),
        itemBuilder: (context, index) {
          final student = _attendanceData[index];
          final percentage = (student['percentage'] as num).toDouble();
          final present = student['present'] as int;
          final color = percentage >= 75
              ? const Color(0xFF15966A)
              : percentage >= 50
              ? const Color(0xFFD58A24)
              : const Color(0xFFDC5252);

          return InkWell(
            onTap: () => _showStudentDetails(student),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F3F8),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Text(
                      (student['rollNo']?.toString().isNotEmpty ?? false)
                          ? student['rollNo'].toString()
                          : '${index + 1}',
                      style: const TextStyle(
                        color: Color(0xFF344054),
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          student['name']?.toString() ?? 'Unknown',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF202B3C),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$present of $_totalDays days present',
                          style: const TextStyle(
                            color: Color(0xFF8993A5),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 78,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${percentage.toStringAsFixed(1)}%',
                          style: TextStyle(
                            color: color,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: LinearProgressIndicator(
                            value: (percentage / 100).clamp(0.0, 1.0),
                            minHeight: 5,
                            backgroundColor: const Color(0xFFEEF1F5),
                            valueColor: AlwaysStoppedAnimation<Color>(color),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFFB0B8C5),
                    size: 20,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showStudentDetails(Map<String, dynamic> student) {
    final double percentage = student['percentage'];
    final present = student['present'] as int? ?? 0;
    final absent = student['absent'] as int? ?? 0;
    final late = student['late'] as int? ?? 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (context) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.8,
        expand: false,
        builder: (context, scrollController) {
          return Container(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              controller: scrollController,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: Colors.indigo.shade100,
                        child: Text(
                          student['rollNo']?.toString() ?? '?',
                          style: TextStyle(
                            color: Colors.indigo.shade700,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              student['name']?.toString() ?? 'Unknown',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              "${widget.className} - ${widget.section}",
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _DetailCard(
                          label: 'Present',
                          value: present.toString(),
                          color: Colors.green,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DetailCard(
                          label: 'Absent',
                          value: absent.toString(),
                          color: Colors.red,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DetailCard(
                          label: 'Rate',
                          value: '${percentage.toStringAsFixed(1)}%',
                          color: Colors.indigo,
                        ),
                      ),
                    ],
                  ),
                  if (late > 0) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _DetailCard(
                            label: 'Late',
                            value: late.toString(),
                            color: Colors.orange,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Colors.blue.shade700,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Attendance Summary',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Out of $_totalDays working days',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.blue.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text("Close"),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE9EDF4)),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF172554).withValues(alpha: 0.035),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }
}


class _MetricData {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String caption;

  const _MetricData({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.caption,
  });
}

class _AttendanceMetricCard extends StatelessWidget {
  final _MetricData data;

  const _AttendanceMetricCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE9EDF4)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF172554).withValues(alpha: 0.035),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: data.color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(data.icon, color: data.color, size: 18),
              ),
              const Spacer(),
              Icon(
                Icons.trending_up_rounded,
                size: 17,
                color: data.color.withValues(alpha: 0.65),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  data.value,
                  style: TextStyle(
                    color: data.color,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    height: 1.05,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                data.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF344054),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                data.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF98A2B3),
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeaderPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;

  const _SectionHeading({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFFEAF0FF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: const Color(0xFF3157C8), size: 20),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF202B3C),
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: Color(0xFF8993A5),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChartLegend extends StatelessWidget {
  final Color color;
  final String label;

  const _ChartLegend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF7B8494),
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: const TextStyle(fontSize: 10, color: Colors.grey),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _DetailCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _DetailCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
        ],
      ),
    );
  }
}
