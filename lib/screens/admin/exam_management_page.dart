import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:schoolprojectjan/services/notification_service.dart';

class ExamManagementPage extends StatefulWidget {
  final String schoolId;

  const ExamManagementPage({super.key, required this.schoolId});

  @override
  State<ExamManagementPage> createState() => _ExamManagementPageState();
}

class _ExamManagementPageState extends State<ExamManagementPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = false;

  final List<String> _months = [
    "January",
    "February",
    "March",
    "April",
    "May",
    "June",
    "July",
    "August",
    "September",
    "October",
    "November",
    "December",
  ];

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
    const navy = Color(0xFF14264D);
    const blue = Color(0xFF2856D8);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(
        automaticallyImplyLeading: true,
        toolbarHeight: 68,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: navy,
        surfaceTintColor: Colors.white,
        titleSpacing: 8,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Exam Management',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -0.3),
            ),
            SizedBox(height: 2),
            Text(
              'Manage exams, marks and results',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: Color(0xFF7A869A), fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Material(
                color: const Color(0xFFF1F4FA),
                borderRadius: BorderRadius.circular(12),
                child: IconButton(
                  tooltip: 'Export Results',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.file_download_outlined, size: 21),
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Export feature coming soon')),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Container(
              height: 54,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F4FA),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: const Color(0xFFE8EDF5)),
              ),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  color: navy,
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: const [
                    BoxShadow(color: Color(0x1A14264D), blurRadius: 6, offset: Offset(0, 2)),
                  ],
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                labelColor: Colors.white,
                unselectedLabelColor: const Color(0xFF68758D),
                labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                labelPadding: EdgeInsets.zero,
                tabs: const [
                  Tab(icon: Icon(Icons.assignment_outlined, size: 17), text: 'Exams'),
                  Tab(icon: Icon(Icons.edit_note_rounded, size: 18), text: 'Marks Entry'),
                  Tab(icon: Icon(Icons.query_stats_rounded, size: 17), text: 'Results'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [_buildExamsList(), _buildMarksEntry(), _buildResultsView()],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createExamDialog,
        backgroundColor: blue,
        foregroundColor: Colors.white,
        elevation: 3,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Create Exam', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }

  // ================= EXAMS LIST TAB =================
  Widget _buildExamsList() {
    return StreamBuilder<QuerySnapshot>(
      stream:
      FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('exams')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}"));
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.quiz_outlined, size: 80, color: Colors.grey),
                const SizedBox(height: 16),
                const Text(
                  "No Exams Created",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  "Tap the + button to create your first exam",
                  style: TextStyle(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              final exam = snapshot.data!.docs[index];
              final data = exam.data() as Map<String, dynamic>;
              return _buildExamCard(exam.id, data);
            },
          ),
        );
      },
    );
  }

  Widget _buildExamCard(String examId, Map<String, dynamic> data) {
    final progress = _calculateProgress(data).clamp(0.0, 1.0);
    final typeColor = _getExamTypeColor(data['examType']?.toString());
    final subjects = data['subjects'];
    final subjectCount = subjects is List ? subjects.length : 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE8EDF5)), boxShadow: const [BoxShadow(color: Color(0x080E2450), blurRadius: 18, offset: Offset(0, 6))]),
      child: InkWell(
        onTap: () => _viewExamDetails(examId, data),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6), decoration: BoxDecoration(color: typeColor.withValues(alpha: .10), borderRadius: BorderRadius.circular(30)), child: Text(data['examType']?.toString() ?? 'Exam', style: TextStyle(color: typeColor, fontWeight: FontWeight.w800, fontSize: 11))),
              const Spacer(),
              PopupMenuButton<String>(icon: const Icon(Icons.more_horiz, color: Color(0xFF68758D)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Edit exam')), PopupMenuItem(value: 'delete', child: Text('Delete exam'))], onSelected: (v) { if (v == 'edit') _editExam(examId, data); if (v == 'delete') _deleteExam(examId); }),
            ]),
            const SizedBox(height: 10),
            Text(data['examName']?.toString() ?? 'Unnamed Exam', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF172B4D))),
            const SizedBox(height: 13),
            Wrap(spacing: 16, runSpacing: 9, children: [
              _examMeta(Icons.calendar_month_outlined, '${_formatDate(data['startDate'])} – ${_formatDate(data['endDate'])}'),
              _examMeta(Icons.class_outlined, data['className']?.toString() ?? 'All Classes'),
              _examMeta(Icons.menu_book_outlined, '$subjectCount Subjects'),
            ]),
            const SizedBox(height: 18),
            Row(children: [const Text('Completion', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF52617A))), const Spacer(), Text('${(progress * 100).toInt()}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF2856D8)))]),
            const SizedBox(height: 8),
            ClipRRect(borderRadius: BorderRadius.circular(20), child: LinearProgressIndicator(value: progress, minHeight: 7, backgroundColor: const Color(0xFFEDF1F7), valueColor: const AlwaysStoppedAnimation(Color(0xFF2856D8)))),
            const SizedBox(height: 8),
            Text('${data['marksEntered'] ?? 0} of ${data['totalMarks'] ?? subjectCount} subjects completed', style: const TextStyle(fontSize: 11, color: Color(0xFF7B879B))),
          ]),
        ),
      ),
    );
  }

  Widget _examMeta(IconData icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: const Color(0xFF7B879B)), const SizedBox(width: 6), Text(text, style: const TextStyle(fontSize: 11, color: Color(0xFF68758D), fontWeight: FontWeight.w500))]);
  // ================= MARKS ENTRY TAB =================
  Widget _buildMarksEntry() {
    return StreamBuilder<QuerySnapshot>(
      stream:
      FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('exams')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}"));
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final exams = snapshot.data?.docs ?? [];

        if (exams.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.edit_note, size: 80, color: Colors.grey),
                const SizedBox(height: 16),
                const Text(
                  "No Exams Created",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  "Create an exam first to enter marks",
                  style: TextStyle(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: exams.length,
            itemBuilder: (context, index) {
              final exam = exams[index];
              final data = exam.data() as Map<String, dynamic>;
              return _buildMarksEntryCard(exam.id, data);
            },
          ),
        );
      },
    );
  }

  Widget _buildMarksEntryCard(String examId, Map<String, dynamic> data) {
    final rawSubjects = data['subjects'];
    final subjects = rawSubjects is List ? List<String>.from(rawSubjects) : <String>[];
    final rawMax = data['maxMarks'];
    final maxMarks = rawMax is List ? rawMax.map<int>((e) => e is num ? e.toInt() : 0).toList() : <int>[];
    return Container(
      margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE8EDF5)), boxShadow: const [BoxShadow(color: Color(0x080E2450), blurRadius: 18, offset: Offset(0, 6))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(data['examName']?.toString() ?? 'Unnamed Exam', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF172B4D))),
        const SizedBox(height: 5), Text('${data['className'] ?? 'Class'}  •  ${data['examType'] ?? 'Exam'}', style: const TextStyle(color: Color(0xFF7B879B), fontSize: 12)),
        const Divider(height: 26, color: Color(0xFFEEF1F6)),
        if (subjects.isEmpty) const Text('No subjects configured for this exam.', style: TextStyle(color: Color(0xFF7B879B))),
        ...List.generate(subjects.length, (index) {
          final completed = (data['completedSubjects'] is List) && (data['completedSubjects'] as List).contains(subjects[index]);
          final maximum = index < maxMarks.length ? maxMarks[index] : 0;
          return Padding(padding: const EdgeInsets.only(bottom: 9), child: Row(children: [
            Container(width: 38, height: 38, decoration: BoxDecoration(color: completed ? const Color(0xFFE8F7EF) : const Color(0xFFEEF3FF), borderRadius: BorderRadius.circular(12)), child: Icon(completed ? Icons.check_rounded : Icons.edit_note_rounded, color: completed ? const Color(0xFF159653) : const Color(0xFF2856D8))),
            const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(subjects[index], style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF263653))), const SizedBox(height: 3), Text('Maximum $maximum marks', style: const TextStyle(fontSize: 11, color: Color(0xFF8994A7)))])),
            OutlinedButton(onPressed: maximum > 0 ? () => _enterMarks(examId, data, subjects[index], maximum, index) : null, style: OutlinedButton.styleFrom(foregroundColor: completed ? const Color(0xFF159653) : const Color(0xFF2856D8), side: BorderSide(color: completed ? const Color(0xFFB8E5CC) : const Color(0xFFD5DFFF)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))), child: Text(completed ? 'Edit' : 'Enter')),
          ]));
        }),
      ]),
    );
  }

  // ================= RESULTS VIEW TAB =================
  Widget _buildResultsView() {
    return StreamBuilder<QuerySnapshot>(
      stream:
      FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('exams')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}"));
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final exams = snapshot.data?.docs ?? [];

        if (exams.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.assessment, size: 80, color: Colors.grey),
                const SizedBox(height: 16),
                const Text(
                  "No Results Available",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  "Complete marks entry to generate results",
                  style: TextStyle(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async => setState(() {}),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: exams.length,
            itemBuilder: (context, index) {
              final exam = exams[index];
              final data = exam.data() as Map<String, dynamic>;
              return _buildResultCard(exam.id, data);
            },
          ),
        );
      },
    );
  }

  Widget _buildResultCard(String examId, Map<String, dynamic> data) {
    final progress = _calculateProgress(data);
    final isComplete = progress >= 1.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: _cardDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // FIXED: Row with proper constraints
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data['examName'] ?? 'Unnamed Exam',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "${data['className'] ?? 'Class'} • ${data['examType'] ?? 'Exam'}",
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // FIXED: Wrapped status container in Flexible
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isComplete ? Colors.green : Colors.orange,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isComplete ? "Published" : "In Progress",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(
                isComplete ? Colors.green : Colors.blue,
              ),
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "${(progress * 100).toInt()}% Complete",
                  style: const TextStyle(fontSize: 12),
                ),
                if (isComplete)
                  ElevatedButton.icon(
                    onPressed: () => _viewFullResults(examId, data),
                    icon: const Icon(Icons.visibility, size: 18),
                    label: const Text("View Results"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
  // ================= RESULT DETAILS PAGE =================
  void _viewFullResults(String examId, Map<String, dynamic> examData) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => ExamResultDetailsPage(
          schoolId: widget.schoolId,
          examId: examId,
          examData: examData,
        ),
      ),
    );
  }

  // ================= FIXED DIALOGS WITH WORKING CLASS SELECTION =================
  void _createExamDialog() {
    final formKey = GlobalKey<FormState>();
    String examName = '';
    String examType = 'Mid-term';
    String className = '';
    List<String> subjects = [];
    List<int> maxMarks = [];
    int selectedMonth = DateTime.now().month;
    int selectedYear = DateTime.now().year;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text("Create New Exam"),
            content: SizedBox(
              width: MediaQuery.of(context).size.width * 0.9,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: "Exam Name",
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.quiz),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        ),
                        onSaved: (value) => examName = value!,
                        validator: (value) => value?.isEmpty == true ? "Required" : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: examType,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: "Exam Type",
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.category),
                          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        ),
                        items: const [
                          DropdownMenuItem(value: "Mid-term", child: Text("Mid-term")),
                          DropdownMenuItem(value: "Final", child: Text("Final")),
                          DropdownMenuItem(value: "Unit Test", child: Text("Unit Test")),
                          DropdownMenuItem(value: "Weekly Test", child: Text("Weekly Test")),
                        ],
                        onChanged: (value) => setState(() => examType = value!),
                      ),
                      const SizedBox(height: 12),
                      // FIXED: Class Dropdown with proper width constraints
                      Container(
                        constraints: const BoxConstraints(minHeight: 70),
                        child: FutureBuilder<QuerySnapshot>(
                          future: FirebaseFirestore.instance
                              .collection('schools')
                              .doc(widget.schoolId)
                              .collection('classes')
                              .get(),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return DropdownButtonFormField<String>(
                                items: [],
                                onChanged: null,
                                decoration: InputDecoration(
                                  labelText: "Class",
                                  border: OutlineInputBorder(),
                                  prefixIcon: Icon(Icons.class_),
                                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                                hint: Text("Loading classes..."),
                              );
                            }

                            if (snapshot.hasError || !snapshot.hasData || snapshot.data!.docs.isEmpty) {
                              return Column(
                                children: [
                                  DropdownButtonFormField<String>(
                                    items: [],
                                    onChanged: null,
                                    decoration: InputDecoration(
                                      labelText: "Class",
                                      border: OutlineInputBorder(),
                                      prefixIcon: Icon(Icons.class_),
                                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                    ),
                                    hint: Text("No classes available"),
                                  ),
                                  const SizedBox(height: 8),
                                  TextButton.icon(
                                    onPressed: () {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text("Please create classes in Class Management section first"),
                                          backgroundColor: Colors.orange,
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.add, size: 16),
                                    label: const Text("Create Class First", style: TextStyle(fontSize: 12)),
                                  ),
                                ],
                              );
                            }

                            final classes = snapshot.data!.docs;
                            final classNames = classes.map((doc) {
                              final data = doc.data() as Map<String, dynamic>;
                              return data['class'] ?? data['className'] ?? '';
                            }).where((name) => name.isNotEmpty).toList();

                            return DropdownButtonFormField<String>(
                              value: className.isEmpty ? null : className,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: "Select Class",
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.class_),
                                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              ),
                              items: [
                                const DropdownMenuItem<String>(value: null, child: Text("Select Class")),
                                ...classNames.map((name) {
                                  return DropdownMenuItem<String>(
                                    value: name,
                                    child: Text(name),
                                  );
                                }).toList(),
                              ],
                              onChanged: (value) => setState(() => className = value!),
                              validator: (value) => value == null ? "Please select a class" : null,
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      // FIXED: Month and Year Row with proper container constraints
                      Container(
                        constraints: const BoxConstraints(minHeight: 70),
                        child: Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                value: selectedMonth,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: "Month",
                                  border: OutlineInputBorder(),
                                  prefixIcon: Icon(Icons.calendar_month),
                                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                                items: List.generate(12, (i) {
                                  return DropdownMenuItem<int>(
                                    value: i + 1,
                                    child: Container(
                                      constraints: const BoxConstraints(maxWidth: 100),
                                      child: Text(
                                        _months[i],
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  );
                                }),
                                onChanged: (v) => setState(() => selectedMonth = v!),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                value: selectedYear,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: "Year",
                                  border: OutlineInputBorder(),
                                  prefixIcon: Icon(Icons.calendar_today),
                                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                                items: [
                                  for (int i = -2; i <= 3; i++)
                                    DropdownMenuItem<int>(
                                      value: DateTime.now().year + i,
                                      child: Text((DateTime.now().year + i).toString()),
                                    ),
                                ],
                                onChanged: (v) => setState(() => selectedYear = v!),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: () => _addSubjectsDialog(setState, subjects, maxMarks),
                        icon: const Icon(Icons.add),
                        label: const Text("Add Subjects"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                        ),
                      ),
                      if (subjects.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            children: List.generate(subjects.length, (index) {
                              return ListTile(
                                title: Text(subjects[index]),
                                subtitle: Text("Max Marks: ${maxMarks[index]}"),
                                trailing: IconButton(
                                  icon: const Icon(Icons.remove_circle, color: Colors.red),
                                  onPressed: () {
                                    setState(() {
                                      subjects.removeAt(index);
                                      maxMarks.removeAt(index);
                                    });
                                  },
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (formKey.currentState!.validate()) {
                    formKey.currentState!.save();
                    if (subjects.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("Please add at least one subject")),
                      );
                      return;
                    }
                    final startDate = DateTime(selectedYear, selectedMonth, 1);
                    final lastDay = DateTime(selectedYear, selectedMonth + 1, 0);
                    final endDate = DateTime(selectedYear, selectedMonth, lastDay.day);

                    await _saveExam(
                      examName, examType, className, startDate, endDate, subjects, maxMarks,
                    );
                    if (mounted) {
                      Navigator.pop(context);
                    }
                  }
                },
                child: const Text("Create"),
              ),
            ],
          );
        },
      ),
    );
  }
  void _addSubjectsDialog(
      StateSetter setState,
      List<String> subjects,
      List<int> maxMarks,
      ) {
    final subjectController = TextEditingController();
    final marksController = TextEditingController();

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text("Add Subject"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: subjectController,
              decoration: const InputDecoration(
                labelText: "Subject Name",
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: marksController,
              decoration: const InputDecoration(
                labelText: "Max Marks",
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
              ),
              keyboardType: TextInputType.number,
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
              if (subjectController.text.isNotEmpty &&
                  marksController.text.isNotEmpty) {
                setState(() {
                  subjects.add(subjectController.text);
                  maxMarks.add(int.parse(marksController.text));
                });
                Navigator.pop(context);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      "Please enter both subject name and max marks",
                    ),
                    backgroundColor: Colors.orange,
                  ),
                );
              }
            },
            child: const Text("Add"),
          ),
        ],
      ),
    );
  }

  // ================= DATABASE OPERATIONS =================
  Future<void> _saveExam(
      String name,
      String type,
      String className,
      DateTime startDate,
      DateTime endDate,
      List<String> subjects,
      List<int> maxMarks,
      ) async {
    setState(() => _isLoading = true);

    final examData = {
      'examName': name,
      'examType': type,
      'className': className,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'subjects': subjects,
      'maxMarks': maxMarks,
      'status': 'active',
      'marksEntered': 0,
      'completedSubjects': [],
      'totalMarks': subjects.length,
      'createdAt': FieldValue.serverTimestamp(),
    };

    final examRef = await FirebaseFirestore.instance
        .collection('schools')
        .doc(widget.schoolId)
        .collection('exams')
        .add(examData);

    // =============================================
    // SEND EXAM SCHEDULE NOTIFICATION TO PARENTS
    // =============================================
    await _sendExamScheduleNotification(examRef.id, name, type, className, startDate, endDate);

    setState(() => _isLoading = false);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Exam created successfully"),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

// New method to send exam schedule notification
  Future<void> _sendExamScheduleNotification(
      String examId,
      String examName,
      String examType,
      String className,
      DateTime startDate,
      DateTime endDate,
      ) async {
    try {
      // Get all students in the class
      final studentsSnapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .where('class', isEqualTo: className)
          .get();

      final Set<String> parentUids = {};
      for (var student in studentsSnapshot.docs) {
        final parentUid = student.data()['parentUid'];
        if (parentUid != null && parentUid.isNotEmpty) {
          parentUids.add(parentUid);
        }
      }

      final startDateFormatted = DateFormat('dd MMM yyyy').format(startDate);
      final endDateFormatted = DateFormat('dd MMM yyyy').format(endDate);

      final notificationTitle = "📝 New Exam Scheduled";
      final notificationBody = "$examName ($examType) from $startDateFormatted to $endDateFormatted";

      for (var parentUid in parentUids) {
        await NotificationService.sendToUser(
          userId: parentUid,
          title: notificationTitle,
          body: notificationBody,
          type: 'exam',
          data: {
            'examId': examId,
            'examName': examName,
            'examType': examType,
            'className': className,
            'startDate': startDate.toIso8601String(),
            'endDate': endDate.toIso8601String(),
          },
        );
      }

      print('✅ Exam schedule notifications sent to ${parentUids.length} parents');

    } catch (e) {
      print('Error sending exam schedule notifications: $e');
    }
  }


  Future<void> _deleteExam(String examId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text("Delete Exam"),
        content: const Text(
          "Are you sure you want to delete this exam? This action cannot be undone.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text("Delete"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await FirebaseFirestore.instance
            .collection('schools')
            .doc(widget.schoolId)
            .collection('exams')
            .doc(examId)
            .delete();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Exam deleted successfully"),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Error deleting exam: $e"),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  void _enterMarks(
      String examId,
      Map<String, dynamic> examData,
      String subject,
      int maxMarks,
      int subjectIndex,
      ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => MarksEntryPage(
          schoolId: widget.schoolId,
          examId: examId,
          examData: examData,
          subject: subject,
          maxMarks: maxMarks,
          subjectIndex: subjectIndex,
        ),
      ),
    ).then((_) => setState(() {}));
  }

  // ================= HELPER METHODS =================
  double _calculateProgress(Map<String, dynamic> data) {
    final entered = (data['marksEntered'] ?? 0).toDouble();
    final total = (data['totalMarks'] ?? 1).toDouble();
    if (total <= 0) return 0.0;
    return (entered / total).clamp(0.0, 1.0);
  }

  String _formatDate(dynamic date) {
    if (date == null) return 'N/A';
    if (date is Timestamp) {
      return DateFormat('MMM dd, yyyy').format(date.toDate());
    }
    return date.toString();
  }

  Color _getExamTypeColor(String? type) {
    switch (type) {
      case 'Mid-term':
        return Colors.blue;
      case 'Final':
        return Colors.red;
      case 'Unit Test':
        return Colors.green;
      default:
        return Colors.orange;
    }
  }

  void _viewExamDetails(String examId, Map<String, dynamic> data) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Text(data['examName'] ?? 'Exam Details'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _infoRow("Exam Type", data['examType'] ?? 'N/A'),
              _infoRow("Class", data['className'] ?? 'N/A'),
              _infoRow("Start Date", _formatDate(data['startDate'])),
              _infoRow("End Date", _formatDate(data['endDate'])),
              const Divider(),
              const Text(
                "Subjects:",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...List.generate(data['subjects']?.length ?? 0, (index) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Text("• ${data['subjects'][index]}"),
                      const Spacer(),
                      Text("Max: ${data['maxMarks'][index]}"),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Close"),
          ),
        ],
      ),
    );
  }

  void _editExam(String examId, Map<String, dynamic> data) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Edit feature coming soon")));
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Text(": $value"),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration() => BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFE8EDF5)), boxShadow: const [BoxShadow(color: Color(0x080E2450), blurRadius: 18, offset: Offset(0, 6))]);
}

