import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:schoolprojectjan/services/notification_service.dart';
import '../../app_config.dart';
import 'dart:async';

class AdminComplaintsPage extends StatefulWidget {
  const AdminComplaintsPage({super.key});

  @override
  State<AdminComplaintsPage> createState() => _AdminComplaintsPageState();
}

class _AdminComplaintsPageState extends State<AdminComplaintsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _selectedFilter = "all";
  bool _isLoading = false;

  // Auto-delete settings
  static const int _autoDeleteDays = 7; // Delete after 7 days of resolution
  Timer? _autoDeleteTimer;

  // Store response text for each complaint
  final Map<String, TextEditingController> _responseControllers = {};

  final List<String> _statusFilters = [
    "all",
    "pending",
    "in_progress",
    "resolved",
    "rejected",
  ];

  Future<void> _sendParentNotification(
      String studentId,
      String complaintTitle,
      String status,
      String response,
      ) async {
    try {
      // Get student details to find parent UID
      final studentDoc = await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('students')
          .doc(studentId)
          .get();

      final parentUid = studentDoc.data()?['parentUid'];
      final studentName = studentDoc.data()?['name'] ?? 'Student';

      if (parentUid != null && parentUid.isNotEmpty) {
        String statusText = '';
        Color statusColor = Colors.green;

        switch (status) {
          case 'resolved':
            statusText = 'RESOLVED';
            statusColor = Colors.green;
            break;
          case 'rejected':
            statusText = 'REJECTED';
            statusColor = Colors.red;
            break;
          case 'in_progress':
            statusText = 'IN PROGRESS';
            statusColor = Colors.blue;
            break;
          default:
            statusText = status.toUpperCase();
        }

        final notificationTitle = "📝 Complaint Update: $complaintTitle";
        final notificationBody = "Your complaint has been $statusText.\n\nResponse: ${response.length > 80 ? response.substring(0, 80) + '...' : response}";

        await NotificationService.sendToUser(
          userId: parentUid,
          title: notificationTitle,
          body: notificationBody,
          type: 'complaint',
          data: {
            'status': status,
            'response': response,
            'complaintTitle': complaintTitle,
          },
        );

        // Also create in-app notification
        await FirebaseFirestore.instance
            .collection('schools')
            .doc(AppConfig.schoolId)
            .collection('notifications')
            .add({
          'studentId': studentId,
          'title': notificationTitle,
          'message': notificationBody,
          'type': 'complaint',
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
          'deletedFor': [],
          'additionalData': {
            'status': status,
            'complaintTitle': complaintTitle,
          },
        });

        print('✅ Parent notification sent for complaint: $complaintTitle');
      }
    } catch (e) {
      print('Error sending parent notification: $e');
    }
  }



  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _startAutoDeleteChecker();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _autoDeleteTimer?.cancel();
    for (var controller in _responseControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _startAutoDeleteChecker() {
    // Check every hour for complaints to delete
    _autoDeleteTimer = Timer.periodic(const Duration(hours: 1), (timer) {
      _autoDeleteResolvedComplaints();
    });
    // Also run once immediately
    _autoDeleteResolvedComplaints();
  }

  Future<void> _autoDeleteResolvedComplaints() async {
    try {
      final cutoffDate = DateTime.now().subtract(
        Duration(days: _autoDeleteDays),
      );

      final resolvedComplaints =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('complaints')
          .where('status', whereIn: ['resolved', 'rejected'])
          .where('updatedAt', isLessThan: Timestamp.fromDate(cutoffDate))
          .get();

      if (resolvedComplaints.docs.isNotEmpty) {
        final batch = FirebaseFirestore.instance.batch();
        for (var doc in resolvedComplaints.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                "Auto-deleted ${resolvedComplaints.docs.length} old complaints",
              ),
              backgroundColor: Colors.grey,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Error in auto-delete: $e");
    }
  }

  Future<void> _deleteComplaint(String complaintId, String title) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text("Delete Complaint"),
        content: Text(
          "Are you sure you want to delete this complaint?\n\n\"$title\"\n\nThis action cannot be undone.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              "Cancel",
              style: TextStyle(color: Colors.grey),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text("Delete"),
          ),
        ],
      ),
    );

    if (shouldDelete == true) {
      try {
        await FirebaseFirestore.instance
            .collection('schools')
            .doc(AppConfig.schoolId)
            .collection('complaints')
            .doc(complaintId)
            .delete();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Complaint deleted successfully"),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  TextEditingController _getResponseController(
      String complaintId,
      String? initialValue,
      ) {
    if (!_responseControllers.containsKey(complaintId)) {
      _responseControllers[complaintId] = TextEditingController(
        text: initialValue ?? '',
      );
    }
    return _responseControllers[complaintId]!;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FC),
      appBar: AppBar(
        automaticallyImplyLeading: true,
        toolbarHeight: 70,
        backgroundColor: const Color(0xFF142B52),
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 18,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Complaints', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
            SizedBox(height: 2),
            Text('School support & resolution centre', style: TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w400)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Bulk delete',
            onPressed: _showBulkDeleteDialog,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => setState(() {}),
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(54),
          child: Container(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            color: const Color(0xFF142B52),
            child: TabBar(
              controller: _tabController,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
              ),
              dividerColor: Colors.transparent,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              tabs: const [
                Tab(height: 42, icon: Icon(Icons.inbox_rounded, size: 17), text: 'Complaints'),
                Tab(height: 42, icon: Icon(Icons.insights_rounded, size: 17), text: 'Insights'),
              ],
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          TabBarView(
            controller: _tabController,
            children: [_buildComplaintsList(), _buildStatisticsTab()],
          ),
          if (_isLoading)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.08),
                child: const Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }

  void _showBulkDeleteDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text("Bulk Delete"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.check_circle, color: Colors.green),
              title: const Text("Delete All Resolved"),
              onTap: () {
                Navigator.pop(context);
                _bulkDeleteByStatus('resolved');
              },
            ),
            ListTile(
              leading: const Icon(Icons.cancel, color: Colors.red),
              title: const Text("Delete All Rejected"),
              onTap: () {
                Navigator.pop(context);
                _bulkDeleteByStatus('rejected');
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_forever, color: Colors.red),
              title: const Text("Delete All (Pending & Progress)"),
              onTap: () {
                Navigator.pop(context);
                _bulkDeleteAll();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _bulkDeleteByStatus(String status) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
        title: const Text("Confirm Bulk Delete"),
        content: Text(
          "Delete all $status complaints? This cannot be undone.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text("Delete All"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => _isLoading = true);
      try {
        final complaints =
        await FirebaseFirestore.instance
            .collection('schools')
            .doc(AppConfig.schoolId)
            .collection('complaints')
            .where('status', isEqualTo: status)
            .get();

        final batch = FirebaseFirestore.instance.batch();
        for (var doc in complaints.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Deleted ${complaints.docs.length} complaints"),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _bulkDeleteAll() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
        title: const Text("⚠️ DANGER ZONE"),
        content: const Text(
          "Delete ALL complaints including pending? This action is IRREVERSIBLE!",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text("Delete Everything"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => _isLoading = true);
      try {
        final complaints =
        await FirebaseFirestore.instance
            .collection('schools')
            .doc(AppConfig.schoolId)
            .collection('complaints')
            .get();

        final batch = FirebaseFirestore.instance.batch();
        for (var doc in complaints.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("Deleted ALL ${complaints.docs.length} complaints"),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Widget _buildComplaintsList() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 2),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE7ECF4)),
          ),
          child: const Row(
            children: [
              CircleAvatar(radius: 21, backgroundColor: Color(0xFFEAF1FC), child: Icon(Icons.support_agent_rounded, color: Color(0xFF2862A8), size: 22)),
              SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Teacher & Student (parent) concerns', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF172B4D))),
                SizedBox(height: 3),
                Text('Review, respond and track each request', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
              ])),
            ],
          ),
        ),
        _buildFilterChips(),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream:
            FirebaseFirestore.instance
                .collection('schools')
                .doc(AppConfig.schoolId)
                .collection('complaints')
                .orderBy('createdAt', descending: true)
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
                      Icon(
                        Icons.error_outline,
                        size: 64,
                        color: Colors.red.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "Error loading complaints",
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                );
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.feedback_outlined,
                        size: 80,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No Complaints',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Complaints from parents will appear here',
                        style: TextStyle(color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                );
              }

              var complaints = snapshot.data!.docs;
              if (_selectedFilter != "all") {
                complaints =
                    complaints.where((c) {
                      final data = c.data() as Map<String, dynamic>;
                      return data['status'] == _selectedFilter;
                    }).toList();
              }

              if (complaints.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.filter_alt_off,
                        size: 64,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No ${_selectedFilter.toUpperCase()} complaints',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: () async => setState(() {}),
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: complaints.length,
                  itemBuilder: (context, index) {
                    final complaint = complaints[index];
                    final data = complaint.data() as Map<String, dynamic>;
                    return LongPressDraggable(
                      data: complaint.id,
                      feedback: Material(
                        color: Colors.transparent,
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.delete, color: Colors.white),
                              SizedBox(width: 8),
                              Text(
                                "Delete Complaint",
                                style: TextStyle(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),
                      child: GestureDetector(
                        onLongPress: () {
                          _deleteComplaint(
                            complaint.id,
                            data['title'] ?? 'Complaint',
                          );
                        },
                        child: _buildComplaintCard(complaint.id, data),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChips() {
    final filters = [
      {'label': 'All', 'value': 'all', 'color': const Color(0xFF475569)},
      {'label': 'Pending', 'value': 'pending', 'color': const Color(0xFFD97706)},
      {'label': 'In Progress', 'value': 'in_progress', 'color': const Color(0xFF2563EB)},
      {'label': 'Resolved', 'value': 'resolved', 'color': const Color(0xFF15803D)},
      {'label': 'Rejected', 'value': 'rejected', 'color': const Color(0xFFDC2626)},
    ];

    return SizedBox(
      height: 54,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
        itemCount: filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final filter = filters[index];
          final value = filter['value'] as String;
          final color = filter['color'] as Color;
          final selected = _selectedFilter == value;
          return ChoiceChip(
            label: Text(filter['label'] as String),
            selected: selected,
            onSelected: (_) => setState(() => _selectedFilter = value),
            showCheckmark: false,
            labelStyle: TextStyle(
              color: selected ? Colors.white : const Color(0xFF475569),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
            backgroundColor: Colors.white,
            selectedColor: color,
            side: BorderSide(color: selected ? color : const Color(0xFFE2E8F0)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          );
        },
      ),
    );
  }

  Widget _buildComplaintCard(String complaintId, Map<String, dynamic> data) {
    final status = data['status'] ?? 'pending';
    final createdAt = data['createdAt'] as Timestamp?;
    final resolvedAt = data['respondedAt'] as Timestamp?;
    final statusConfig = _getStatusConfig(status);
    final responseController = _getResponseController(
      complaintId,
      data['response'],
    );
    bool isProcessing = false;

    // Calculate days since resolution
    int? daysSinceResolution;
    if (resolvedAt != null && (status == 'resolved' || status == 'rejected')) {
      daysSinceResolution =
          DateTime.now().difference(resolvedAt.toDate()).inDays;
    }

    return StatefulBuilder(
      builder: (context, setStateCard) {
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          color: Colors.white,
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: status == 'pending'
                  ? const Color(0xFFF5D6A4)
                  : const Color(0xFFE7ECF4),
              width: 1,
            ),
          ),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            childrenPadding: EdgeInsets.zero,
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            leading: CircleAvatar(
              backgroundColor: (statusConfig['color'] as Color).withValues(alpha: 0.10),
              child: Icon(
                statusConfig['icon'],
                color: statusConfig['color'],
                size: 20,
              ),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    data['title'] ?? 'Complaint',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                if (daysSinceResolution != null &&
                    daysSinceResolution >= _autoDeleteDays - 1)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      "Expires in ${_autoDeleteDays - daysSinceResolution}d",
                      style: TextStyle(
                        color: Colors.red.shade700,
                        fontSize: 10,
                      ),
                    ),
                  ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "${data['studentName']} (${data['studentClass'] ?? 'N/A'}-${data['studentSection'] ?? 'N/A'})",
                  style: const TextStyle(fontSize: 12),
                ),
                Text(
                  data['category'] ?? 'General',
                  style: TextStyle(fontSize: 10, color: Colors.orange.shade700),
                ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (status == 'resolved' || status == 'rejected')
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    color: Colors.red,
                    onPressed:
                        () => _deleteComplaint(
                      complaintId,
                      data['title'] ?? 'Complaint',
                    ),
                    tooltip: "Delete",
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (statusConfig['color'] as Color).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusConfig['label'],
                    style: TextStyle(
                      color: statusConfig['color'],
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Auto-delete info banner
                    if (daysSinceResolution != null && daysSinceResolution >= 0)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color:
                          daysSinceResolution >= _autoDeleteDays - 2
                              ? Colors.red.shade50
                              : Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color:
                            daysSinceResolution >= _autoDeleteDays - 2
                                ? Colors.red.shade200
                                : Colors.orange.shade200,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              daysSinceResolution >= _autoDeleteDays - 2
                                  ? Icons.warning_amber
                                  : Icons.info_outline,
                              size: 20,
                              color:
                              daysSinceResolution >= _autoDeleteDays - 2
                                  ? Colors.red
                                  : Colors.orange,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                daysSinceResolution >= _autoDeleteDays - 2
                                    ? "⚠️ This complaint will be auto-deleted in ${_autoDeleteDays - daysSinceResolution} day(s)"
                                    : "ℹ️ Auto-deletes in ${_autoDeleteDays - daysSinceResolution} day(s)",
                                style: TextStyle(
                                  fontSize: 12,
                                  color:
                                  daysSinceResolution >= _autoDeleteDays - 2
                                      ? Colors.red.shade700
                                      : Colors.orange.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Complaint Details
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Complaint Details",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            data['description'] ?? 'No description',
                            style: const TextStyle(fontSize: 13, height: 1.4),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            "Submitted: ${createdAt != null ? DateFormat('dd MMM yyyy, hh:mm a').format(createdAt.toDate()) : 'Unknown'}",
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.grey,
                            ),
                          ),
                          if (resolvedAt != null)
                            Text(
                              "Resolved: ${DateFormat('dd MMM yyyy, hh:mm a').format(resolvedAt.toDate())}",
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.grey,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Response Section
                    const Text(
                      "Response",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: responseController,
                      maxLines: 3,
                      readOnly: status == 'resolved' || status == 'rejected',
                      decoration: InputDecoration(
                        hintText:
                        status == 'resolved' || status == 'rejected'
                            ? "Complaint is ${status}"
                            : "Type your response here...",
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF3974C6), width: 1.5)),
                        contentPadding: const EdgeInsets.all(14),
                        filled: true,
                        fillColor:
                        (status == 'resolved' || status == 'rejected')
                            ? Colors.grey.shade50
                            : Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Status Dropdown (disabled for resolved/rejected)
                    DropdownButtonFormField<String>(
                      value: status,
                      decoration: InputDecoration(
                        labelText: "Update Status",
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF3974C6), width: 1.5)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: 'pending',
                          child: Text(
                            'Pending',
                            style: TextStyle(color: Colors.orange),
                          ),
                        ),
                        const DropdownMenuItem(
                          value: 'in_progress',
                          child: Text(
                            'In Progress',
                            style: TextStyle(color: Colors.blue),
                          ),
                        ),
                        const DropdownMenuItem(
                          value: 'resolved',
                          child: Text(
                            'Resolved',
                            style: TextStyle(color: Colors.green),
                          ),
                        ),
                        const DropdownMenuItem(
                          value: 'rejected',
                          child: Text(
                            'Rejected',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                      onChanged:
                      (status == 'resolved' || status == 'rejected')
                          ? null
                          : (newStatus) {
                        if (newStatus != null) {
                          _updateComplaintStatus(
                            complaintId,
                            newStatus,
                          );
                          setStateCard(() {});
                        }
                      },
                    ),
                    const SizedBox(height: 16),

                    // Submit Response Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed:
                        (status == 'resolved' || status == 'rejected') ||
                            isProcessing
                            ? null
                            : () async {
                          setStateCard(() => isProcessing = true);
                          await _submitResponse(
                            complaintId,
                            responseController.text.trim(),
                            status,
                          );
                          setStateCard(() => isProcessing = false);
                        },
                        icon:
                        isProcessing
                            ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                            : const Icon(Icons.send, size: 18),
                        label: Text(
                          isProcessing ? "Sending..." : "Send Response",
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF245DA8),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),

                    // Delete button for resolved/rejected complaints
                    if (status == 'resolved' || status == 'rejected')
                      const SizedBox(height: 12),
                    if (status == 'resolved' || status == 'rejected')
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed:
                              () => _deleteComplaint(
                            complaintId,
                            data['title'] ?? 'Complaint',
                          ),
                          icon: const Icon(Icons.delete, size: 18),
                          label: const Text("Delete Complaint"),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            side: const BorderSide(color: Colors.red),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _updateComplaintStatus(
      String complaintId,
      String newStatus,
      ) async {
    try {
      // Get complaint details before updating
      final complaintDoc = await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('complaints')
          .doc(complaintId)
          .get();

      final complaintData = complaintDoc.data();
      final studentId = complaintData?['studentId'];
      final complaintTitle = complaintData?['title'] ?? 'Complaint';

      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('complaints')
          .doc(complaintId)
          .update({
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Send notification to parent about status change
      if (studentId != null) {
        await _sendParentNotification(
          studentId,
          complaintTitle,
          newStatus,
          "Status updated to ${newStatus.toUpperCase()}",
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Status updated to ${newStatus.toUpperCase()} - Parent notified"),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _submitResponse(
      String complaintId,
      String response,
      String currentStatus,
      ) async {
    if (response.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter a response before sending"),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      String newStatus = currentStatus;
      if (currentStatus == 'pending' || currentStatus == 'in_progress') {
        newStatus = 'resolved';
      }

      // Get complaint details before updating to get studentId and title
      final complaintDoc = await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('complaints')
          .doc(complaintId)
          .get();

      final complaintData = complaintDoc.data();
      final studentId = complaintData?['studentId'];
      final complaintTitle = complaintData?['title'] ?? 'Complaint';

      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('complaints')
          .doc(complaintId)
          .update({
        'response': response,
        'status': newStatus,
        'respondedBy': 'Admin',
        'respondedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // =============================================
      // SEND NOTIFICATION TO PARENT
      // =============================================
      if (studentId != null) {
        await _sendParentNotification(
          studentId,
          complaintTitle,
          newStatus,
          response,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Response sent successfully! Parent notified."),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _buildStatisticsTab() {
    return StreamBuilder<QuerySnapshot>(
      stream:
      FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('complaints')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.bar_chart, size: 80, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                Text(
                  "No Data Available",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          );
        }

        int pending = 0;
        int inProgress = 0;
        int resolved = 0;
        int rejected = 0;
        int pendingDeletion = 0;

        for (var doc in snapshot.data!.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final status = data['status'] ?? 'pending';
          final respondedAt = data['respondedAt'] as Timestamp?;

          switch (status) {
            case 'pending':
              pending++;
              break;
            case 'in_progress':
              inProgress++;
              break;
            case 'resolved':
              resolved++;
              if (respondedAt != null) {
                final daysOld =
                    DateTime.now().difference(respondedAt.toDate()).inDays;
                if (daysOld >= _autoDeleteDays - 2) pendingDeletion++;
              }
              break;
            case 'rejected':
              rejected++;
              if (respondedAt != null) {
                final daysOld =
                    DateTime.now().difference(respondedAt.toDate()).inDays;
                if (daysOld >= _autoDeleteDays - 2) pendingDeletion++;
              }
              break;
          }
        }

        final total = pending + inProgress + resolved + rejected;
        final resolutionRate = total > 0 ? (resolved / total) * 100 : 0;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Summary Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF142B52), Color(0xFF2868B5)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [BoxShadow(color: const Color(0xFF142B52).withValues(alpha: 0.16), blurRadius: 20, offset: const Offset(0, 8))],
                ),
                child: Column(
                  children: [
                    const Text(
                      "Total Complaints",
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "$total",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 42,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Resolution Rate: ${resolutionRate.toStringAsFixed(1)}%",
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                    if (pendingDeletion > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          "⚠️ $pendingDeletion expiring soon",
                          style: const TextStyle(
                            color: Colors.orange,
                            fontSize: 11,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Statistics Grid
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.65,
                children: [
                  _buildStatCard(
                    "Pending",
                    pending,
                    Colors.orange,
                    Icons.pending,
                  ),
                  _buildStatCard(
                    "In Progress",
                    inProgress,
                    Colors.blue,
                    Icons.hourglass_empty,
                  ),
                  _buildStatCard(
                    "Resolved",
                    resolved,
                    Colors.green,
                    Icons.check_circle,
                  ),
                  _buildStatCard(
                    "Rejected",
                    rejected,
                    Colors.red,
                    Icons.cancel,
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Auto-delete info card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(Icons.timer, color: Colors.blue.shade700),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Auto-Delete Policy",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade700,
                            ),
                          ),
                          Text(
                            "Resolved/Rejected complaints auto-delete after $_autoDeleteDays days",
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.blue.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Category Breakdown
              _buildCategoryBreakdown(snapshot.data!.docs),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatCard(String title, int count, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7ECF4)),
        boxShadow: [
          BoxShadow(color: const Color(0xFF172B4D).withValues(alpha: 0.045), blurRadius: 16, offset: const Offset(0, 5)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(13)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(count.toString(), style: TextStyle(fontSize: 24, height: 1.1, fontWeight: FontWeight.w800, color: const Color(0xFF172B4D))),
                const SizedBox(height: 4),
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBreakdown(List<QueryDocumentSnapshot> complaints) {
    final Map<String, int> categoryCount = {};
    for (final doc in complaints) {
      final data = doc.data() as Map<String, dynamic>;
      final category = (data['category'] ?? 'Other').toString();
      categoryCount[category] = (categoryCount[category] ?? 0) + 1;
    }

    final categories = categoryCount.keys.toList()..sort();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7ECF4)),
        boxShadow: [BoxShadow(color: const Color(0xFF172B4D).withValues(alpha: 0.04), blurRadius: 16, offset: const Offset(0, 5))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Complaints by category', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF172B4D))),
          const SizedBox(height: 4),
          const Text('Distribution of submitted concerns', style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
          const SizedBox(height: 18),
          if (categories.isEmpty)
            const Text('No category data available', style: TextStyle(color: Color(0xFF64748B), fontSize: 12))
          else
            ...categories.map((category) {
              final count = categoryCount[category]!;
              final ratio = complaints.isEmpty ? 0.0 : count / complaints.length;
              return Padding(
                padding: const EdgeInsets.only(bottom: 15),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(category, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF334155)))),
                        Text('$count', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF172B4D))),
                        const SizedBox(width: 8),
                        Text('${(ratio * 100).toStringAsFixed(0)}%', style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                      ],
                    ),
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(value: ratio, minHeight: 7, backgroundColor: const Color(0xFFF1F5F9), valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF3974C6))),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Map<String, dynamic> _getStatusConfig(String status) {
    switch (status) {
      case 'resolved':
        return {
          'label': 'RESOLVED',
          'color': Colors.green,
          'icon': Icons.check_circle,
        };
      case 'in_progress':
        return {
          'label': 'IN PROGRESS',
          'color': Colors.blue,
          'icon': Icons.hourglass_empty,
        };
      case 'rejected':
        return {'label': 'REJECTED', 'color': Colors.red, 'icon': Icons.cancel};
      default:
        return {
          'label': 'PENDING',
          'color': Colors.orange,
          'icon': Icons.pending,
        };
    }
  }
}
