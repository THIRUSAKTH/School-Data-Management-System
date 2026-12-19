import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:schoolprojectjan/app_config.dart';
import 'package:schoolprojectjan/services/notification_service.dart';

class AdminFeeUploadPage extends StatefulWidget {
  final String schoolId;

  const AdminFeeUploadPage({super.key, required this.schoolId});

  @override
  State<AdminFeeUploadPage> createState() => _AdminFeeUploadPageState();
}

class _AdminFeeUploadPageState extends State<AdminFeeUploadPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _individualAmountController =
  TextEditingController();
  final TextEditingController _discountController = TextEditingController();
  final TextEditingController _remarksController = TextEditingController();

  String _selectedClass = "";
  String _selectedSection = "NA";

  // Keep class and section choices consistent with Create Class / Add Student.
  // Class records are stored in schools/{schoolId}/classes.
  List<String> _availableClasses = [];
  final Map<String, List<String>> _classSections = {};
  List<String> _availableSections = [];
  bool _isLoadingClasses = true;

  bool get _selectedClassHasSections =>
      _availableSections.isNotEmpty &&
          !_availableSections.every((section) => section.toUpperCase() == "NA");

  String get _selectedSectionValue =>
      _selectedClassHasSections ? _selectedSection : "NA";
  String _selectedFeeType = "Tuition Fee";
  DateTime? _dueDate;
  bool _isRecurring = false;
  String _recurringPeriod = "Monthly";
  double _lateFee = 0;
  double _bulkDiscount = 0;

  int _studentCount = 0;
  double _totalAmount = 0;
  bool _isLoading = false;

  // Individual fee adjustment
  String? _selectedStudentId;
  String? _selectedStudentName;
  List<Map<String, dynamic>> _studentsInClass = [];

  final List<String> _feeTypes = [
    "Tuition Fee",
    "Exam Fee",
    "Transport Fee",
    "Library Fee",
    "Sports Fee",
    "Development Fee",
    "Activity Fee",
    "Other",
  ];

  final List<String> _recurringPeriods = [
    "Monthly",
    "Quarterly",
    "Half-Yearly",
    "Yearly",
  ];

  final List<String> _adjustmentTypes = [
    "Discount",
    "Concession",
    "Scholarship",
    "Fine",
    "Late Fee",
    "Other",
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAvailableClasses();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _amountController.dispose();
    _descriptionController.dispose();
    _individualAmountController.dispose();
    _discountController.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _loadAvailableClasses() async {
    if (!mounted) return;
    setState(() => _isLoadingClasses = true);

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection("schools")
          .doc(widget.schoolId)
          .collection("classes")
          .get();

      final Map<String, Set<String>> classSections = {};

      for (final doc in snapshot.docs) {
        final data = doc.data();
        final className = (data["class"] ??
            data["className"] ??
            data["name"] ??
            "")
            .toString()
            .trim();

        if (className.isEmpty) continue;

        final section = (data["section"] ?? "NA")
            .toString()
            .trim()
            .toUpperCase();

        classSections.putIfAbsent(className, () => <String>{}).add(
          section.isEmpty ? "NA" : section,
        );
      }

      if (!mounted) return;

      final sortedClasses = classSections.keys.toList()..sort();
      final Map<String, List<String>> normalizedSections = {};

      for (final className in sortedClasses) {
        final sections = classSections[className]!.toList()..sort();
        normalizedSections[className] = sections;
      }

      setState(() {
        _classSections
          ..clear()
          ..addAll(normalizedSections);

        _availableClasses = sortedClasses;
        _selectedClass = sortedClasses.isNotEmpty ? sortedClasses.first : "";
        _updateSectionsForClass(_selectedClass);
      });

      await Future.wait([
        _loadStudentCount(),
        _loadStudentsInClass(),
      ]);
    } catch (e) {
      debugPrint("Error loading school classes: $e");
      if (mounted) {
        _showMessage("Unable to load classes. Please refresh and try again.",
            isError: true);
      }
    } finally {
      if (mounted) setState(() => _isLoadingClasses = false);
    }
  }

  void _updateSectionsForClass(String className) {
    final storedSections =
    List<String>.from(_classSections[className] ?? const <String>[]);

    final actualSections = storedSections
        .map((section) => section.trim().toUpperCase())
        .where((section) => section.isNotEmpty && section != "NA")
        .toSet()
        .toList()
      ..sort();

    _availableSections = actualSections;
    _selectedSection = actualSections.isEmpty ? "NA" : actualSections.first;
  }

  void _onClassChanged(String value) {
    setState(() {
      _selectedClass = value;
      _updateSectionsForClass(value);
      _selectedStudentId = null;
      _selectedStudentName = null;
    });

    _loadStudentCount();
    _loadStudentsInClass();
    _updateTotal();
  }

  void _onSectionChanged(String value) {
    setState(() {
      _selectedSection = value;
      _selectedStudentId = null;
      _selectedStudentName = null;
    });

    _loadStudentCount();
    _loadStudentsInClass();
    _updateTotal();
  }

  Future<void> _loadStudentCount() async {
    if (_selectedClass.isEmpty) {
      if (mounted) setState(() => _studentCount = 0);
      return;
    }

    final requestedClass = _selectedClass;
    final requestedSection = _selectedSectionValue;

    try {
      final studentsSnapshot = await FirebaseFirestore.instance
          .collection("schools")
          .doc(widget.schoolId)
          .collection("students")
          .where("class", isEqualTo: requestedClass)
          .where("section", isEqualTo: requestedSection)
          .get();

      if (!mounted ||
          requestedClass != _selectedClass ||
          requestedSection != _selectedSectionValue) {
        return;
      }
      setState(() => _studentCount = studentsSnapshot.docs.length);
    } catch (e) {
      debugPrint("Error loading student count: $e");
    }
  }

  Future<void> _loadStudentsInClass() async {
    if (_selectedClass.isEmpty) {
      if (mounted) setState(() => _studentsInClass = []);
      return;
    }

    final requestedClass = _selectedClass;
    final requestedSection = _selectedSectionValue;

    try {
      final studentsSnapshot = await FirebaseFirestore.instance
          .collection("schools")
          .doc(widget.schoolId)
          .collection("students")
          .where("class", isEqualTo: requestedClass)
          .where("section", isEqualTo: requestedSection)
          .get();

      final students = studentsSnapshot.docs.map((doc) {
        final data = doc.data();
        return <String, dynamic>{
          "id": doc.id,
          "name": data["name"] ?? "Unknown",
          "rollNo": data["rollNo"] ?? "",
        };
      }).toList();

      if (!mounted ||
          requestedClass != _selectedClass ||
          requestedSection != _selectedSectionValue) {
        return;
      }
      setState(() {
        _studentsInClass = students;
        if (_selectedStudentId != null &&
            !students.any((student) => student["id"] == _selectedStudentId)) {
          _selectedStudentId = null;
          _selectedStudentName = null;
        }
      });
    } catch (e) {
      debugPrint("Error loading students: $e");
    }
  }

  void _updateTotal() {
    if (_amountController.text.isNotEmpty) {
      double amount = double.tryParse(_amountController.text) ?? 0;
      setState(() {
        _totalAmount =
            (amount * _studentCount) - (_bulkDiscount * _studentCount);
      });
    } else {
      setState(() {
        _totalAmount = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: Theme.of(context).colorScheme.copyWith(
          primary: const Color(0xFF5B45B5),
          secondary: const Color(0xFF8B78D6),
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F6FB),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF8F9FD),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          labelStyle: const TextStyle(
            color: Color(0xFF667085),
            fontWeight: FontWeight.w500,
          ),
          hintStyle: const TextStyle(color: Color(0xFF98A2B3)),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE4E7EC)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE4E7EC)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: Color(0xFF6B55C6),
              width: 1.6,
            ),
          ),
        ),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F6FB),
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          foregroundColor: Colors.white,
          backgroundColor: const Color(0xFF43318F),
          titleSpacing: 20,
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Fee Management',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .2,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Manage, publish and track student fees',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white70,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: () {
                _loadAvailableClasses();
                _updateTotal();
              },
              icon: const Icon(Icons.refresh_rounded),
            ),
            const SizedBox(width: 6),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(66),
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .13),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: Colors.white.withValues(alpha: .12)),
              ),
              child: TabBar(
                controller: _tabController,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(11),
                ),
                labelColor: const Color(0xFF49369B),
                unselectedLabelColor: Colors.white.withValues(alpha: .82),
                labelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
                tabs: const [
                  Tab(
                    height: 48,
                    icon: Icon(Icons.cloud_upload_outlined, size: 18),
                    text: 'Bulk Upload',
                  ),
                  Tab(
                    height: 48,
                    icon: Icon(Icons.person_outline_rounded, size: 18),
                    text: 'Individual',
                  ),
                  Tab(
                    height: 48,
                    icon: Icon(Icons.history_rounded, size: 18),
                    text: 'History',
                  ),
                ],
              ),
            ),
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildBulkUploadTab(),
            _buildIndividualTab(),
            _buildHistoryTab(),
          ],
        ),
      ),
    );
  }

  // ================= BULK UPLOAD TAB =================
  Widget _buildBulkUploadTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderCard(),
          const SizedBox(height: 20),
          _buildClassSectionCard(),
          const SizedBox(height: 16),
          _buildStudentCountCard(),
          const SizedBox(height: 16),
          _buildBulkFeeDetailsCard(),
          const SizedBox(height: 16),
          _buildBulkAdditionalOptionsCard(),
          const SizedBox(height: 16),
          _buildBulkSummaryCard(),
          const SizedBox(height: 24),
          _buildSubmitButton(),
        ],
      ),
    );
  }

  // ================= INDIVIDUAL TAB =================
  Widget _buildIndividualTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildIndividualHeaderCard(),
          const SizedBox(height: 20),
          _buildIndividualStudentSelector(),
          const SizedBox(height: 16),
          _buildStudentCurrentFeesCard(),
          const SizedBox(height: 16),
          _buildIndividualFeeCard(),
          const SizedBox(height: 24),
          _buildIndividualSubmitButton(),
        ],
      ),
    );
  }

  // ================= HISTORY TAB =================
  Widget _buildHistoryTab() {
    return _buildFeeHistory();
  }

  // ================= BULK UPLOAD WIDGETS =================
  Widget _buildHeaderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF43318F), Color(0xFF7864CF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.deepPurple.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Bulk Fee Upload",
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            "Publish fees for an entire class at once",
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassSectionCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle("Select Class & Section", Icons.class_),
          const SizedBox(height: 16),
          if (_isLoadingClasses)
            const LinearProgressIndicator()
          else if (_availableClasses.isEmpty)
            const Text(
              "No classes found. Create a class first.",
              style: TextStyle(color: Colors.redAccent),
            )
          else
            Row(
              children: [
                Expanded(
                  child: _dropdown("Class", _selectedClass, _onClassChanged),
                ),
                if (_selectedClassHasSections) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: _dropdown(
                      "Section",
                      _selectedSection,
                      _onSectionChanged,
                    ),
                  ),
                ] else ...[
                  const SizedBox(width: 12),
                  const Expanded(
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: "Section",
                        prefixIcon: Icon(Icons.remove_circle_outline),
                      ),
                      child: Text("Not Applicable (NA)"),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildStudentCountCard() {
    return _card(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.deepPurple.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.people, color: Colors.deepPurple),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Students in this class",
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                Text(
                  "$_studentCount Students",
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          if (_studentCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.shade100,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                "Active",
                style: TextStyle(fontSize: 11, color: Colors.green.shade700),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBulkFeeDetailsCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle("Fee Details", Icons.receipt),
          const SizedBox(height: 16),
          _dropdown("Fee Type", _selectedFeeType, (value) {
            setState(() => _selectedFeeType = value);
          }),
          const SizedBox(height: 12),
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            onChanged: (value) => _updateTotal(),
            decoration: InputDecoration(
              labelText: "Amount per Student (₹)",
              prefixIcon: const Icon(Icons.currency_rupee),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: Colors.deepPurple,
                  width: 2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descriptionController,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: "Description (Optional)",
              hintText: "e.g., Annual fee for 2024-2025",
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: Colors.deepPurple,
                  width: 2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _datePicker(),
        ],
      ),
    );
  }

  Widget _buildBulkAdditionalOptionsCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle("Additional Options", Icons.settings),
          const SizedBox(height: 16),
          SwitchListTile(
            title: const Text("Recurring Fee"),
            subtitle: const Text("Auto-generate fee for future periods"),
            value: _isRecurring,
            onChanged: (value) {
              setState(() {
                _isRecurring = value;
              });
            },
            activeColor: Colors.deepPurple,
            contentPadding: EdgeInsets.zero,
          ),
          if (_isRecurring) ...[
            const SizedBox(height: 8),
            _dropdown("Recurring Period", _recurringPeriod, (value) {
              setState(() => _recurringPeriod = value);
            }),
          ],
          const SizedBox(height: 12),
          TextField(
            keyboardType: TextInputType.number,
            onChanged: (value) {
              setState(() {
                _lateFee = double.tryParse(value) ?? 0;
              });
            },
            decoration: InputDecoration(
              labelText: "Late Fee (₹) - Per Day After Due Date",
              prefixIcon: const Icon(Icons.warning_amber),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            keyboardType: TextInputType.number,
            onChanged: (value) {
              setState(() {
                _bulkDiscount = double.tryParse(value) ?? 0;
              });
              _updateTotal();
            },
            decoration: InputDecoration(
              labelText: "Discount per Student (₹) - Bulk",
              prefixIcon: const Icon(Icons.local_offer),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBulkSummaryCard() {
    double amountPerStudent = double.tryParse(_amountController.text) ?? 0;
    double totalAfterDiscount = _totalAmount;

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle("Summary", Icons.summarize),
          const SizedBox(height: 16),
          _summaryRow("Fee Type", _selectedFeeType),
          _summaryRow("Class/Section", "$_selectedClass - $_selectedSectionValue"),
          _summaryRow("Students", _studentCount.toString()),
          _summaryRow(
            "Amount per Student",
            "₹${amountPerStudent.toStringAsFixed(0)}",
          ),
          if (_bulkDiscount > 0)
            _summaryRow(
              "Discount per Student",
              "-₹${_bulkDiscount.toStringAsFixed(0)}",
            ),
          const Divider(),
          _summaryRow(
            "Total Amount",
            "₹${totalAfterDiscount.toStringAsFixed(0)}",
            isBold: true,
            color: Colors.deepPurple,
          ),
          if (_dueDate != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _summaryRow(
                "Due Date",
                DateFormat('dd MMM yyyy').format(_dueDate!),
              ),
            ),
          if (_lateFee > 0)
            _summaryRow(
              "Late Fee",
              "₹${_lateFee.toStringAsFixed(0)} per day after due date",
            ),
        ],
      ),
    );
  }

  // ================= INDIVIDUAL FEE WIDGETS =================
  Widget _buildIndividualHeaderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF43318F), Color(0xFF7864CF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Individual Fee Adjustment",
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 4),
          Text(
            "Add discounts, concessions, or adjust fees for specific students",
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildIndividualStudentSelector() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle("Select Student", Icons.person_search),
          const SizedBox(height: 16),
          if (_isLoadingClasses)
            const LinearProgressIndicator()
          else if (_availableClasses.isEmpty)
            const Text(
              "No classes found. Create a class first.",
              style: TextStyle(color: Colors.redAccent),
            )
          else
            Row(
              children: [
                Expanded(
                  child: _dropdown("Class", _selectedClass, _onClassChanged),
                ),
                if (_selectedClassHasSections) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: _dropdown(
                      "Section",
                      _selectedSection,
                      _onSectionChanged,
                    ),
                  ),
                ] else ...[
                  const SizedBox(width: 12),
                  const Expanded(
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: "Section",
                        prefixIcon: Icon(Icons.remove_circle_outline),
                      ),
                      child: Text("Not Applicable (NA)"),
                    ),
                  ),
                ],
              ],
            ),
          const SizedBox(height: 12),
          if (_studentsInClass.isEmpty && !_isLoadingClasses)
            const Text(
              "No students found for the selected class and section.",
              style: TextStyle(color: Colors.grey, fontSize: 12),
            )
          else
            _studentDropdown(),
        ],
      ),
    );
  }

  Widget _studentDropdown() {
    return DropdownButtonFormField<String>(
      value: _selectedStudentId,
      hint: const Text("Select Student"),
      isExpanded: true,
      items:
      _studentsInClass.map((student) {
        return DropdownMenuItem<String>(
          value: student['id'],
          child: Text("${student['rollNo']} - ${student['name']}"),
        );
      }).toList(),
      onChanged: (value) {
        setState(() {
          _selectedStudentId = value;
          final selected = _studentsInClass.where((s) => s['id'] == value);
          _selectedStudentName =
          selected.isNotEmpty ? selected.first['name']?.toString() : null;
        });
      },
      decoration: InputDecoration(
        labelText: "Student",
        filled: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.deepPurple, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
      ),
    );
  }

  Widget _buildStudentCurrentFeesCard() {
    if (_selectedStudentId == null) {
      return const SizedBox();
    }

    return StreamBuilder<QuerySnapshot>(
      stream:
      FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('student_fees')
          .where('studentId', isEqualTo: _selectedStudentId)
          .where('status', isEqualTo: 'pending')
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const SizedBox();
        }

        final pendingFees = snapshot.data!.docs;

        if (pendingFees.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: _cardDecoration(),
            child: const Center(
              child: Text("No pending fees for this student"),
            ),
          );
        }

        double totalPending = 0;
        for (var doc in pendingFees) {
          final data = doc.data() as Map<String, dynamic>;
          totalPending += (data['remainingAmount'] ?? 0).toDouble();
        }

        return _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle("Current Fee Status", Icons.account_balance_wallet),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.pending, color: Colors.orange),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Total Pending Amount",
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                          Text(
                            "₹${totalPending.toStringAsFixed(0)}",
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              ...pendingFees.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                return ListTile(
                  dense: true,
                  leading: const Icon(Icons.receipt, size: 16),
                  title: Text(data['feeType'] ?? 'Fee'),
                  subtitle: Text(
                    "Due: ${data['dueDate'] is Timestamp ? DateFormat('dd MMM yyyy').format((data['dueDate'] as Timestamp).toDate()) : 'Not set'}",
                  ),
                  trailing: Text("₹${(data['remainingAmount'] ?? 0).toInt()}"),
                );
              }).toList(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildIndividualFeeCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle("Fee Adjustment", Icons.edit_note),
          const SizedBox(height: 16),
          _dropdown("Adjustment Type", "Discount", (v) {}),
          const SizedBox(height: 12),
          TextField(
            controller: _individualAmountController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: "Amount (₹)",
              hintText: "Enter amount to add/deduct",
              prefixIcon: Icon(Icons.currency_rupee),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _discountController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: "Percentage (Optional)",
              hintText: "Apply percentage discount",
              prefixIcon: Icon(Icons.percent),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _remarksController,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: "Remarks",
              hintText: "Reason for fee adjustment",
              prefixIcon: Icon(Icons.comment),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIndividualSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        icon:
        _isLoading
            ? const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            color: Colors.white,
            strokeWidth: 2,
          ),
        )
            : const Icon(Icons.save),
        label: const Text("Apply Adjustment"),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF5B45B5),
          foregroundColor: Colors.white,
          elevation: 0,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        onPressed: _isLoading ? null : _applyIndividualAdjustment,
      ),
    );
  }

  // ================= HISTORY TAB =================
  Widget _buildFeeHistory() {
    return StreamBuilder<QuerySnapshot>(
      stream:
      FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('fees')
          .orderBy('createdAt', descending: true)
          .limit(50)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                const Text("Error loading fee history"),
                const SizedBox(height: 8),
                Text(snapshot.error.toString()),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => setState(() {}),
                  child: const Text("Retry"),
                ),
              ],
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.history, size: 48, color: Colors.grey),
                SizedBox(height: 16),
                Text("No fee records found"),
                SizedBox(height: 8),
                Text(
                  "Tap the + button to create a new fee",
                  style: TextStyle(fontSize: 12, color: Colors.grey),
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
              final doc = snapshot.data!.docs[index];
              final data = doc.data() as Map<String, dynamic>;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: Color(0xFFEAECF2)),
                ),
                elevation: 0,
                color: Colors.white,
                child: InkWell(
                  onTap: () => _showFeeDetails(data),
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: Colors.deepPurple.shade100,
                              child: Icon(
                                Icons.receipt,
                                color: Colors.deepPurple,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    data['type'] ?? 'Fee',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    "${data['class']} - ${data['section']}",
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.shade100,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                DateFormat('dd MMM yyyy').format(
                                  (data['createdAt'] as Timestamp).toDate(),
                                ),
                                style: const TextStyle(fontSize: 10),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Divider(),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  "Amount per Student",
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey,
                                  ),
                                ),
                                Text(
                                  "₹${(data['amount'] as num).toInt()}",
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const Text(
                                  "Students",
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey,
                                  ),
                                ),
                                Text(
                                  "${data['totalStudents']}",
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text(
                                  "Total Amount",
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey,
                                  ),
                                ),
                                Text(
                                  "₹${(data['totalAmount'] as num).toInt()}",
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.deepPurple,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (data['dueDate'] != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.calendar_today,
                                  size: 12,
                                  color: Colors.grey,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  "Due: ${DateFormat('dd MMM yyyy').format((data['dueDate'] as Timestamp).toDate())}",
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _showFeeDetails(Map<String, dynamic> data) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(data['type'] ?? 'Fee Details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow(
              "Class/Section",
              "${data['class']} - ${data['section']}",
            ),
            _detailRow(
              "Amount per Student",
              "₹${(data['amount'] as num).toInt()}",
            ),
            _detailRow("Total Students", "${data['totalStudents']}"),
            _detailRow(
              "Total Amount",
              "₹${(data['totalAmount'] as num).toInt()}",
            ),
            if (data['discount'] != null && data['discount'] > 0)
              _detailRow(
                "Discount per Student",
                "₹${(data['discount'] as num).toInt()}",
              ),
            if (data['lateFee'] != null && data['lateFee'] > 0)
              _detailRow(
                "Late Fee per Day",
                "₹${(data['lateFee'] as num).toInt()}",
              ),
            if (data['dueDate'] != null)
              _detailRow(
                "Due Date",
                DateFormat(
                  'dd MMM yyyy',
                ).format((data['dueDate'] as Timestamp).toDate()),
              ),
            _detailRow(
              "Created On",
              DateFormat(
                'dd MMM yyyy, hh:mm a',
              ).format((data['createdAt'] as Timestamp).toDate()),
            ),
            if (data['description'] != null &&
                data['description'].toString().isNotEmpty)
              _detailRow("Description", data['description']),
          ],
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

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  // ================= COMMON WIDGETS =================
  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: child,
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFEAECF2)),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF26315C).withValues(alpha: .045),
          blurRadius: 22,
          offset: const Offset(0, 7),
        ),
      ],
    );
  }

  Widget _sectionTitle(String text, IconData icon) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: const Color(0xFFF0EDFF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: const Color(0xFF5B45B5)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Color(0xFF20243A),
              letterSpacing: .1,
            ),
          ),
        ),
      ],
    );
  }

  Widget _summaryRow(
      String label,
      String value, {
        bool isBold = false,
        Color? color,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isBold ? 14 : 13,
              color: isBold ? Colors.black : Colors.grey.shade600,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 16 : 13,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: color ?? Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  // FIXED: Simplified dropdown method
  Widget _dropdown(
      String label,
      String value,
      ValueChanged<String> onChanged, {
        List<String>? items,
      }) {
    List<String> itemList;

    if (label == "Class") {
      itemList = _availableClasses;
    } else if (label == "Section") {
      itemList = _availableSections;
    } else if (label == "Fee Type") {
      itemList = _feeTypes;
    } else if (label == "Recurring Period") {
      itemList = _recurringPeriods;
    } else if (label == "Adjustment Type") {
      itemList = _adjustmentTypes;
    } else {
      itemList = [];
    }

    return DropdownButtonFormField<String>(
      value: itemList.contains(value) ? value : null,
      isExpanded: true,
      items:
      itemList.map((item) {
        return DropdownMenuItem<String>(value: item, child: Text(item));
      }).toList(),
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.deepPurple, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
      ),
    );
  }

  Widget _datePicker() {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          firstDate: DateTime.now(),
          lastDate: DateTime.now().add(const Duration(days: 365)),
          initialDate: _dueDate ?? DateTime.now(),
        );
        if (picked != null) {
          setState(() => _dueDate = picked);
        }
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: "Due Date *",
          prefixIcon: const Icon(Icons.calendar_today),
          filled: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.deepPurple, width: 2),
          ),
        ),
        child: Text(
          _dueDate == null
              ? "Select due date"
              : DateFormat('dd MMM yyyy').format(_dueDate!),
          style: TextStyle(
            color: _dueDate == null ? Colors.grey : Colors.black,
          ),
        ),
      ),
    );
  }

  // ================= SUBMIT FUNCTIONS =================
  Future<void> _applyIndividualAdjustment() async {
    if (_selectedStudentId == null) {
      _showMessage("Please select a student", isError: true);
      return;
    }

    if (_individualAmountController.text.isEmpty &&
        _discountController.text.isEmpty) {
      _showMessage("Please enter amount or percentage", isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Get student details first to get parentUid and studentName
      final studentDoc = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('students')
          .doc(_selectedStudentId)
          .get();

      final studentData = studentDoc.data();
      final parentUid = studentData?['parentUid'];
      final studentName = studentData?['name'] ?? 'Student';
      final studentRollNo = studentData?['rollNo'] ?? '';

      var pendingFees = await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .collection('student_fees')
          .where('studentId', isEqualTo: _selectedStudentId)
          .where('status', isEqualTo: 'pending')
          .get();

      if (pendingFees.docs.isEmpty) {
        _showMessage("No pending fees for this student", isError: true);
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      final batch = FirebaseFirestore.instance.batch();
      double amount = double.tryParse(_individualAmountController.text) ?? 0;
      double percentage = double.tryParse(_discountController.text) ?? 0;
      double totalDiscount = 0;
      String adjustmentDescription = '';

      for (var doc in pendingFees.docs) {
        final data = doc.data();
        final originalAmount = (data['remainingAmount'] ?? 0).toDouble();
        double newAmount = originalAmount;

        if (percentage > 0) {
          totalDiscount = originalAmount * percentage / 100;
          newAmount = originalAmount - totalDiscount;
          adjustmentDescription = '${percentage.toStringAsFixed(0)}% discount applied';
        } else if (amount > 0) {
          totalDiscount = amount;
          newAmount = originalAmount - amount;
          adjustmentDescription = '₹${amount.toStringAsFixed(0)} adjustment applied';
        }

        batch.update(doc.reference, {
          'remainingAmount': newAmount,
          'discount': FieldValue.increment(totalDiscount),
          'remarks': _remarksController.text.trim(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      // =============================================
      // SEND PUSH NOTIFICATION TO PARENT
      // =============================================
      if (parentUid != null && parentUid.isNotEmpty) {
        final notificationTitle = "💰 Fee Adjustment: $studentName";
        final notificationBody = "$adjustmentDescription for Roll No: $studentRollNo";

        await NotificationService.sendToUser(
          userId: parentUid,
          title: notificationTitle,
          body: notificationBody,
          type: 'fee',
          data: {
            'studentId': _selectedStudentId,
            'studentName': studentName,
            'adjustmentType': percentage > 0 ? 'percentage' : 'amount',
            'adjustmentValue': percentage > 0 ? percentage : amount,
            'remarks': _remarksController.text.trim(),
          },
        );

        // Also create in-app notification
        await FirebaseFirestore.instance
            .collection('schools')
            .doc(widget.schoolId)
            .collection('notifications')
            .add({
          'studentId': _selectedStudentId,
          'title': notificationTitle,
          'message': notificationBody,
          'type': 'fee',
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
          'deletedFor': [],
          'additionalData': {
            'adjustmentType': percentage > 0 ? 'percentage' : 'amount',
            'adjustmentValue': percentage > 0 ? percentage : amount,
          },
        });

        print('✅ Fee adjustment notification sent to parent');
      }

      _showMessage("Fee adjustment applied successfully", isError: false);

      // Clear form
      _individualAmountController.clear();
      _discountController.clear();
      _remarksController.clear();
    } catch (e) {
      _showMessage("Error: $e", isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _publishFee() async {
    if (_amountController.text.isEmpty) {
      _showMessage("Please enter fee amount", isError: true);
      return;
    }

    if (_dueDate == null) {
      _showMessage("Please select due date", isError: true);
      return;
    }

    if (_studentCount == 0) {
      _showMessage("No students found in this class/section", isError: true);
      return;
    }

    final amount = double.tryParse(_amountController.text);
    if (amount == null || amount <= 0) {
      _showMessage("Enter valid amount", isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final schoolRef = FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId);

      // Create main fee document
      final feeDoc = await schoolRef.collection('fees').add({
        "class": _selectedClass,
        "section": _selectedSectionValue,
        "type": _selectedFeeType,
        "description": _descriptionController.text.trim(),
        "amount": amount,
        "lateFee": _lateFee,
        "discount": _bulkDiscount,
        "dueDate": Timestamp.fromDate(_dueDate!),
        "isRecurring": _isRecurring,
        "recurringPeriod": _recurringPeriod,
        "createdAt": FieldValue.serverTimestamp(),
        "createdBy": FirebaseAuth.instance.currentUser?.email ?? "Admin",
        "totalStudents": _studentCount,
        "totalAmount": (amount - _bulkDiscount) * _studentCount,
      });

      // Get all students in the class/section
      final students = await schoolRef
          .collection('students')
          .where('class', isEqualTo: _selectedClass)
          .where('section', isEqualTo: _selectedSectionValue)
          .get();

      // Create individual fee records for each student AND collect parent UIDs for notifications
      final batch = FirebaseFirestore.instance.batch();
      final List<Map<String, dynamic>> studentInfoList = []; // Store student info for notifications

      for (var student in students.docs) {
        final studentData = student.data();
        final finalAmount = amount - _bulkDiscount;

        studentInfoList.add({
          'studentId': student.id,
          'studentName': studentData['name'] ?? 'Unknown',
          'parentUid': studentData['parentUid'],
        });

        final studentFeeRef = schoolRef.collection('student_fees').doc();

        batch.set(studentFeeRef, {
          "studentId": student.id,
          "studentName": studentData['name'] ?? 'Unknown',
          "rollNo": studentData['rollNo'] ?? '',
          "feeId": feeDoc.id,
          "feeType": _selectedFeeType,
          "originalAmount": amount,
          "amount": finalAmount,
          "discount": _bulkDiscount,
          "paidAmount": 0,
          "remainingAmount": finalAmount,
          "lateFee": _lateFee,
          "status": "pending",
          "dueDate": Timestamp.fromDate(_dueDate!),
          "createdAt": FieldValue.serverTimestamp(),
          "updatedAt": FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      // =============================================
      // SEND PUSH NOTIFICATIONS TO PARENTS
      // =============================================

      final formattedDueDate = DateFormat('dd MMM yyyy').format(_dueDate!);
      final feeType = _selectedFeeType;
      final feeAmount = (amount - _bulkDiscount).toStringAsFixed(0);

      // Create notification title and body
      final notificationTitle = "💰 Fee Alert: $feeType";
      final notificationBody = "Amount: ₹$feeAmount | Due: $formattedDueDate | Class: $_selectedClass-$_selectedSectionValue";

      // Also create in-app notification for each student in the notifications collection
      int notificationSentCount = 0;
      for (var studentInfo in studentInfoList) {
        final parentUid = studentInfo['parentUid'];
        final studentId = studentInfo['studentId'];
        final studentName = studentInfo['studentName'];

        // Send push notification to parent
        if (parentUid != null && parentUid.isNotEmpty) {
          await NotificationService.sendToUser(
            userId: parentUid,
            title: notificationTitle,
            body: notificationBody,
            type: 'fee',
            data: {
              'feeId': feeDoc.id,
              'feeType': feeType,
              'amount': feeAmount,
              'dueDate': _dueDate!.toIso8601String(),
              'className': _selectedClass,
              'section': _selectedSectionValue,
              'studentId': studentId,
              'studentName': studentName,
            },
          );
          notificationSentCount++;
        }

        // Also create in-app notification record
        await schoolRef.collection('notifications').add({
          'studentId': studentId,
          'title': notificationTitle,
          'message': notificationBody,
          'type': 'fee',
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
          'deletedFor': [],
          'additionalData': {
            'feeId': feeDoc.id,
            'feeType': feeType,
            'amount': feeAmount,
            'dueDate': _dueDate!.toIso8601String(),
          },
        });
      }

      print('✅ Fee notifications sent to $notificationSentCount parents');

      _showMessage(
        "✅ Fee published successfully!\nNotifications sent to $notificationSentCount parents.",
        isError: false,
      );

      // Clear form
      _amountController.clear();
      _descriptionController.clear();
      setState(() {
        _dueDate = null;
        _lateFee = 0;
        _bulkDiscount = 0;
        _isRecurring = false;
      });
    } catch (e) {
      _showMessage("Error: $e", isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        icon:
        _isLoading
            ? const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            color: Colors.white,
            strokeWidth: 2,
          ),
        )
            : const Icon(Icons.upload),
        label: Text(_isLoading ? "Publishing..." : "Publish Fee"),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF5B45B5),
          foregroundColor: Colors.white,
          elevation: 0,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        onPressed: _isLoading ? null : _publishFee,
      ),
    );
  }
}