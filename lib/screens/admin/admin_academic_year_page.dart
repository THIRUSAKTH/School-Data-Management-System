import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:schoolprojectjan/app_config.dart';

class AdminAcademicYearPage extends StatefulWidget {
  const AdminAcademicYearPage({super.key});

  @override
  State<AdminAcademicYearPage> createState() =>
      _AdminAcademicYearPageState();
}

class _AdminAcademicYearPageState
    extends State<AdminAcademicYearPage> {
  final TextEditingController _yearNameController =
  TextEditingController();
  final TextEditingController _startDateController =
  TextEditingController();
  final TextEditingController _endDateController =
  TextEditingController();
  final TextEditingController _searchController =
  TextEditingController();

  DateTime? _startDate;
  DateTime? _endDate;

  bool _isLoading = false;
  bool _editingWasActive = false;
  String? _editingId;
  String _selectedFilter = 'All';
  String _searchQuery = '';

  static const Color primaryColor = Color(0xFF2563EB);
  static const Color backgroundColor = Color(0xFFF5F7FB);
  static const Color textColor = Color(0xFF172B4D);
  static const Color secondaryTextColor = Color(0xFF718096);

  static const List<String> filters = [
    'All',
    'Active',
    'Current',
    'Upcoming',
    'Past',
  ];

  CollectionReference get _academicYears =>
      FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('academic_years');

  @override
  void initState() {
    super.initState();
    _loadDefaultDates();
  }

  @override
  void dispose() {
    _yearNameController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // DEFAULT DATES

  void _loadDefaultDates() {
    final now = DateTime.now();
    final year = now.year;

    _startDate = DateTime(year, 6, 1);
    _endDate = DateTime(year + 1, 5, 31);

    _startDateController.text =
        DateFormat('dd MMM yyyy').format(_startDate!);

    _endDateController.text =
        DateFormat('dd MMM yyyy').format(_endDate!);

    _yearNameController.text = '$year - ${year + 1}';
  }

  // DATE PICKER

  Future<void> _pickDate({
    required bool isStart,
  }) async {
    final currentDate = isStart ? _startDate : _endDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: currentDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: primaryColor,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: textColor,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null || !mounted) return;

    setState(() {
      if (isStart) {
        _startDate = picked;
        _startDateController.text =
            DateFormat('dd MMM yyyy').format(picked);

        if (_endDate != null) {
          _yearNameController.text =
          '${picked.year} - ${_endDate!.year}';
        }
      } else {
        _endDate = picked;
        _endDateController.text =
            DateFormat('dd MMM yyyy').format(picked);

        if (_startDate != null) {
          _yearNameController.text =
          '${_startDate!.year} - ${picked.year}';
        }
      }
    });
  }

  // DATE STATUS HELPERS

  bool _isCurrentYear(DateTime? start, DateTime? end) {
    if (start == null || end == null) return false;

    final today = DateUtils.dateOnly(DateTime.now());

    return !today.isBefore(DateUtils.dateOnly(start)) &&
        !today.isAfter(DateUtils.dateOnly(end));
  }

  bool _isUpcoming(DateTime? start) {
    if (start == null) return false;

    return DateUtils.dateOnly(start).isAfter(
      DateUtils.dateOnly(DateTime.now()),
    );
  }

  bool _isPast(DateTime? end) {
    if (end == null) return false;

    return DateUtils.dateOnly(end).isBefore(
      DateUtils.dateOnly(DateTime.now()),
    );
  }

  double _getProgress(DateTime? start, DateTime? end) {
    if (start == null || end == null) return 0;

    final now = DateTime.now();

    if (now.isBefore(start)) return 0;
    if (now.isAfter(end)) return 1;

    final totalDays = end.difference(start).inSeconds;
    if (totalDays <= 0) return 0;

    final elapsedDays = now.difference(start).inSeconds;

    return (elapsedDays / totalDays).clamp(0.0, 1.0);
  }

  int _getDuration(DateTime? start, DateTime? end) {
    if (start == null || end == null) return 0;

    return end.difference(start).inDays + 1;
  }

  // SAVE ACADEMIC YEAR

  Future<void> _saveAcademicYear() async {
    if (_yearNameController.text.trim().isEmpty) {
      _showSnackbar(
        'Please enter academic year name',
        Colors.red,
      );
      return;
    }

    if (_startDate == null || _endDate == null) {
      _showSnackbar(
        'Please select start and end dates',
        Colors.red,
      );
      return;
    }

    if (_startDate!.isAfter(_endDate!)) {
      _showSnackbar(
        'Start date cannot be after end date',
        Colors.red,
      );
      return;
    }

    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      // Check for overlapping academic year periods.
      final existingYears = await _academicYears.get();

      for (final doc in existingYears.docs) {
        if (doc.id == _editingId) continue;

        final data = doc.data() as Map<String, dynamic>;

        final existingName = data['name'] is String
            ? (data['name'] as String)
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]'), '')
            : '';
        final enteredName = _yearNameController.text
            .trim()
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]'), '');

        if (existingName.isNotEmpty && existingName == enteredName) {
          _showSnackbar(
            'This academic year name already exists.',
            Colors.orange,
          );
          return;
        }

        final existingStart =
        (data['startDate'] as Timestamp?)?.toDate();

        final existingEnd =
        (data['endDate'] as Timestamp?)?.toDate();

        if (existingStart == null || existingEnd == null) {
          continue;
        }

        final overlaps =
            !_startDate!.isAfter(existingEnd) &&
                !_endDate!.isBefore(existingStart);

        if (overlaps) {
          _showSnackbar(
            'This date range overlaps with ${data['name'] ?? 'another academic year'}',
            Colors.orange,
          );
          return;
        }
      }

      final data = <String, dynamic>{
        'name': _yearNameController.text.trim(),
        'startDate': Timestamp.fromDate(_startDate!),
        'endDate': Timestamp.fromDate(_endDate!),
        'isActive': _editingId != null
            ? _editingWasActive
            : existingYears.docs.isEmpty,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (_editingId != null) {
        await _academicYears.doc(_editingId).update(data);

        _showSnackbar(
          'Academic year updated successfully',
          Colors.green,
        );
      } else {
        data['createdAt'] = FieldValue.serverTimestamp();

        await _academicYears.add(data);

        _showSnackbar(
          'Academic year created successfully',
          Colors.green,
        );
      }

      _clearForm();
    } catch (e) {
      _showSnackbar('Error: $e', Colors.red);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }


  // CLEAN DUPLICATE ACADEMIC YEARS
  // Keeps one record per duplicate name or identical date range.
  // An active record is preferred; otherwise the oldest record is kept.
  Future<void> _cleanDuplicateAcademicYears() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    try {
      final snapshot = await _academicYears.get();
      final docs = snapshot.docs;

      if (docs.length < 2) {
        _showSnackbar('No duplicate academic years found.', Colors.green);
        return;
      }

      final parent = <String, String>{
        for (final doc in docs) doc.id: doc.id,
      };

      String rootOf(String id) {
        var root = id;
        while (parent[root] != root) {
          root = parent[root]!;
        }
        var current = id;
        while (parent[current] != current) {
          final next = parent[current]!;
          parent[current] = root;
          current = next;
        }
        return root;
      }

      void join(String first, String second) {
        final firstRoot = rootOf(first);
        final secondRoot = rootOf(second);
        if (firstRoot != secondRoot) parent[secondRoot] = firstRoot;
      }

      final nameIndex = <String, String>{};
      final dateIndex = <String, String>{};

      for (final doc in docs) {
        final data = doc.data() as Map<String, dynamic>;
        final rawName = data['name'];
        final normalizedName = rawName is String
            ? rawName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')
            : '';

        if (normalizedName.isNotEmpty) {
          final previous = nameIndex[normalizedName];
          if (previous == null) {
            nameIndex[normalizedName] = doc.id;
          } else {
            join(previous, doc.id);
          }
        }

        final start = data['startDate'] is Timestamp
            ? (data['startDate'] as Timestamp).toDate()
            : null;
        final end = data['endDate'] is Timestamp
            ? (data['endDate'] as Timestamp).toDate()
            : null;

        if (start != null && end != null) {
          final dateKey =
              '${DateUtils.dateOnly(start).millisecondsSinceEpoch}_${DateUtils.dateOnly(end).millisecondsSinceEpoch}';
          final previous = dateIndex[dateKey];
          if (previous == null) {
            dateIndex[dateKey] = doc.id;
          } else {
            join(previous, doc.id);
          }
        }
      }

      final groups = <String, List<QueryDocumentSnapshot>>{};
      for (final doc in docs) {
        groups.putIfAbsent(rootOf(doc.id), () => <QueryDocumentSnapshot>[])
            .add(doc);
      }

      final duplicateGroups =
      groups.values.where((group) => group.length > 1).toList();

      if (duplicateGroups.isEmpty) {
        _showSnackbar('No duplicate academic years found.', Colors.green);
        return;
      }

      final deleteIds = <String>[];
      final duplicateNames = <String>[];

      for (final group in duplicateGroups) {
        group.sort((a, b) {
          final aData = a.data() as Map<String, dynamic>;
          final bData = b.data() as Map<String, dynamic>;
          final aActive = aData['isActive'] == true;
          final bActive = bData['isActive'] == true;

          if (aActive != bActive) return aActive ? -1 : 1;

          final aCreated = aData['createdAt'] is Timestamp
              ? (aData['createdAt'] as Timestamp).millisecondsSinceEpoch
              : 0;
          final bCreated = bData['createdAt'] is Timestamp
              ? (bData['createdAt'] as Timestamp).millisecondsSinceEpoch
              : 0;
          if (aCreated != bCreated) return aCreated.compareTo(bCreated);
          return a.id.compareTo(b.id);
        });

        for (final duplicate in group.skip(1)) {
          deleteIds.add(duplicate.id);
          final data = duplicate.data() as Map<String, dynamic>;
          duplicateNames.add(
            data['name'] is String
                ? data['name'] as String
                : 'Unnamed academic year',
          );
        }
      }

      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF4E5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.cleaning_services_rounded,
                  color: Color(0xFFB45309),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Clean duplicate years',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${deleteIds.length} duplicate record(s) will be deleted.',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'The active record is kept first. If none is active, '
                      'the oldest record is kept.',
                  style: TextStyle(
                    color: secondaryTextColor,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  constraints: const BoxConstraints(maxHeight: 170),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: ListView(
                    shrinkWrap: true,
                    children: duplicateNames.take(15).map((name) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.remove_circle_outline_rounded,
                              size: 17,
                              color: Colors.red,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                name,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'This permanently deletes the extra Firestore documents.',
                  style: TextStyle(
                    color: Colors.red,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.delete_sweep_outlined, size: 18),
              label: const Text('Remove duplicates'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      );

      if (confirmed != true) return;

      // Firestore batches are limited to 500 writes.
      for (var offset = 0; offset < deleteIds.length; offset += 450) {
        final batch = FirebaseFirestore.instance.batch();
        for (final id in deleteIds.skip(offset).take(450)) {
          batch.delete(_academicYears.doc(id));
        }
        await batch.commit();
      }

      // If old data has multiple active flags, retain only one. Prefer the
      // active year containing today; otherwise retain the latest-starting one.
      final remaining = await _academicYears.get();
      final activeDocs = remaining.docs.where((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return data['isActive'] == true;
      }).toList();

      if (activeDocs.length > 1) {
        final today = DateUtils.dateOnly(DateTime.now());

        activeDocs.sort((a, b) {
          final aData = a.data() as Map<String, dynamic>;
          final bData = b.data() as Map<String, dynamic>;

          DateTime? toDate(dynamic value) =>
              value is Timestamp ? value.toDate() : null;

          final aStart = toDate(aData['startDate']);
          final aEnd = toDate(aData['endDate']);
          final bStart = toDate(bData['startDate']);
          final bEnd = toDate(bData['endDate']);

          final aCurrent = aStart != null &&
              aEnd != null &&
              !today.isBefore(DateUtils.dateOnly(aStart)) &&
              !today.isAfter(DateUtils.dateOnly(aEnd));
          final bCurrent = bStart != null &&
              bEnd != null &&
              !today.isBefore(DateUtils.dateOnly(bStart)) &&
              !today.isAfter(DateUtils.dateOnly(bEnd));

          if (aCurrent != bCurrent) return aCurrent ? -1 : 1;
          return (bStart?.millisecondsSinceEpoch ?? 0)
              .compareTo(aStart?.millisecondsSinceEpoch ?? 0);
        });

        final batch = FirebaseFirestore.instance.batch();
        for (final doc in activeDocs) {
          batch.update(doc.reference, {
            'isActive': doc.id == activeDocs.first.id,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        await batch.commit();
      }

      _showSnackbar(
        '${deleteIds.length} duplicate year(s) removed successfully.',
        Colors.green,
      );
    } catch (e) {
      _showSnackbar('Duplicate cleanup failed: $e', Colors.red);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // SET ACTIVE YEAR

  Future<void> _setActiveYear(
      String id,
      String name,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: const Text(
          'Change Active Academic Year?',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Do you want to make "$name" the active academic year? '
              'The currently active year will become inactive.',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final allYears = await _academicYears.get();
      final batch = FirebaseFirestore.instance.batch();

      for (final doc in allYears.docs) {
        batch.update(
          doc.reference,
          {'isActive': doc.id == id},
        );
      }

      await batch.commit();

      _showSnackbar(
        '$name is now active',
        Colors.green,
      );
    } catch (e) {
      _showSnackbar('Error: $e', Colors.red);
    }
  }

  // DELETE YEAR

  Future<void> _deleteYear(
      String id,
      String name,
      bool isActive,
      ) async {
    if (isActive) {
      _showSnackbar(
        'Cannot delete active academic year',
        Colors.red,
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: const Text(
          'Delete Academic Year',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Are you sure you want to delete $name?',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _academicYears.doc(id).delete();

      _showSnackbar(
        'Academic year deleted',
        Colors.green,
      );
    } catch (e) {
      _showSnackbar('Error: $e', Colors.red);
    }
  }

  // EDIT YEAR

  void _editYear(
      String id,
      Map<String, dynamic> data,
      ) {
    setState(() {
      _editingId = id;
      _editingWasActive = data['isActive'] == true;

      _yearNameController.text = data['name'] ?? '';

      _startDate =
          (data['startDate'] as Timestamp?)?.toDate();

      _endDate =
          (data['endDate'] as Timestamp?)?.toDate();

      _startDateController.text = _startDate != null
          ? DateFormat('dd MMM yyyy').format(_startDate!)
          : '';

      _endDateController.text = _endDate != null
          ? DateFormat('dd MMM yyyy').format(_endDate!)
          : '';

      _selectedFilter = 'All';
    });
  }

  // CLEAR FORM

  void _clearForm() {
    setState(() {
      _editingId = null;
      _editingWasActive = false;
      _loadDefaultDates();
    });
  }

  // SNACKBAR

  void _showSnackbar(String message, Color color) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  // MAIN UI

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: textColor,
        title: const Text(
          'Academic Year Management',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: TextButton.icon(
              onPressed: _isLoading ? null : _cleanDuplicateAcademicYears,
              icon: const Icon(Icons.cleaning_services_rounded, size: 18),
              label: const Text('Clean duplicates'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFB45309),
                backgroundColor: const Color(0xFFFFF7ED),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          if (_editingId != null)
            IconButton(
              onPressed: _clearForm,
              tooltip: 'Cancel Edit',
              icon: const Icon(
                Icons.close_rounded,
                color: Colors.red,
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot>(
          stream: _academicYears
              .orderBy('startDate', descending: true)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'Error loading academic years:\n${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              );
            }

            if (snapshot.connectionState ==
                ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(
                  color: primaryColor,
                ),
              );
            }

            final docs = snapshot.data?.docs ?? [];

            final years = docs.map((doc) {
              final data = doc.data() as Map<String, dynamic>;

              return {
                'id': doc.id,
                'data': data,
                'name': (data['name'] is String &&
                    (data['name'] as String).trim().isNotEmpty)
                    ? (data['name'] as String).trim()
                    : 'Unknown',
                'isActive': data['isActive'] == true,
                'start': (data['startDate'] as Timestamp?)?.toDate(),
                'end': (data['endDate'] as Timestamp?)?.toDate(),
              };
            }).toList();

            final activeCount = years
                .where((year) => year['isActive'] == true)
                .length;

            final currentCount = years.where((year) {
              return _isCurrentYear(
                year['start'] as DateTime?,
                year['end'] as DateTime?,
              );
            }).length;

            final upcomingCount = years.where((year) {
              return _isUpcoming(year['start'] as DateTime?);
            }).length;

            final filteredYears = years.where((year) {
              final rawName = year['name'];
              final name = rawName is String
                  ? rawName.toLowerCase()
                  : (rawName?.toString().toLowerCase() ?? '');
              final query = _searchQuery.toLowerCase().trim();

              final matchesSearch = name.contains(query);

              final start = year['start'] as DateTime?;
              final end = year['end'] as DateTime?;

              bool matchesFilter;

              switch (_selectedFilter) {
                case 'Active':
                  matchesFilter = year['isActive'] == true;
                  break;
                case 'Current':
                  matchesFilter = _isCurrentYear(start, end);
                  break;
                case 'Upcoming':
                  matchesFilter = _isUpcoming(start);
                  break;
                case 'Past':
                  matchesFilter = _isPast(end);
                  break;
                default:
                  matchesFilter = true;
              }

              return matchesSearch && matchesFilter;
            }).toList();

            // Use one scrollable page for the statistics, form, filters,
            // and academic-year cards. This prevents vertical RenderFlex
            // overflow on smaller browser windows and mobile screens.
            return ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                // DASHBOARD STATISTICS
                _buildStatistics(
                  total: years.length,
                  active: activeCount,
                  current: currentCount,
                  upcoming: upcomingCount,
                ),

                // FORM
                _buildFormSection(),

                // SEARCH AND FILTER
                _buildSearchAndFilters(),

                // ACADEMIC YEAR LIST
                if (filteredYears.isEmpty)
                  SizedBox(
                    height: 190,
                    child: _buildEmptyState(
                      hasYears: years.isNotEmpty,
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Column(
                      children: filteredYears.map((year) {
                        return _buildYearCard(
                          id: year['id']?.toString() ?? '',
                          data: year['data'] is Map<String, dynamic>
                              ? year['data'] as Map<String, dynamic>
                              : <String, dynamic>{},
                          isActive: year['isActive'] == true,
                          startDate: year['start'] as DateTime?,
                          endDate: year['end'] as DateTime?,
                        );
                      }).toList(),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  // DASHBOARD STATISTICS

  Widget _buildStatistics({
    required int total,
    required int active,
    required int current,
    required int upcoming,
  }) {
    final stats = [
      {
        'title': 'Total Years',
        'value': total.toString(),
        'icon': Icons.calendar_month_rounded,
        'color': primaryColor,
      },
      {
        'title': 'Active',
        'value': active.toString(),
        'icon': Icons.verified_rounded,
        'color': Colors.green,
      },
      {
        'title': 'Current',
        'value': current.toString(),
        'icon': Icons.today_rounded,
        'color': Colors.orange,
      },
      {
        'title': 'Upcoming',
        'value': upcoming.toString(),
        'icon': Icons.upcoming_rounded,
        'color': Colors.purple,
      },
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 5),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 700 ? 4 : 2;

          final itemWidth =
              (constraints.maxWidth - (columns - 1) * 10) / columns;

          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: stats.map((stat) {
              final color = stat['color'] as Color;

              return SizedBox(
                width: itemWidth,
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: _cardDecoration(),
                  child: Row(
                    children: [
                      Container(
                        height: 38,
                        width: 38,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          stat['icon'] as IconData,
                          color: color,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              stat['value'] as String,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                            ),
                            Text(
                              stat['title'] as String,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: secondaryTextColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }

  // FORM SECTION

  Widget _buildFormSection() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _editingId != null
                      ? Icons.edit_calendar_rounded
                      : Icons.calendar_month_rounded,
                  color: primaryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _editingId != null
                          ? 'Edit Academic Year'
                          : 'Add New Academic Year',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Configure your school academic session',
                      style: TextStyle(
                        fontSize: 11,
                        color: secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (_editingId != null)
                TextButton(
                  onPressed: _clearForm,
                  child: const Text('Cancel'),
                ),
            ],
          ),
          const SizedBox(height: 17),

          TextField(
            controller: _yearNameController,
            decoration: _inputDecoration(
              label: 'Academic Year Name',
              hint: 'e.g., 2026 - 2027',
              icon: Icons.event_note_rounded,
            ),
          ),

          const SizedBox(height: 13),

          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 420) {
                return Column(
                  children: [
                    _buildDateField(
                      label: 'Start Date',
                      controller: _startDateController,
                      icon: Icons.play_arrow_rounded,
                      onTap: () => _pickDate(isStart: true),
                    ),
                    const SizedBox(height: 12),
                    _buildDateField(
                      label: 'End Date',
                      controller: _endDateController,
                      icon: Icons.stop_rounded,
                      onTap: () => _pickDate(isStart: false),
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(
                    child: _buildDateField(
                      label: 'Start Date',
                      controller: _startDateController,
                      icon: Icons.play_arrow_rounded,
                      onTap: () => _pickDate(isStart: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildDateField(
                      label: 'End Date',
                      controller: _endDateController,
                      icon: Icons.stop_rounded,
                      onTap: () => _pickDate(isStart: false),
                    ),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 16),

          SizedBox(
            height: 46,
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _saveAcademicYear,
              icon: _isLoading
                  ? const SizedBox(
                height: 17,
                width: 17,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
                  : Icon(
                _editingId != null
                    ? Icons.save_rounded
                    : Icons.add_rounded,
              ),
              label: Text(
                _isLoading
                    ? 'Please wait...'
                    : _editingId != null
                    ? 'Update Academic Year'
                    : 'Create Academic Year',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // SEARCH AND FILTERS

  Widget _buildSearchAndFilters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 3, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() {
                _searchQuery = value.trim().toLowerCase();
              });
            },
            decoration: InputDecoration(
              hintText: 'Search academic years...',
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: secondaryTextColor,
              ),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
                icon: const Icon(Icons.close_rounded),
              )
                  : null,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 13,
                horizontal: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 11),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: filters.map((filter) {
                final selected = _selectedFilter == filter;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(filter),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => _selectedFilter = filter);
                    },
                    selectedColor: primaryColor,
                    backgroundColor: Colors.white,
                    labelStyle: TextStyle(
                      color: selected
                          ? Colors.white
                          : secondaryTextColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                    side: BorderSide(
                      color: selected
                          ? primaryColor
                          : const Color(0xFFE5EAF1),
                    ),
                    showCheckmark: false,
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  // INPUT DECORATION

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(
        icon,
        color: primaryColor,
        size: 20,
      ),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(
          color: Color(0xFFE2E8F0),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(
          color: Color(0xFFE2E8F0),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(
          color: primaryColor,
          width: 1.5,
        ),
      ),
    );
  }

  // DATE FIELD

  Widget _buildDateField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
        const SizedBox(height: 7),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: IgnorePointer(
            child: TextField(
              controller: controller,
              decoration: _inputDecoration(
                label: label,
                hint: 'Select date',
                icon: icon,
              ).copyWith(
                suffixIcon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: secondaryTextColor,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // EMPTY STATE

  Widget _buildEmptyState({
    required bool hasYears,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 85,
              width: 85,
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.calendar_month_rounded,
                color: primaryColor,
                size: 40,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              hasYears
                  ? 'No Matching Academic Years'
                  : 'No Academic Years Found',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              hasYears
                  ? 'Try changing your search or filter.'
                  : 'Create your first academic year using the form above.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: secondaryTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ACADEMIC YEAR CARD

  Widget _buildYearCard({
    required String id,
    required Map<String, dynamic> data,
    required bool isActive,
    required DateTime? startDate,
    required DateTime? endDate,
  }) {
    final rawName = data['name'];
    final String name = rawName is String && rawName.trim().isNotEmpty
        ? rawName.trim()
        : 'Unknown';

    final current = _isCurrentYear(startDate, endDate);
    final upcoming = _isUpcoming(startDate);
    final past = _isPast(endDate);

    final progress = _getProgress(startDate, endDate);
    final duration = _getDuration(startDate, endDate);

    final status = isActive
        ? 'ACTIVE'
        : current
        ? 'CURRENT'
        : upcoming
        ? 'UPCOMING'
        : past
        ? 'COMPLETED'
        : 'INACTIVE';

    final statusColor = isActive
        ? Colors.green
        : current
        ? Colors.orange
        : upcoming
        ? Colors.purple
        : past
        ? Colors.blueGrey
        : secondaryTextColor;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 46,
                width: 46,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.calendar_month_rounded,
                  color: statusColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      startDate != null && endDate != null
                          ? '${DateFormat('dd MMM yyyy').format(startDate)} - ${DateFormat('dd MMM yyyy').format(endDate)}'
                          : 'Dates not available',
                      style: const TextStyle(
                        fontSize: 11,
                        color: secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              _buildStatusBadge(status, statusColor),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: PopupMenuButton<String>(
                  tooltip: 'Academic year actions',
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.more_horiz_rounded,
                    color: Color(0xFF475569),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 8,
                  onSelected: (value) {
                    if (value == 'edit') {
                      _editYear(id, data);
                    } else if (value == 'delete') {
                      _deleteYear(id, name.toString(), isActive);
                    } else if (value == 'active') {
                      _setActiveYear(id, name.toString());
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_rounded,
                            color: primaryColor,
                            size: 18,
                          ),
                          SizedBox(width: 9),
                          Text('Edit'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      enabled: !isActive,
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            color: isActive ? Colors.grey : Colors.red,
                            size: 19,
                          ),
                          const SizedBox(width: 11),
                          Text(
                            isActive ? 'Active year protected' : 'Delete year',
                            style: TextStyle(
                              color: isActive ? Colors.grey : Colors.red,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isActive)
                      const PopupMenuItem(
                        value: 'active',
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              color: Colors.green,
                              size: 18,
                            ),
                            SizedBox(width: 9),
                            Text('Set as Active'),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),

          if (startDate != null && endDate != null) ...[
            const SizedBox(height: 15),
            Row(
              children: [
                const Icon(
                  Icons.timelapse_rounded,
                  size: 15,
                  color: secondaryTextColor,
                ),
                const SizedBox(width: 6),
                Text(
                  '$duration days',
                  style: const TextStyle(
                    fontSize: 11,
                    color: secondaryTextColor,
                  ),
                ),
                const Spacer(),
                if (current)
                  Text(
                    '${(progress * 100).round()}% completed',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                    ),
                  )
                else if (upcoming)
                  const Text(
                    'Not started',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.purple,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                else if (past)
                    const Text(
                      'Session ended',
                      style: TextStyle(
                        fontSize: 11,
                        color: secondaryTextColor,
                      ),
                    ),
              ],
            ),
            const SizedBox(height: 9),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: const Color(0xFFE9EEF5),
                valueColor: AlwaysStoppedAnimation<Color>(
                  statusColor,
                ),
              ),
            ),
          ],

          if (isActive && current) ...[
            const SizedBox(height: 10),
            const Row(
              children: [
                Icon(
                  Icons.verified_rounded,
                  color: Colors.green,
                  size: 15,
                ),
                SizedBox(width: 5),
                Text(
                  'Active academic session',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.green,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // STATUS BADGE

  Widget _buildStatusBadge(
      String text,
      Color color,
      ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  // CARD DECORATION

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(
        color: const Color(0xFFEDF0F5),
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.035),
          blurRadius: 13,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }
}