// ================= MARKS ENTRY PAGE =================
class MarksEntryPage extends StatefulWidget {
  final String schoolId;
  final String examId;
  final Map<String, dynamic> examData;
  final String subject;
  final int maxMarks;
  final int subjectIndex;

  const MarksEntryPage({
    super.key,
    required this.schoolId,
    required this.examId,
    required this.examData,
    required this.subject,
    required this.maxMarks,
    required this.subjectIndex,
  });

  @override
  State<MarksEntryPage> createState() => _MarksEntryPageState();
}

class _MarksEntryPageState extends State<MarksEntryPage> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, String> _remarks = {};
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    for (var controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final studentsSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .where('class', isEqualTo: widget.examData['className'])
          .get();

      if (studentsSnapshot.docs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("No students found in this class"),
            backgroundColor: Colors.orange,
          ),
        );
        setState(() => _isLoading = false);
        return;
      }

      final marksSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('exams')
          .doc(widget.examId)
          .collection('marks')
          .where('subject', isEqualTo: widget.subject)
          .get();

      for (var student in studentsSnapshot.docs) {
        final studentId = student.id;
        _controllers[studentId] = TextEditingController();

        final existingMark = marksSnapshot.docs.firstWhere(
              (doc) => doc.id == studentId,
          orElse: () => null as dynamic,
        );

        if (existingMark != null) {
          final markData = existingMark.data() as Map<String, dynamic>;
          _controllers[studentId]?.text = markData['marks']?.toString() ?? '';
          _remarks[studentId] = markData['remark'] ?? '';
        }
      }

      setState(() => _isLoading = false);
    } catch (e) {
      debugPrint('Error loading data: $e');
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error loading data: $e"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(backgroundColor: Colors.white, foregroundColor: const Color(0xFF172B4D), elevation: 0, title: Text('Marks • ${widget.subject}', style: const TextStyle(fontWeight: FontWeight.w800)), actions: [IconButton(onPressed: _isSaving ? null : _saveMarks, icon: const Icon(Icons.save_outlined), tooltip: 'Save marks')]),
      body: _isLoading ? const Center(child: CircularProgressIndicator()) : StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('schools').doc(widget.schoolId).collection('students').where('class', isEqualTo: widget.examData['className']).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError) return Center(child: Text('Unable to load students: ${snapshot.error}'));
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(child: Text('No students found in this class'));
          final students = snapshot.data!.docs;
          return RefreshIndicator(onRefresh: _loadData, child: ListView(padding: const EdgeInsets.fromLTRB(16, 18, 16, 110), children: [
            Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF172B4D), Color(0xFF2856D8)]), borderRadius: BorderRadius.circular(20)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(widget.examData['examName']?.toString() ?? 'Exam', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)), const SizedBox(height: 5), Text('${widget.examData['className'] ?? 'Class'}  •  ${students.length} students', style: const TextStyle(color: Colors.white70)), const SizedBox(height: 14), Text('${widget.subject}  |  Maximum ${widget.maxMarks} marks', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))]),),
            const SizedBox(height: 16),
            ...students.map((student) {
              final data = student.data() as Map<String, dynamic>; final id = student.id;
              return Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE8EDF5))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [CircleAvatar(backgroundColor: const Color(0xFFEEF3FF), foregroundColor: const Color(0xFF2856D8), child: Text(data['rollNo']?.toString() ?? '?', style: const TextStyle(fontWeight: FontWeight.w800))), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(data['name']?.toString() ?? 'Unknown student', style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF263653))), Text('Roll No: ${data['rollNo'] ?? 'N/A'}', style: const TextStyle(fontSize: 11, color: Color(0xFF8994A7)))]))]),
                const SizedBox(height: 14),
                TextField(controller: _controllers[id], keyboardType: const TextInputType.numberWithOptions(decimal: false), decoration: InputDecoration(labelText: 'Marks obtained', suffixText: '/ ${widget.maxMarks}', filled: true, fillColor: const Color(0xFFF8FAFD), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE5EAF2))), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE5EAF2))))),
                const SizedBox(height: 10),
                TextFormField(initialValue: _remarks[id] ?? '', onChanged: (v) => _remarks[id] = v, decoration: InputDecoration(labelText: 'Remarks (optional)', filled: true, fillColor: const Color(0xFFF8FAFD), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE5EAF2))), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE5EAF2))))),
              ]));
            }),
          ]));
        },
      ),
      bottomNavigationBar: SafeArea(child: Padding(padding: const EdgeInsets.all(16), child: SizedBox(height: 52, child: ElevatedButton.icon(onPressed: _isSaving ? null : _saveMarks, icon: _isSaving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save_rounded), label: Text(_isSaving ? 'Saving marks...' : 'Save All Marks'), style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2856D8), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))))))),
    );
  }

  Future<void> _saveMarks() async {
    setState(() => _isSaving = true);

    try {
      final batch = FirebaseFirestore.instance.batch();
      final List<Map<String, dynamic>> savedMarks = [];

      for (var entry in _controllers.entries) {
        final studentId = entry.key;
        final marksText = entry.value.text.trim();

        if (marksText.isEmpty) continue;

        final marks = int.tryParse(marksText);
        if (marks == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Invalid marks for student"),
              backgroundColor: Colors.orange,
            ),
          );
          continue;
        }

        final percentage = (marks / widget.maxMarks) * 100;
        final grade = _calculateGrade(percentage);

        final marksRef = FirebaseFirestore.instance
            .collection('schools')
            .doc(widget.schoolId)
            .collection('exams')
            .doc(widget.examId)
            .collection('marks')
            .doc(studentId);

        batch.set(marksRef, {
          'subject': widget.subject,
          'marks': marks,
          'maxMarks': widget.maxMarks,
          'percentage': percentage,
          'grade': grade,
          'remark': _remarks[studentId] ?? '',
          'updatedAt': FieldValue.serverTimestamp(),
        });

        savedMarks.add({
          'studentId': studentId,
          'marks': marks,
          'percentage': percentage,
          'grade': grade,
        });
      }

      await batch.commit();

      final examRef = FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('exams')
          .doc(widget.examId);

      final examDoc = await examRef.get();
      List<String> completedSubjects = List.from(
        examDoc.data()?['completedSubjects'] ?? [],
      );

      bool isNewSubject = !completedSubjects.contains(widget.subject);
      if (isNewSubject) {
        completedSubjects.add(widget.subject);
        await examRef.update({
          'completedSubjects': completedSubjects,
          'marksEntered': completedSubjects.length,
        });
      }

      // =============================================
      // CHECK IF ALL SUBJECTS ARE COMPLETED AND SEND NOTIFICATIONS
      // =============================================
      final totalSubjects = examDoc.data()?['totalMarks'] ?? 0;
      final allSubjectsCompleted = completedSubjects.length >= totalSubjects;

      if (allSubjectsCompleted && isNewSubject) {
        // All subjects are now complete - send result notifications to parents
        await _sendResultNotifications(examRef, savedMarks);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Marks saved successfully"),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
      }
    } finally {
      setState(() => _isSaving = false);
    }
  }

