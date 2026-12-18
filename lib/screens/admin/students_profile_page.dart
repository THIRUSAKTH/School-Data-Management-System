import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'student_edit_page.dart';

class StudentProfilePage extends StatefulWidget {
  final String schoolId;
  final String studentId;

  const StudentProfilePage({
    super.key,
    required this.schoolId,
    required this.studentId,
  });

  @override
  State<StudentProfilePage> createState() => _StudentProfilePageState();
}

class _StudentProfilePageState extends State<StudentProfilePage>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late TabController _tabController;

  // Cache to prevent flashing
  List<Map<String, dynamic>> _cachedRecords = [];
  bool _initialLoadComplete = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FC),
      appBar: AppBar(
        title: const Text("Student Profile", style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -.2)),
        backgroundColor: const Color(0xFF172554),
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          dividerColor: Colors.transparent,
          tabs: const [
            Tab(icon: Icon(Icons.person), text: "Profile"),
            Tab(icon: Icon(Icons.calendar_today), text: "Attendance"),
            Tab(icon: Icon(Icons.attach_money), text: "Fees"),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () => _editStudent(context),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(context),
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream:
        FirebaseFirestore.instance
            .collection('schools')
            .doc(widget.schoolId)
            .collection('students')
            .doc(widget.studentId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text("Student not found"));
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;

          return TabBarView(
            controller: _tabController,
            children: [
              _buildProfileTab(data),
              _buildAttendanceTab(),
              _buildFeesTab(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildProfileTab(Map<String, dynamic> data) {
    final name = data['name'] ?? "Student";
    final className = data['class'] ?? "-";
    final section = data['section'] ?? "-";
    final rollNo = data['rollNo'] ?? "-";
    final admissionNo = data['admissionNo'] ?? "-";
    final parentName = data['parentName'] ?? "-";
    final parentEmail = data['parentEmail'] ?? "-";
    final parentPhone = data['parentPhone'] ?? "-";
    final bloodGroup = data['bloodGroup'] ?? "-";
    final gender = data['gender'] ?? "-";
    final address = data['address'] ?? "-";

    String dob = "-";
    if (data['dob'] != null) {
      try {
        if (data['dob'] is Timestamp) {
          dob = DateFormat(
            'dd MMM yyyy',
          ).format((data['dob'] as Timestamp).toDate());
        } else if (data['dob'] is String) {
          final dobString = data['dob'] as String;
          try {
            final date = DateFormat('dd/MM/yyyy').parse(dobString);
            dob = DateFormat('dd MMM yyyy').format(date);
          } catch (e) {
            try {
              final date = DateFormat('yyyy-MM-dd').parse(dobString);
              dob = DateFormat('dd MMM yyyy').format(date);
            } catch (e2) {
              dob = dobString;
            }
          }
        }
      } catch (e) {
        dob = data['dob'].toString();
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Column(
            children: [
              _buildHeaderCard(name, className, section, rollNo),
              const SizedBox(height: 16),
              _buildInfoCard("Personal Information", Icons.person, [
                _infoRow("Student Name", name),
                _infoRow("Roll Number", rollNo),
                _infoRow("Admission Number", admissionNo),
                _infoRow("Gender", gender),
                _infoRow("Date of Birth", dob),
                _infoRow("Blood Group", bloodGroup),
              ]),
              const SizedBox(height: 16),
              _buildInfoCard("Academic Information", Icons.school, [
                _infoRow("Class", className),
                _infoRow("Section", section),
              ]),
              const SizedBox(height: 16),
              _buildInfoCard("Parent Information", Icons.family_restroom, [
                _infoRow("Parent Name", parentName),
                _infoRow("Email", parentEmail),
                _infoRow("Phone", parentPhone),
              ]),
              const SizedBox(height: 16),
              if (address.isNotEmpty && address != "-")
                _buildInfoCard("Address", Icons.location_on, [
                  _infoRow("Address", address),
                ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard(
      String name,
      String className,
      String section,
      String rollNo,
      ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF172554), Color(0xFF4338CA), Color(0xFF6366F1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4338CA).withValues(alpha: .18),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withValues(alpha: .3)),
                ),
                child: Center(
                  child: Text(
                    name.trim().isEmpty ? 'S' : name.trim()[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text('Student profile',
                        style: TextStyle(color: Colors.white.withValues(alpha: .78), fontSize: 13)),
                  ],
                ),
              ),
              const Icon(Icons.verified_rounded, color: Color(0xFFBBF7D0), size: 25),
            ],
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: .14)),
            ),
            child: Row(
              children: [
                Expanded(child: _headerMeta('CLASS', '$className - $section', Icons.class_rounded)),
                Container(width: 1, height: 34, color: Colors.white24),
                const SizedBox(width: 14),
                Expanded(child: _headerMeta('ROLL NUMBER', rollNo, Icons.badge_outlined)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerMeta(String label, String value, IconData icon) {
    return Row(children: [
      Icon(icon, color: Colors.white70, size: 18),
      const SizedBox(width: 9),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: Colors.white60, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 1)),
        const SizedBox(height: 4),
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
      ])),
    ]);
  }

  Widget _buildInfoCard(String title, IconData icon, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE8ECF4)),
        boxShadow: [BoxShadow(color: const Color(0xFF18233A).withValues(alpha: .035), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 42, height: 42, decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF), borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: const Color(0xFF4F46E5), size: 21)),
          const SizedBox(width: 13),
          Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF172033)))),
        ]),
        const SizedBox(height: 16),
        const Divider(height: 1, color: Color(0xFFEDF0F5)),
        const SizedBox(height: 16),
        ...children,
      ]),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 132, child: Text(label,
            style: const TextStyle(color: Color(0xFF8791A3), fontSize: 12, fontWeight: FontWeight.w600))),
        const SizedBox(width: 12),
        Expanded(child: Text(value.isEmpty ? '-' : value,
            style: const TextStyle(color: Color(0xFF273449), fontSize: 13, fontWeight: FontWeight.w600, height: 1.4))),
      ]),
    );
  }

  // ============ FIXED ATTENDANCE TAB - NO FLASHING ============
  Widget _buildAttendanceTab() {
    return StreamBuilder<QuerySnapshot>(
      stream:
      FirebaseFirestore.instance
          .collectionGroup('records')
          .where('studentId', isEqualTo: widget.studentId)
          .snapshots(),
      builder: (context, snapshot) {
        // Show loader only on first load when no cache exists
        if (snapshot.connectionState == ConnectionState.waiting &&
            !_initialLoadComplete) {
          return const Center(child: CircularProgressIndicator());
        }

        // Process data when available
        if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
          _initialLoadComplete = true;

          int present = 0;
          int absent = 0;
          int late = 0;
          List<Map<String, dynamic>> records = [];

          for (var doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            final parentDoc = doc.reference.parent.parent;
            final date = parentDoc?.id ?? '';
            final status = data['status'] ?? 'Absent';

            records.add({
              'date': date,
              'status': status,
              'checkInTime': data['checkInTime'],
              'checkOutTime': data['checkOutTime'],
            });

            if (status == 'Present')
              present++;
            else if (status == 'Late')
              late++;
            else
              absent++;
          }

          // Cache records
          _cachedRecords = records;

          final total = present + absent + late;
          final attendanceRate = total > 0 ? (present / total) * 100 : 0;

          return RefreshIndicator(
            onRefresh: () async {
              // Force refresh by clearing cache
              _initialLoadComplete = false;
              setState(() {});
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _statCard(
                          "Present",
                          present.toString(),
                          Colors.green,
                          Icons.check_circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _statCard(
                          "Absent",
                          absent.toString(),
                          Colors.red,
                          Icons.cancel,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _statCard(
                          "Late",
                          late.toString(),
                          Colors.orange,
                          Icons.access_time,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _statCard(
                          "Total Days",
                          total.toString(),
                          Colors.blue,
                          Icons.calendar_today,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _statCard(
                          "Attendance Rate",
                          "${attendanceRate.toStringAsFixed(1)}%",
                          Colors.deepPurple,
                          Icons.trending_up,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: const SizedBox()),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (records.isNotEmpty) _buildAttendanceChart(records),
                  const SizedBox(height: 20),
                  if (records.isNotEmpty) _buildRecentRecords(records),
                ],
              ),
            ),
          );
        }

        // Show cached data while waiting for new data (prevents flashing)
        if (_cachedRecords.isNotEmpty) {
          int present = 0;
          int absent = 0;
          int late = 0;

          for (var record in _cachedRecords) {
            final status = record['status'] ?? 'Absent';
            if (status == 'Present')
              present++;
            else if (status == 'Late')
              late++;
            else
              absent++;
          }

          final total = present + absent + late;
          final attendanceRate = total > 0 ? (present / total) * 100 : 0;

          return RefreshIndicator(
            onRefresh: () async {
              _initialLoadComplete = false;
              setState(() {});
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _statCard(
                          "Present",
                          present.toString(),
                          Colors.green,
                          Icons.check_circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _statCard(
                          "Absent",
                          absent.toString(),
                          Colors.red,
                          Icons.cancel,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _statCard(
                          "Late",
                          late.toString(),
                          Colors.orange,
                          Icons.access_time,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _statCard(
                          "Total Days",
                          total.toString(),
                          Colors.blue,
                          Icons.calendar_today,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _statCard(
                          "Attendance Rate",
                          "${attendanceRate.toStringAsFixed(1)}%",
                          Colors.deepPurple,
                          Icons.trending_up,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: const SizedBox()),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (_cachedRecords.isNotEmpty)
                    _buildAttendanceChart(_cachedRecords),
                  const SizedBox(height: 20),
                  if (_cachedRecords.isNotEmpty)
                    _buildRecentRecords(_cachedRecords),
                ],
              ),
            ),
          );
        }

        // Only show "no records" when we're sure there's no data and no cache
        if (snapshot.hasData &&
            snapshot.data!.docs.isEmpty &&
            _cachedRecords.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.calendar_today,
                  size: 64,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 16),
                const Text("No attendance records found"),
                const SizedBox(height: 8),
                Text(
                  "Attendance will appear here once marked",
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                ),
              ],
            ),
          );
        }

        // Default loader
        return const Center(child: CircularProgressIndicator());
      },
    );
  }

  Widget _statCard(String title, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE9EDF4)),
        boxShadow: [BoxShadow(color: const Color(0xFF18233A).withValues(alpha: .03), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 38, height: 38, decoration: BoxDecoration(
            color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(13)),
            child: Icon(icon, color: color, size: 20)),
        const SizedBox(height: 10),
        FittedBox(fit: BoxFit.scaleDown, child: Text(value,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color))),
        const SizedBox(height: 4),
        Text(title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xFF7B8494), fontWeight: FontWeight.w600)),
      ]),
    );
  }

  Widget _buildAttendanceChart(List<Map<String, dynamic>> records) {
    List<String> last7Days = [];
    for (int i = 6; i >= 0; i--) {
      last7Days.add(
        DateFormat(
          'yyyy-MM-dd',
        ).format(DateTime.now().subtract(Duration(days: i))),
      );
    }

    Map<String, String> statusMap = {};
    for (var record in records) {
      statusMap[record['date']] = record['status'];
    }

    List<BarChartGroupData> barGroups = [];
    for (int i = 0; i < last7Days.length; i++) {
      String status = statusMap[last7Days[i]] ?? 'Absent';
      Color color;
      double value;
      if (status == 'Present') {
        color = Colors.green;
        value = 100;
      } else if (status == 'Late') {
        color = Colors.orange;
        value = 50;
      } else {
        color = Colors.red;
        value = 0;
      }
      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [BarChartRodData(toY: value, color: color, width: 30)],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE9EDF4)),
        boxShadow: [BoxShadow(color: const Color(0xFF18233A).withValues(alpha: .035), blurRadius: 14, offset: const Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Last 7 Days",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                barGroups: barGroups,
                alignment: BarChartAlignment.spaceAround,
                maxY: 100,
                minY: 0,
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget:
                          (value, meta) => Text(
                        '${value.toInt()}%',
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        int index = value.toInt();
                        if (index >= 0 && index < last7Days.length) {
                          return Text(
                            DateFormat(
                              'E',
                            ).format(DateTime.parse(last7Days[index])),
                            style: const TextStyle(fontSize: 10),
                          );
                        }
                        return const Text('');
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
                gridData: const FlGridData(show: true),
                borderData: FlBorderData(show: true),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendItem(Colors.green, 'Present'),
              const SizedBox(width: 16),
              _legendItem(Colors.orange, 'Late'),
              const SizedBox(width: 16),
              _legendItem(Colors.red, 'Absent'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRecentRecords(List<Map<String, dynamic>> records) {
    var recentRecords = List<Map<String, dynamic>>.from(records);
    recentRecords.sort((a, b) => b['date'].compareTo(a['date']));
    if (recentRecords.length > 5) recentRecords = recentRecords.sublist(0, 5);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE9EDF4)),
        boxShadow: [BoxShadow(color: const Color(0xFF18233A).withValues(alpha: .035), blurRadius: 14, offset: const Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Recent Attendance",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: recentRecords.length,
            separatorBuilder: (_, __) => const Divider(),
            itemBuilder: (context, index) {
              final record = recentRecords[index];
              final date = DateTime.parse(record['date']);
              final status = record['status'];
              final statusColor =
              status == 'Present'
                  ? Colors.green
                  : (status == 'Late' ? Colors.orange : Colors.red);
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: statusColor.withValues(alpha: 0.1),
                  child: Icon(
                    status == 'Present'
                        ? Icons.check_circle
                        : (status == 'Late' ? Icons.access_time : Icons.cancel),
                    color: statusColor,
                    size: 20,
                  ),
                ),
                title: Text(DateFormat('EEEE, dd MMM yyyy').format(date)),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _legendItem(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }

  Widget _buildFeesTab() {
    return StreamBuilder<QuerySnapshot>(
      stream:
      FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('student_fees')
          .where('studentId', isEqualTo: widget.studentId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        double total = 0;
        double paid = 0;
        List<Map<String, dynamic>> feesList = [];

        if (snapshot.hasData) {
          for (var doc in snapshot.data!.docs) {
            final f = doc.data() as Map<String, dynamic>;
            double amount = (f['amount'] ?? 0).toDouble();
            String status = f['status'] ?? 'pending';
            total += amount;
            if (status == 'paid') paid += amount;
            feesList.add({
              'amount': amount,
              'status': status,
              'dueDate': f['dueDate'],
              'feeType': f['feeType'] ?? 'Fee',
            });
          }
        }

        final pending = total - paid;
        final collectionRate = total > 0 ? (paid / total) * 100 : 0;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _statCard(
                      "Total",
                      "₹${total.toInt()}",
                      Colors.blue,
                      Icons.account_balance_wallet,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _statCard(
                      "Paid",
                      "₹${paid.toInt()}",
                      Colors.green,
                      Icons.check_circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _statCard(
                      "Pending",
                      "₹${pending.toInt()}",
                      Colors.red,
                      Icons.pending,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("Collection Rate"),
                        Text(
                          "${collectionRate.toStringAsFixed(1)}%",
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: (collectionRate / 100).toDouble(),
                      backgroundColor: Colors.grey.shade200,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Colors.green,
                      ),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (feesList.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Fee Details",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: feesList.length,
                        separatorBuilder: (_, __) => const Divider(),
                        itemBuilder: (context, index) {
                          final fee = feesList[index];
                          final isPaid = fee['status'] == 'paid';
                          String dueDateStr = "";
                          if (fee['dueDate'] != null) {
                            try {
                              if (fee['dueDate'] is Timestamp) {
                                dueDateStr = DateFormat('dd MMM yyyy').format(
                                  (fee['dueDate'] as Timestamp).toDate(),
                                );
                              } else if (fee['dueDate'] is String) {
                                dueDateStr = fee['dueDate'].toString();
                              }
                            } catch (e) {
                              dueDateStr = "";
                            }
                          }
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                              isPaid
                                  ? Colors.green.shade100
                                  : Colors.red.shade100,
                              child: Icon(
                                isPaid ? Icons.check : Icons.pending,
                                color: isPaid ? Colors.green : Colors.red,
                                size: 20,
                              ),
                            ),
                            title: Text(fee['feeType']),
                            subtitle:
                            dueDateStr.isNotEmpty
                                ? Text("Due: $dueDateStr")
                                : null,
                            trailing: Text(
                              "₹${fee['amount'].toInt()}",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isPaid ? Colors.green : Colors.red,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              if (feesList.isEmpty)
                Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Center(child: Text("No fee records found")),
                ),
            ],
          ),
        );
      },
    );
  }

  void _editStudent(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => StudentEditPage(
          schoolId: widget.schoolId,
          studentId: widget.studentId,
        ),
      ),
    ).then((_) => setState(() {}));
  }

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (_) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text("Delete Student"),
        content: const Text(
          "Are you sure you want to delete this student? This action cannot be undone.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('schools')
                  .doc(widget.schoolId)
                  .collection('students')
                  .doc(widget.studentId)
                  .delete();

              if (mounted) {
                Navigator.pop(context);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Student deleted successfully"),
                    backgroundColor: Colors.green,
                  ),
                );
              }
            },
            child: const Text("Delete"),
          ),
        ],
      ),
    );
  }
}