// New method to send result notifications
  Future<void> _sendResultNotifications(DocumentReference examRef, List<Map<String, dynamic>> savedMarks) async {
    try {
      final examDoc = await examRef.get();
      final examData = examDoc.data() as Map<String, dynamic>;
      final examName = examData['examName'] ?? 'Exam';
      final className = examData['className'] ?? '';

      // Get all students in the class
      final studentsSnapshot = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .where('class', isEqualTo: className)
          .get();

      // Create a map of studentId to student data
      final Map<String, Map<String, dynamic>> studentMap = {};
      for (var student in studentsSnapshot.docs) {
        final studentData = student.data();
        studentMap[student.id] = {
          'name': studentData['name'] ?? 'Student',
          'parentUid': studentData['parentUid'],
          'rollNo': studentData['rollNo'] ?? '',
        };
      }

      // Get all marks for this exam to calculate overall results
      final allMarksSnapshot = await examRef.collection('marks').get();

      // Group marks by student
      final Map<String, Map<String, dynamic>> studentMarksMap = {};
      for (var markDoc in allMarksSnapshot.docs) {
        final markData = markDoc.data();
        final studentId = markDoc.id;
        final subject = markData['subject'];
        final marks = markData['marks'];
        final maxMarks = markData['maxMarks'];

        if (!studentMarksMap.containsKey(studentId)) {
          studentMarksMap[studentId] = {'totalObtained': 0, 'totalMax': 0, 'subjects': {}};
        }

        studentMarksMap[studentId]!['totalObtained'] += marks;
        studentMarksMap[studentId]!['totalMax'] += maxMarks;
        studentMarksMap[studentId]!['subjects'][subject] = marks;
      }

      // Send notification to each parent
      int notificationCount = 0;
      for (var entry in studentMarksMap.entries) {
        final studentId = entry.key;
        final marksData = entry.value;
        final studentInfo = studentMap[studentId];
        final parentUid = studentInfo?['parentUid'];
        final studentName = studentInfo?['name'] ?? 'Student';

        if (parentUid != null && parentUid.isNotEmpty) {
          final totalObtained = marksData['totalObtained'];
          final totalMax = marksData['totalMax'];
          final percentage = totalMax > 0 ? (totalObtained / totalMax) * 100 : 0;
          final grade = _calculateGrade(percentage);

          final notificationTitle = "📊 Exam Results Published";
          final notificationBody = "$examName: $studentName scored ${percentage.toStringAsFixed(1)}% ($grade)";

          await NotificationService.sendToUser(
            userId: parentUid,
            title: notificationTitle,
            body: notificationBody,
            type: 'result',
            data: {
              'examId': widget.examId,
              'examName': examName,
              'studentId': studentId,
              'studentName': studentName,
              'percentage': percentage,
              'grade': grade,
              'totalObtained': totalObtained,
              'totalMax': totalMax,
            },
          );

          // Also create in-app notification
          await FirebaseFirestore.instance
              .collection('schools')
              .doc(widget.schoolId)
              .collection('notifications')
              .add({
            'studentId': studentId,
            'title': notificationTitle,
            'message': notificationBody,
            'type': 'result',
            'isRead': false,
            'createdAt': FieldValue.serverTimestamp(),
            'deletedFor': [],
            'additionalData': {
              'examId': widget.examId,
              'examName': examName,
              'percentage': percentage,
              'grade': grade,
            },
          });

          notificationCount++;
        }
      }

      print('✅ Result notifications sent to $notificationCount parents');

    } catch (e) {
      print('Error sending result notifications: $e');
    }
  }

  String _calculateGrade(double percentage) {
    if (percentage >= 90) return 'A+';
    if (percentage >= 80) return 'A';
    if (percentage >= 70) return 'B';
    if (percentage >= 60) return 'C';
    if (percentage >= 50) return 'D';
    return 'F';
  }
}

// ================= EXAM RESULT DETAILS PAGE =================
class ExamResultDetailsPage extends StatefulWidget {
  final String schoolId;
  final String examId;
  final Map<String, dynamic> examData;

  const ExamResultDetailsPage({
    super.key,
    required this.schoolId,
    required this.examId,
    required this.examData,
  });

  @override
  State<ExamResultDetailsPage> createState() => _ExamResultDetailsPageState();
}

class _ExamResultDetailsPageState extends State<ExamResultDetailsPage> {
  List<Map<String, dynamic>> _results = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadResults();
  }

  Future<void> _loadResults() async {
    try {
      final studentsSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .where('class', isEqualTo: widget.examData['className'])
          .get();

      final marksSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('exams')
          .doc(widget.examId)
          .collection('marks')
          .get();

      final subjects = List<String>.from(widget.examData['subjects'] ?? []);
      final maxMarksRaw = widget.examData['maxMarks'] ?? [];
      final List<int> maxMarks =
      maxMarksRaw.map<int>((e) => (e as num).toInt()).toList();

      List<Map<String, dynamic>> results = [];

      for (var student in studentsSnapshot.docs) {
        final studentData = student.data();
        final studentId = student.id;

        Map<String, dynamic> subjectMarks = {};
        int totalObtained = 0;
        int totalMax = 0;

        for (int i = 0; i < subjects.length; i++) {
          final subject = subjects[i];
          final maxMark = maxMarks[i];

          Map<String, dynamic>? markData;
          for (var doc in marksSnapshot.docs) {
            final docData = doc.data() as Map<String, dynamic>;
            if (doc.id == studentId && docData['subject'] == subject) {
              markData = docData;
              break;
            }
          }

          int obtained = 0;
          String grade = 'N/A';

          if (markData != null) {
            obtained = (markData['marks'] ?? 0) as int;
            grade = markData['grade'] ?? 'N/A';
            totalObtained += obtained;
            totalMax += maxMark;
          }

          final double percentage =
          maxMark > 0 ? (obtained / maxMark) * 100 : 0.0;

          subjectMarks[subject] = {
            'obtained': obtained,
            'max': maxMark,
            'percentage': percentage,
            'grade': grade,
          };
        }

        final double overallPercentage =
        totalMax > 0 ? (totalObtained / totalMax) * 100 : 0.0;
        final String overallGrade = _calculateGrade(overallPercentage);

        results.add({
          'studentId': studentId,
          'name': studentData['name'] ?? 'Unknown',
          'rollNo': studentData['rollNo'] ?? '',
          'subjectMarks': subjectMarks,
          'totalObtained': totalObtained,
          'totalMax': totalMax,
          'overallPercentage': overallPercentage,
          'overallGrade': overallGrade,
        });
      }

      results.sort(
            (a, b) => (b['overallPercentage'] as double).compareTo(
          a['overallPercentage'] as double,
        ),
      );

      setState(() {
        _results = results;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading results: $e');
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error loading results: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _calculateGrade(double percentage) {
    if (percentage >= 90) return 'A+';
    if (percentage >= 80) return 'A';
    if (percentage >= 70) return 'B';
    if (percentage >= 60) return 'C';
    if (percentage >= 50) return 'D';
    return 'F';
  }

  Future<void> _exportPDF() async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        header:
            (context) => pw.Column(
          children: [
            pw.Text(
              'Exam Results - ${widget.examData['examName']}',
              style: pw.TextStyle(
                fontSize: 24,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Text(
              '${widget.examData['className']} • ${widget.examData['examType']}',
              style: pw.TextStyle(fontSize: 14),
            ),
            pw.Divider(),
          ],
        ),
        build:
            (context) => [
          pw.SizedBox(height: 20),
          pw.Text(
            'Result Summary',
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
                  _pdfHeaderCell('Rank'),
                  _pdfHeaderCell('Roll No'),
                  _pdfHeaderCell('Student Name'),
                  _pdfHeaderCell('Total'),
                  _pdfHeaderCell('Percentage'),
                  _pdfHeaderCell('Grade'),
                ],
              ),
              ..._results.asMap().entries.map((entry) {
                final index = entry.key;
                final result = entry.value;
                return pw.TableRow(
                  children: [
                    _pdfCell('${index + 1}'),
                    _pdfCell(result['rollNo'].toString()),
                    _pdfCell(result['name']),
                    _pdfCell(
                      '${result['totalObtained']}/${result['totalMax']}',
                    ),
                    _pdfCell(
                      '${(result['overallPercentage'] as double).toStringAsFixed(1)}%',
                    ),
                    _pdfCell(result['overallGrade']),
                  ],
                );
              }).toList(),
            ],
          ),
        ],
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
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: Text("Results - ${widget.examData['examName']}"),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: _exportPDF,
            tooltip: "Export PDF",
          ),
        ],
      ),
      body:
      _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _results.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.assessment, size: 80, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              "No results available",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      )
          : RefreshIndicator(
        onRefresh: _loadResults,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _results.length,
          itemBuilder: (context, index) {
            final result = _results[index];
            final rank = index + 1;
            final percentage = result['overallPercentage'] as double;

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: ExpansionTile(
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color:
                    rank <= 3
                        ? Colors.amber.shade100
                        : Colors.blue.shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Center(
                    child: Text(
                      rank.toString(),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color:
                        rank <= 3
                            ? Colors.amber.shade800
                            : Colors.blue,
                      ),
                    ),
                  ),
                ),
                title: Text(
                  result['name'],
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text("Roll No: ${result['rollNo']}"),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: percentage >= 60 ? Colors.green : Colors.red,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    result['overallGrade'],
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment:
                            MainAxisAlignment.spaceAround,
                            children: [
                              _statItem(
                                "Total",
                                "${result['totalObtained']}/${result['totalMax']}",
                              ),
                              _statItem(
                                "Percentage",
                                "${percentage.toStringAsFixed(1)}%",
                              ),
                              _statItem(
                                "Grade",
                                result['overallGrade'],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          "Subject-wise Marks",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        ...List.generate(
                          (result['subjectMarks'] as Map).keys.length,
                              (subIndex) {
                            final subject = (result['subjectMarks']
                            as Map)
                                .keys
                                .elementAt(subIndex);
                            final marks =
                            result['subjectMarks'][subject];
                            final percentage =
                            marks['percentage'] as double;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color:
                                percentage >= 60
                                    ? Colors.green.shade50
                                    : Colors.red.shade50,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      subject,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    "${marks['obtained']}/${marks['max']}",
                                  ),
                                  const SizedBox(width: 16),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                      percentage >= 60
                                          ? Colors.green
                                          : Colors.red,
                                      borderRadius:
                                      BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      marks['grade'],
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _statItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }
}
