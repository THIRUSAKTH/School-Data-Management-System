import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:schoolprojectjan/app_config.dart';
import 'package:schoolprojectjan/screens/authentication_page/login_page.dart';
import 'package:schoolprojectjan/screens/parents/parent_attendance_view_page.dart';
import 'package:schoolprojectjan/screens/parents/fee_history_page.dart';
import 'package:schoolprojectjan/screens/parents/fee_status_page.dart';
import 'package:schoolprojectjan/screens/parents/parent_homework_view_page.dart';
import 'package:schoolprojectjan/screens/parents/parent_complaint_page.dart';
import 'package:schoolprojectjan/screens/parents/parent_exam_schedule.dart';
import 'package:schoolprojectjan/screens/parents/parent_notices_page.dart';
import 'package:schoolprojectjan/screens/parents/parent_notifications_page.dart';
import 'package:schoolprojectjan/screens/parents/parent_profile_page.dart';
import 'package:schoolprojectjan/screens/parents/parent_settings_page.dart';
import 'package:schoolprojectjan/screens/parents/parent_view_results.dart';
import 'package:schoolprojectjan/screens/parents/parent_report_cards_page.dart';
import 'package:schoolprojectjan/screens/parents/select_child_page.dart';
import 'package:schoolprojectjan/screens/parents/student_timetable_page.dart';

class ParentDashboard extends StatefulWidget {
  final String? selectedChildId;
  final String? selectedChildName;

  const ParentDashboard({
    super.key,
    this.selectedChildId,
    this.selectedChildName,
  });

  @override
  State<ParentDashboard> createState() => _ParentDashboardState();
}

class _ParentDashboardState extends State<ParentDashboard>
    with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final String parentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
  String? selectedStudentId;
  late TabController _tabController;
  int _unreadNotifications = 0;
  int _unreadComplaints = 0;
  Uint8List? _parentProfilePhotoBytes;
  String? _parentProfilePhotoUrl;
  bool _isLoadingParentPhoto = false;
  bool _isUploadingParentPhoto = false;
  bool _isUploadingStudentPhoto = false;

  // Store current student data
  String _currentStudentName = '';
  String _currentClassName = '';
  String _currentSection = '';
  String _currentAdmissionNo = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadParentProfilePhoto();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadUnreadCounts() async {
    if (selectedStudentId == null) {
      return;
    }

    try {
      final notifications =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('notifications')
          .where('studentId', isEqualTo: selectedStudentId)
          .where('isRead', isEqualTo: false)
          .get();

      final complaints =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('complaints')
          .where('studentId', isEqualTo: selectedStudentId)
          .where('status', isEqualTo: 'pending')
          .get();

      if (mounted) {
        setState(() {
          _unreadNotifications = notifications.docs.where((doc) {
            final data = doc.data();
            if (data['isDeleted'] == true) return false;
            final deletedFor = data['deletedFor'] as List? ?? const [];
            if (deletedFor.contains(parentUid)) return false;
            final expiryValue = data['expiresAt'];
            DateTime? expiry;
            if (expiryValue is Timestamp) {
              expiry = expiryValue.toDate();
            } else if (expiryValue is DateTime) {
              expiry = expiryValue;
            }
            return expiry == null || expiry.isAfter(DateTime.now());
          }).length;
          _unreadComplaints = complaints.docs.length;
        });
      }
    } catch (e) {
      debugPrint("Error loading counts: $e");
    }
  }

  void _logout(BuildContext context) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => AlertDialog(
        title: const Text("Logout"),
        content: const Text("Are you sure you want to logout?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final navigator = Navigator.of(context);
              Navigator.pop(context);
              messenger.showSnackBar(
                const SnackBar(content: Text("Logging out...")),
              );
              try {
                await FirebaseAuth.instance.signOut();
                if (context.mounted) {
                  navigator.pushAndRemoveUntil(
                    MaterialPageRoute(
                      builder: (context) =>  LoginPage(role: 'Parent'),
                    ),
                        (route) => false,
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text("Error: $e"),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text("Logout"),
          ),
        ],
      ),
    );
  }


  double _responsiveFont(BuildContext context, double baseSize) {
    final media = MediaQuery.sizeOf(context);
    final width = media.width;
    final shortestSide = media.shortestSide;
    final factor = (width / 390).clamp(0.82, 1.28);
    final deviceFactor = shortestSide < 360 ? 0.96 : 1.0;
    return (baseSize * factor * deviceFactor).clamp(baseSize * 0.78, baseSize * 1.3).toDouble();
  }

  double _responsiveSpace(BuildContext context, double baseSize) {
    final width = MediaQuery.sizeOf(context).width;
    return (baseSize * (width / 390).clamp(0.78, 1.35)).clamp(4.0, baseSize * 1.35).toDouble();
  }

  Widget _parentAvatar({double radius = 19, bool showEditBadge = false}) {
    ImageProvider? imageProvider;
    if (_parentProfilePhotoBytes != null) {
      imageProvider = MemoryImage(_parentProfilePhotoBytes!);
    } else if (_parentProfilePhotoUrl != null && _parentProfilePhotoUrl!.isNotEmpty) {
      imageProvider = NetworkImage(_parentProfilePhotoUrl!);
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: const Color(0xFFFCEAF1),
          backgroundImage: imageProvider,
          child: imageProvider == null
              ? Icon(
            Icons.person_outline_rounded,
            color: const Color(0xFF7B2855),
            size: radius * 1.15,
          )
              : null,
        ),
        if (showEditBadge)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFFB83270),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: const Icon(Icons.edit, color: Colors.white, size: 10),
            ),
          ),
      ],
    );
  }

  DocumentReference<Map<String, dynamic>> _parentDocumentReference() {
    return FirebaseFirestore.instance
        .collection('schools')
        .doc(AppConfig.schoolId)
        .collection('parents')
        .doc(parentUid);
  }

  Future<void> _loadParentProfilePhoto() async {
    if (parentUid.isEmpty) return;
    if (mounted) setState(() => _isLoadingParentPhoto = true);
    try {
      final parentDoc = await _parentDocumentReference().get();
      final data = parentDoc.data();
      final photoUrl = data?['profileImageUrl'] ?? data?['imageUrl'] ?? data?['photoUrl'];
      if (!mounted) return;
      setState(() {
        _parentProfilePhotoUrl = photoUrl is String && photoUrl.trim().isNotEmpty
            ? photoUrl.trim()
            : null;
      });
    } catch (error) {
      debugPrint('Unable to load parent profile photo: $error');
    } finally {
      if (mounted) setState(() => _isLoadingParentPhoto = false);
    }
  }

  String? _studentPhotoUrl(Map<String, dynamic> data) {
    final value = data['profileImageUrl'] ??
        data['imageUrl'] ??
        data['photoUrl'] ??
        data['studentPhotoUrl'];
    if (value == null || value.toString().trim().isEmpty) return null;
    return value.toString().trim();
  }

  Future<void> _pickAndUploadStudentPhoto(String studentId) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Unable to read this image. Please try another image.')),
        );
        return;
      }
      if (bytes.length > 10 * 1024 * 1024) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Please choose an image smaller than 10 MB.')),
        );
        return;
      }

      if (mounted) setState(() => _isUploadingStudentPhoto = true);

      final extension = (file.extension ?? 'jpg').toLowerCase();
      final contentType = switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        'heic' => 'image/heic',
        _ => 'image/jpeg',
      };

      final storageRef = FirebaseStorage.instance
          .ref()
          .child('schools')
          .child(AppConfig.schoolId)
          .child('students')
          .child(studentId)
          .child('profile.$extension');

      await storageRef.putData(
        bytes,
        SettableMetadata(contentType: contentType),
      );
      final downloadUrl = await storageRef.getDownloadURL();

      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('students')
          .doc(studentId)
          .update({
        'profileImageUrl': downloadUrl,
        'profileImageUpdatedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Student photo saved successfully.')),
      );
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('Could not upload student photo: $error'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isUploadingStudentPhoto = false);
    }
  }

  Future<void> _showStudentPhotoOptions(
      String studentId,
      String studentName,
      String? photoUrl,
      ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text('$studentName profile photo'),
              subtitle: const Text('This photo is saved for this child only.'),
            ),
            if (photoUrl != null)
              ListTile(
                leading: const Icon(Icons.visibility_outlined),
                title: const Text('View current photo'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  showDialog<void>(
                    context: context,
                    builder: (dialogContext) => Dialog(
                      child: Stack(
                        children: [
                          InteractiveViewer(
                            child: Image.network(
                              photoUrl,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => const Padding(
                                padding: EdgeInsets.all(24),
                                child: Text('Unable to load this photo.'),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 4,
                            top: 4,
                            child: IconButton(
                              onPressed: () => Navigator.pop(dialogContext),
                              icon: const Icon(Icons.close),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Upload / change photo'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickAndUploadStudentPhoto(studentId);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showProfilePhotoOptions() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Profile Photo',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              if (_parentProfilePhotoBytes != null || _parentProfilePhotoUrl != null)
                ListTile(
                  leading: const Icon(Icons.visibility_outlined),
                  title: const Text('View profile photo'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _showProfilePhoto();
                  },
                ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickParentProfilePhoto();
                },
              ),
              if (_parentProfilePhotoBytes != null || _parentProfilePhotoUrl != null)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text(
                    'Remove photo',
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _removeParentProfilePhoto();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickParentProfilePhoto() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        if (mounted) {
          messenger.showSnackBar(const SnackBar(
            content: Text('Could not read the selected image. Please try again.'),
            backgroundColor: Colors.red,
          ));
        }
        return;
      }
      if (bytes.length > 10 * 1024 * 1024) {
        if (mounted) {
          messenger.showSnackBar(const SnackBar(
            content: Text('Please choose an image smaller than 10 MB.'),
            backgroundColor: Colors.red,
          ));
        }
        return;
      }
      if (parentUid.isEmpty) {
        messenger.showSnackBar(const SnackBar(
          content: Text('Please sign in again to save your profile photo.'),
          backgroundColor: Colors.red,
        ));
        return;
      }

      setState(() => _isUploadingParentPhoto = true);
      final extension = (file.extension ?? 'jpg').toLowerCase();
      final contentType = switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        'heic' => 'image/heic',
        _ => 'image/jpeg',
      };
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('schools')
          .child(AppConfig.schoolId)
          .child('parents')
          .child(parentUid)
          .child('profile.$extension');

      await storageRef.putData(bytes, SettableMetadata(contentType: contentType));
      final downloadUrl = await storageRef.getDownloadURL();
      await _parentDocumentReference().set({
        'profileImageUrl': downloadUrl,
        'profileImageUpdatedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;
      setState(() {
        _parentProfilePhotoBytes = bytes;
        _parentProfilePhotoUrl = downloadUrl;
      });
      messenger.showSnackBar(const SnackBar(
        content: Text('Parent profile photo saved successfully.'),
      ));
    } catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(
        content: Text('Unable to save profile photo: $error'),
        backgroundColor: Colors.red.shade700,
      ));
    } finally {
      if (mounted) setState(() => _isUploadingParentPhoto = false);
    }
  }

  Future<void> _removeParentProfilePhoto() async {
    if (parentUid.isEmpty) return;
    final oldUrl = _parentProfilePhotoUrl;
    try {
      await _parentDocumentReference().set({
        'profileImageUrl': FieldValue.delete(),
        'profileImageUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (oldUrl != null && oldUrl.isNotEmpty) {
        try {
          await FirebaseStorage.instance.refFromURL(oldUrl).delete();
        } catch (error) {
          debugPrint('Old parent photo could not be deleted from Storage: $error');
        }
      }
      if (!mounted) return;
      setState(() {
        _parentProfilePhotoBytes = null;
        _parentProfilePhotoUrl = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile photo removed.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Unable to remove profile photo: $error'),
        backgroundColor: Colors.red.shade700,
      ));
    }
  }

  void _showProfilePhoto() {
    if (_parentProfilePhotoBytes == null && _parentProfilePhotoUrl == null) return;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: _parentProfilePhotoBytes != null
                  ? Image.memory(_parentProfilePhotoBytes!, fit: BoxFit.contain)
                  : Image.network(
                _parentProfilePhotoUrl!,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Unable to load this photo.'),
                ),
              ),
            ),
            IconButton.filledTonal(
              onPressed: () => Navigator.pop(dialogContext),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }

  void _showSelectChildSnackbar() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Please select a child first"),
        backgroundColor: Color(0xFFB83270),
        duration: Duration(seconds: 2),
      ),
    );
  }
  void _switchChild() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const SelectChildPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFFFF6F9),
      appBar: AppBar(
        title: Text(
          'Student Dashboard',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: _responsiveFont(context, 18).clamp(16.0, 20.0),
            letterSpacing: -0.3,
          ),
        ),
        backgroundColor: const Color(0xFFA94373),
        foregroundColor: Colors.white,
        elevation: 3,
        shadowColor: const Color(0xFF7B2855).withValues(alpha: 0.18),
        centerTitle: false,
        scrolledUnderElevation: 0,
        actions: [
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined, size: 22),
                onPressed: () {
                  if (selectedStudentId != null) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => ParentNotificationsPage(
                          studentId: selectedStudentId!,
                        ),
                      ),
                    ).then((_) => _loadUnreadCounts());
                  } else {
                    _showSelectChildSnackbar();
                  }
                },
                tooltip: "Notifications",
              ),
              if (_unreadNotifications > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 14,
                      minHeight: 14,
                    ),
                    child: Text(
                      '$_unreadNotifications',
                      style: const TextStyle(color: Colors.white, fontSize: 9),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      drawer: _buildDrawer(),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() {});
          await _loadUnreadCounts();
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            return StreamBuilder<QuerySnapshot>(
              stream:
              FirebaseFirestore.instance
                  .collection('schools')
                  .doc(AppConfig.schoolId)
                  .collection('students')
                  .where('parentUid', isEqualTo: parentUid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return _buildNoChildrenWidget();
                }

                final students = snapshot.data!.docs;

                // Initialize selected student if not set
                if (selectedStudentId == null && students.isNotEmpty) {
                  if (widget.selectedChildId != null) {
                    QueryDocumentSnapshot? matchingDoc;
                    for (var doc in students) {
                      if (doc.id == widget.selectedChildId) {
                        matchingDoc = doc;
                        break;
                      }
                    }
                    matchingDoc ??= students.first;
                    selectedStudentId = matchingDoc.id;
                    _updateCurrentStudentData(
                      matchingDoc.data() as Map<String, dynamic>,
                    );
                  } else {
                    selectedStudentId = students.first.id;
                    _updateCurrentStudentData(
                      students.first.data() as Map<String, dynamic>,
                    );
                  }
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    _loadUnreadCounts();
                  });
                }

                // Find selected student document
                QueryDocumentSnapshot? selectedDoc;
                for (var doc in students) {
                  if (doc.id == selectedStudentId) {
                    selectedDoc = doc;
                    break;
                  }
                }

                if (selectedDoc == null && students.isNotEmpty) {
                  selectedDoc = students.first;
                  selectedStudentId = selectedDoc.id;
                  _updateCurrentStudentData(
                    selectedDoc.data() as Map<String, dynamic>,
                  );
                }

                if (selectedDoc == null) {
                  return _buildNoChildrenWidget();
                }

                final data = selectedDoc.data() as Map<String, dynamic>;
                _updateCurrentStudentData(data);

                final name = data['name'] ?? "Student";
                final className = data['class'] ?? "";
                final section = data['section'] ?? "";
                final rollNo = data['rollNo'] ?? "";

                return Column(
                  children: [
                    _buildHeader(name, className, section, rollNo, _studentPhotoUrl(data)),
                    if (students.length > 1) _buildChildSelector(students),
                    Container(
                      margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [BoxShadow(color: const Color(0xFF4A183A).withValues(alpha: 0.07), blurRadius: 14, offset: const Offset(0, 5))],
                      ),
                      child: TabBar(
                        controller: _tabController,
                        labelColor: const Color(0xFF4A183A),
                        unselectedLabelColor: Colors.grey,
                        indicatorColor: const Color(0xFFE7A6BD),
                        tabs: const [
                          Tab(
                            icon: Icon(Icons.dashboard, size: 18),
                            text: 'Overview',
                          ),
                          Tab(
                            icon: Icon(Icons.calendar_month, size: 18),
                            text: 'Attendance',
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          SingleChildScrollView(
                            padding: EdgeInsets.all(_responsiveSpace(context, 12)),
                            child: Column(
                              children: [
                                _buildStatsRow(selectedStudentId!),
                                const SizedBox(height: 12),
                                _buildFeeSection(),
                                const SizedBox(height: 12),
                                _buildQuickActions(),
                                const SizedBox(height: 20),
                              ],
                            ),
                          ),
                          _buildAttendanceTab(selectedStudentId!, name),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  void _updateCurrentStudentData(Map<String, dynamic> data) {
    _currentStudentName = data['name'] ?? 'Student';
    _currentClassName = data['class'] ?? '';
    _currentSection = data['section'] ?? '';
    _currentAdmissionNo = data['admissionNo'] ?? '';
  }

  Widget _buildDrawer() {
    return Drawer(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF321025), Color(0xFF7B2855), Color(0xFFB83270)],
              ),
            ),
            child: Column(
              children: [
                Semantics(
                  button: true,
                  label: 'Choose parent profile photo',
                  child: InkWell(
                    onTap: _showProfilePhotoOptions,
                    customBorder: const CircleBorder(),
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: _parentAvatar(radius: _responsiveSpace(context, 34).clamp(28.0, 42.0), showEditBadge: true),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: _showProfilePhotoOptions,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.camera_alt_outlined, size: 14),
                  label: const Text('Choose profile photo', style: TextStyle(fontSize: 11)),
                ),
                const SizedBox(height: 4),
                StreamBuilder<DocumentSnapshot>(
                  stream:
                  FirebaseFirestore.instance
                      .collection('schools')
                      .doc(AppConfig.schoolId)
                      .snapshots(),
                  builder: (context, snapshot) {
                    String schoolName = "School";
                    if (snapshot.hasData && snapshot.data!.exists) {
                      schoolName = snapshot.data!['schoolName'] ?? "School";
                    }
                    return Text(
                      schoolName,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: _responsiveFont(context, 14).clamp(13.0, 16.0),
                        fontWeight: FontWeight.bold,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 4),
                Text(
                  "Student Portal",
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: _responsiveFont(context, 11).clamp(10.0, 12.0),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _drawerItem(
                  icon: Icons.dashboard,
                  title: "Dashboard",
                  onTap: () {
                    Navigator.pop(context);
                    _tabController.animateTo(0);
                  },
                ),
                const Divider(),
                _drawerItem(
                  icon: Icons.calendar_today,
                  title: "Attendance",
                  onTap: () {

                    if (selectedStudentId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => ParentAttendanceViewPage(
                            studentId: selectedStudentId!,
                            studentName: _currentStudentName,
                            className: _currentClassName,
                            section: _currentSection,
                          ),
                        ),
                      );
                    } else {
                      _showSelectChildSnackbar();
                    }
                  },
                ),
                _drawerItem(
                  icon: Icons.switch_account,
                  title: "Switch Child",
                  onTap: () {
                    Navigator.pop(context);
                    _switchChild();
                  },
                ),
                const Divider(),
                _drawerItem(
                  icon: Icons.assignment,
                  title: "Homework",
                  onTap: () {

                    if (selectedStudentId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => ParentHomeworkViewPage(
                            studentId: selectedStudentId!,
                            className: _currentClassName,
                            section: _currentSection,
                          ),
                        ),
                      );
                    } else {
                      _showSelectChildSnackbar();
                    }
                  },
                ),
                _drawerItem(
                  icon: Icons.description_outlined,
                  title: "Report Cards",
                  onTap: () {
                    Navigator.pop(context);
                    if (selectedStudentId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ParentReportCardsPage(
                            studentId: selectedStudentId!,
                            studentName: _currentStudentName,
                          ),
                        ),
                      );
                    } else {
                      _showSelectChildSnackbar();
                    }
                  },
                ),
                _drawerItem(
                  icon: Icons.assessment,
                  title: "Results",
                  onTap: () {

                    if (selectedStudentId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => ParentViewResultsPage(
                            studentId: selectedStudentId!,
                            studentName: _currentStudentName,
                          ),
                        ),
                      );
                    } else {
                      _showSelectChildSnackbar();
                    }
                  },
                ),
                _drawerItem(
                  icon: Icons.schedule,
                  title: "Timetable",
                  onTap: () {

                    if (selectedStudentId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => StudentTimetablePage(
                            studentId: selectedStudentId!,
                            studentName: _currentStudentName,
                            className: _currentClassName,
                            section: _currentSection,
                          ),
                        ),
                      );
                    } else {
                      _showSelectChildSnackbar();
                    }
                  },
                ),
                _drawerItem(
                  icon: Icons.calendar_month,
                  title: "Exam Schedule",
                  onTap: () {

                    if (selectedStudentId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => ParentExamSchedulePage(
                            className: _currentClassName,
                            section: _currentSection,
                          ),
                        ),
                      );
                    } else {
                      _showSelectChildSnackbar();
                    }
                  },
                ),
                _drawerItem(
                  icon: Icons.receipt,
                  title: "Fee History",
                  onTap: () {

                    if (selectedStudentId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) =>
                              FeeHistoryPage(studentId: selectedStudentId!),
                        ),
                      );
                    } else {
                      _showSelectChildSnackbar();
                    }
                  },
                ),
                _drawerItem(
                  icon: Icons.payment,
                  title: "Fee Status",
                  onTap: () {

                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => FeeStatusPage(studentId: selectedStudentId),
                      ),
                    );
                  },
                ),
                _drawerItem(
                  icon: Icons.announcement,
                  title: "Notices",
                  onTap: () {

                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => ParentNoticesPage(
                          className: _currentClassName,
                          section: _currentSection,
                        ),
                      ),
                    );
                  },
                ),
                _drawerItem(
                  icon: Icons.feedback,
                  title: "Complaints",
                  badge:
                  _unreadComplaints > 0
                      ? _unreadComplaints.toString()
                      : null,
                  onTap: () {

                    if (selectedStudentId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => ParentComplaintPage(
                            studentId: selectedStudentId!,
                          ),
                        ),
                      ).then((_) => _loadUnreadCounts());
                    } else {
                      _showSelectChildSnackbar();
                    }
                  },
                ),
                const Divider(),
                _drawerItem(
                  icon: Icons.person,
                  title: "My Profile",
                  onTap: () {

                    if (selectedStudentId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder:
                              (_) => ParentProfilePage(
                            studentId: selectedStudentId!,
                            schoolId: AppConfig.schoolId,
                          ),
                        ),
                      );
                    } else {
                      _showSelectChildSnackbar();
                    }
                  },
                ),
                _drawerItem(
                  icon: Icons.settings,
                  title: "Settings",
                  onTap: () {

                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => ParentSettingsPage(
                          schoolId: AppConfig.schoolId,
                          parentUid: parentUid,
                        ),
                      ),
                    );
                  },
                ),
                const Divider(),
                _drawerItem(
                  icon: Icons.help_outline,
                  title: "Help & Support",
                  onTap: () => _showHelpDialog(),
                ),
                _drawerItem(
                  icon: Icons.info_outline,
                  title: "About",
                  onTap: () => _showAboutDialog(),
                ),
                const Divider(),
                _drawerItem(
                  icon: Icons.logout,
                  title: "Logout",
                  isLogout: true,
                  onTap: () => _logout(context),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              "Version 1.0.0",
              style: TextStyle(color: Colors.grey.shade500, fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }

  Widget _drawerItem({
    required IconData icon,
    required String title,
    VoidCallback? onTap,
    bool isLogout = false,
    String? badge,
  }) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Icon(
        icon,
        size: 20,
        color: isLogout ? Colors.red : const Color(0xFFB83270),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isLogout ? Colors.red : Colors.black87,
          fontWeight: FontWeight.w500,
          fontSize: 13,
        ),
      ),
      trailing:
      badge != null
          ? Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          badge,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
      )
          : null,
      onTap: onTap,
    );
  }

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
        title: const Text("Help & Support"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text("📞 Contact School:"),
            SizedBox(height: 6),
            Text("Phone: +91 98765 43210"),
            Text("Email: support@school.com"),
            SizedBox(height: 12),
            Text("🕒 Support Hours:"),
            SizedBox(height: 6),
            Text("Monday - Friday: 9:00 AM - 5:00 PM"),
            Divider(),
            Text(
              "For urgent issues, please contact the school office directly.",
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              "Close",
              style: const TextStyle(color: Color(0xFFB83270)),
            ),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog() {
    showAboutDialog(
      context: context,
      applicationName: "Smart School Management System",
      applicationVersion: "1.0.0",
      applicationIcon: const Icon(Icons.school, size: 40, color: Color(0xFFB83270)),
      children: const [
        Text(
          "A complete school ERP solution for parents, teachers, and administrators.\n\n"
              "Features:\n"
              "• Real-time attendance tracking\n"
              "• Homework management\n"
              "• Exam results and report cards\n"
              "• Fee payment and tracking\n"
              "• Complaint management\n"
              "• Notifications and announcements\n\n"
              "© 2025 Smart School. All rights reserved.",
        ),
      ],
    );
  }

  Widget _buildNoChildrenWidget() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline_rounded, size: 64, color: Color(0xFFC99AAE)),
            const SizedBox(height: 16),
            Text(
              'No Children Linked',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Please contact the school admin to link your children.',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => _showHelpDialog(),
              icon: const Icon(Icons.support_agent, size: 16),
              label: const Text("Contact Support"),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFB83270),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
      String name,
      String className,
      String section,
      String rollNo,
      String? studentPhotoUrl,
      ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final compact = width < 380;
        // Keep the profile picture at approximately one-quarter of the
        // profile card width while preventing it from becoming too small
        // on phones or excessively large on wide screens.
        final avatarSize = (width * 0.25).clamp(64.0, 220.0).toDouble();
        final horizontalPadding = (width * 0.045).clamp(12.0, 22.0).toDouble();
        final titleSize = _responsiveFont(context, 20).clamp(16.0, 25.0).toDouble();
        final metaSize = _responsiveFont(context, 11).clamp(9.5, 13.0).toDouble();

        return Container(
          width: double.infinity,
          margin: EdgeInsets.fromLTRB(
            _responsiveSpace(context, 12),
            _responsiveSpace(context, 12),
            _responsiveSpace(context, 12),
            _responsiveSpace(context, 8),
          ),
          padding: EdgeInsets.all(horizontalPadding),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF321025), Color(0xFF7B2855), Color(0xFFB83270)],
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4A183A).withValues(alpha: 0.18),
                blurRadius: 16,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: 2,
                top: 2,
                child: Icon(
                  Icons.school_outlined,
                  size: (width * 0.11).clamp(30.0, 48.0).toDouble(),
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: avatarSize,
                        height: avatarSize,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBE3ED),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white, width: 2.5),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: _parentProfilePhotoBytes != null
                              ? Image.memory(
                            _parentProfilePhotoBytes!,
                            key: ValueKey('parent-bytes-${_parentProfilePhotoBytes!.length}'),
                            width: avatarSize,
                            height: avatarSize,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.person_outline_rounded,
                              size: avatarSize * 0.52,
                              color: const Color(0xFF4A183A),
                            ),
                          )
                              : _parentProfilePhotoUrl != null
                              ? Image.network(
                            _parentProfilePhotoUrl!,
                            key: ValueKey(_parentProfilePhotoUrl),
                            width: avatarSize,
                            height: avatarSize,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.person_outline_rounded,
                              size: avatarSize * 0.52,
                              color: const Color(0xFF4A183A),
                            ),
                          )
                              : studentPhotoUrl != null
                              ? Image.network(
                            studentPhotoUrl,
                            key: ValueKey(studentPhotoUrl),
                            width: avatarSize,
                            height: avatarSize,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.person_outline_rounded,
                              size: avatarSize * 0.52,
                              color: const Color(0xFF4A183A),
                            ),
                          )
                              : Icon(
                            Icons.person_outline_rounded,
                            size: avatarSize * 0.52,
                            color: const Color(0xFF4A183A),
                          ),
                        ),
                      ),
                      SizedBox(width: compact ? 10 : 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'STUDENT PORTAL',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: const Color(0xFFFBE3ED),
                                fontSize: metaSize.clamp(9.0, 11.0).toDouble(),
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: titleSize,
                                height: 1.12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              "Your child's academic overview",
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: metaSize,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: _responsiveSpace(context, 16)),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: compact ? 9 : 13,
                      vertical: compact ? 8 : 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.17),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.school_rounded,
                                color: const Color(0xFFFBE3ED),
                                size: metaSize + 6),
                            const SizedBox(width: 6),
                            Text(
                              'Class $className-$section',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: metaSize,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.confirmation_number_rounded,
                                color: const Color(0xFFFBE3ED),
                                size: metaSize + 5),
                            const SizedBox(width: 5),
                            Text(
                              'Roll $rollNo',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: metaSize,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 11),
                  Text(
                    '•  Academic progress and school updates',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: metaSize,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildChildSelector(List<QueryDocumentSnapshot> students) {
    return Container(
      margin: const EdgeInsets.all(10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1D5E1), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'LINKED STUDENTS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 42,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: students.length,
              itemBuilder: (context, index) {
                final doc = students[index];
                final data = doc.data() as Map<String, dynamic>;
                final isSelected = selectedStudentId == doc.id;
                final photoUrl = _studentPhotoUrl(data);

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      selectedStudentId = doc.id;
                      _updateCurrentStudentData(data);
                    });
                    _loadUnreadCounts();
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFB83270)
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFFB83270)
                            : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 13,
                          backgroundColor: isSelected
                              ? Colors.white.withValues(alpha: 0.2)
                              : const Color(0xFFFCEAF1),
                          backgroundImage:
                          photoUrl != null ? NetworkImage(photoUrl) : null,
                          child: photoUrl == null
                              ? Icon(
                            Icons.person,
                            size: 15,
                            color: isSelected ? Colors.white : Colors.grey,
                          )
                              : null,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          data['name']?.toString() ?? 'Student',
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.black87,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(String studentId) {
    return FutureBuilder<int>(
      future: _getPresentCount(studentId),
      builder: (context, presentSnapshot) {
        final present = presentSnapshot.data ?? 0;
        return FutureBuilder<int>(
          future: _getTotalCount(),
          builder: (context, totalSnapshot) {
            final total = totalSnapshot.data ?? 0;
            final attendanceRate =
            total > 0 ? (present / total) * 100 : 0.0;

            final cards = <Widget>[
              _StatCard(
                title: 'Attendance',
                value: '${attendanceRate.toStringAsFixed(1)}%',
                color: const Color(0xFF16866A),
                icon: Icons.check_circle,
              ),
              _StatCard(
                title: 'Homework',
                value: 'View',
                color: const Color(0xFF3979B8),
                icon: Icons.assignment,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ParentHomeworkViewPage(
                        studentId: studentId,
                        className: _currentClassName,
                        section: _currentSection,
                      ),
                    ),
                  );
                },
              ),
              _StatCard(
                title: 'Complaint',
                value: 'Raise',
                color: const Color(0xFFB83270),
                icon: Icons.feedback,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          ParentComplaintPage(studentId: studentId),
                    ),
                  ).then((_) => _loadUnreadCounts());
                },
              ),
            ];

            // Keep all three overview cards in one equally sized row.
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int index = 0; index < cards.length; index++) ...[
                  if (index > 0) const SizedBox(width: 8),
                  Expanded(child: cards[index]),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Future<int> _getPresentCount(String studentId) async {
    final attendanceDates =
    await FirebaseFirestore.instance
        .collection('schools')
        .doc(AppConfig.schoolId)
        .collection('attendance')
        .get();

    int present = 0;
    for (var dateDoc in attendanceDates.docs) {
      final record =
      await dateDoc.reference.collection('records').doc(studentId).get();
      if (record.exists && record.data()?['status'] == 'Present') {
        present++;
      }
    }
    return present;
  }

  Future<int> _getTotalCount() async {
    final attendanceDates =
    await FirebaseFirestore.instance
        .collection('schools')
        .doc(AppConfig.schoolId)
        .collection('attendance')
        .get();
    return attendanceDates.docs.length;
  }

  Future<Map<String, double>> _getFeeData(String studentId) async {
    final fees =
    await FirebaseFirestore.instance
        .collection('schools')
        .doc(AppConfig.schoolId)
        .collection('student_fees')
        .where('studentId', isEqualTo: studentId)
        .get();

    double paid = 0;
    double due = 0;
    for (var doc in fees.docs) {
      final data = doc.data();
      final amount = (data['amount'] ?? 0).toDouble();
      if (data['status'] == 'paid') {
        paid += amount;
      } else {
        due += amount;
      }
    }
    return {'paid': paid, 'due': due};
  }

  Widget _buildStudentDetailsCard(Map<String, dynamic> data) {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFF1D5E1)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.person_outline, color: const Color(0xFFB83270), size: 16),
                SizedBox(width: 6),
                Text(
                  'Student Information',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(height: 12),
            _infoRow('Name', data['name'] ?? 'N/A'),
            _infoRow(
              'Class',
              '${data['class'] ?? ''}-${data['section'] ?? ''}',
            ),
            _infoRow('Roll No', data['rollNo'] ?? 'N/A'),
            if (_currentAdmissionNo.isNotEmpty)
              _infoRow('Admission No', _currentAdmissionNo),
            if (data['fatherName'] != null &&
                data['fatherName'].toString().isNotEmpty)
              _infoRow('Father', data['fatherName']),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: _responsiveSpace(context, 6)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 300;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: narrow ? 82 : 100,
                child: Text(
                  label,
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: _responsiveFont(context, 11).clamp(10.0, 13.0),
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  value,
                  softWrap: true,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: _responsiveFont(context, 11).clamp(10.0, 13.0),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFeeSection() {
    return StreamBuilder<QuerySnapshot>(
      stream:
      FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('student_fees')
          .where('studentId', isEqualTo: selectedStudentId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 80,
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Card(
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Center(
                child: Text(
                  'No fee records found',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
          );
        }

        double totalPaid = 0;
        double totalDue = 0;

        for (var doc in snapshot.data!.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final amount = (data['amount'] ?? 0).toDouble();
          final status = data['status'] ?? 'pending';
          if (status == 'paid') {
            totalPaid += amount;
          } else {
            totalDue += amount;
          }
        }

        return Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFF1D5E1)),
          ),
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.receipt_outlined,
                      color: const Color(0xFFB83270),
                      size: 16,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Fee Summary',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          const Text(
                            'Paid',
                            style: TextStyle(fontSize: 10, color: Colors.grey),
                          ),
                          Text(
                            '₹${totalPaid.toInt()}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF16866A),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 25,
                      color: Colors.grey.shade300,
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          const Text(
                            'Due',
                            style: TextStyle(fontSize: 10, color: Colors.grey),
                          ),
                          Text(
                            '₹${totalDue.toInt()}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.red,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildQuickActions() {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFF1D5E1)),
      ),
      color: Colors.white,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Quick Access',
              style: TextStyle(
                fontSize: _responsiveFont(context, 14).clamp(13.0, 16.0),
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth = constraints.maxWidth;
                final columns = availableWidth < 340
                    ? 2
                    : availableWidth < 620
                    ? 3
                    : 4;
                final screenWidth = MediaQuery.sizeOf(context).width;
                return GridView.count(
                  crossAxisCount: columns,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: screenWidth < 360 ? 8 : 10,
                  mainAxisSpacing: screenWidth < 360 ? 8 : 10,
                  childAspectRatio: availableWidth < 340
                      ? 1.0
                      : availableWidth < 620
                      ? 1.12
                      : 1.28,
                  children: [
                    _actionChip(Icons.calendar_today_outlined, "Attendance", () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ParentAttendanceViewPage(
                            studentId: selectedStudentId!,
                            studentName: _currentStudentName,
                            className: _currentClassName,
                            section: _currentSection,
                          ),
                        ),
                      );
                    }),
                    _actionChip(Icons.assignment_outlined, "Homework", () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ParentHomeworkViewPage(
                            studentId: selectedStudentId!,
                            className: _currentClassName,
                            section: _currentSection,
                          ),
                        ),
                      );
                    }),
                    _actionChip(Icons.assessment_outlined, "Results", () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ParentViewResultsPage(
                            studentId: selectedStudentId!,
                            studentName: _currentStudentName,
                          ),
                        ),
                      );
                    }),
                    _actionChip(Icons.description_outlined, "Report Cards", () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ParentReportCardsPage(
                            studentId: selectedStudentId!,
                            studentName: _currentStudentName,
                          ),
                        ),
                      );
                    }),
                    _actionChip(Icons.schedule_outlined, "Timetable", () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => StudentTimetablePage(
                            studentId: selectedStudentId!,
                            studentName: _currentStudentName,
                            className: _currentClassName,
                            section: _currentSection,
                          ),
                        ),
                      );
                    }),
                    _actionChip(Icons.event_note_outlined, "Exam Schedule", () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ParentExamSchedulePage(
                            className: _currentClassName,
                            section: _currentSection,
                          ),
                        ),
                      );
                    }),
                    _actionChip(Icons.receipt_long_outlined, "Fee History", () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FeeHistoryPage(studentId: selectedStudentId!),
                        ),
                      );
                    }),
                    _actionChip(Icons.payment_outlined, "Fee Status", () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FeeStatusPage(studentId: selectedStudentId),
                        ),
                      );
                    }),
                    _actionChip(Icons.campaign_outlined, "Notices", () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ParentNoticesPage(
                            className: _currentClassName,
                            section: _currentSection,
                          ),
                        ),
                      );
                    }),
                    _actionChip(Icons.feedback_outlined, "Complaint", () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ParentComplaintPage(
                            studentId: selectedStudentId!,
                          ),
                        ),
                      ).then((_) => _loadUnreadCounts());
                    }),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionChip(IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: const Color(0xFFFFF6F9),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          height: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFF0D4E0)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: MediaQuery.sizeOf(context).width < 360 ? 32 : 38,
                height: MediaQuery.sizeOf(context).width < 360 ? 32 : 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFFCEAF1),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: MediaQuery.sizeOf(context).width < 360 ? 17 : 20, color: const Color(0xFF7B2855)),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: _responsiveFont(context, 10).clamp(9.0, 11.5),
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF563347),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAttendanceTab(String studentId, String studentName) {
    return FutureBuilder<QuerySnapshot>(
      future: FirebaseFirestore.instance
          .collectionGroup('records')
          .where('studentId', isEqualTo: studentId)
          .get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final hasRecords = snapshot.hasData && snapshot.data!.docs.isNotEmpty;

        // If no records, show button to go to detailed view
        if (!hasRecords) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.history_edu, size: 64, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                Text(
                  'Tap below to view full attendance history',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ParentAttendanceViewPage(
                          studentId: studentId,
                          studentName: studentName,
                          className: _currentClassName,
                          section: _currentSection,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: const Text('View Attendance History'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFB83270),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        // If records exist, show the attendance summary as before
        int present = 0;
        int absent = 0;
        int late = 0;
        List<Map<String, dynamic>> records = [];

        for (var doc in snapshot.data!.docs) {
          final parentDoc = doc.reference.parent.parent;
          final date = parentDoc?.id ?? '';
          final data = doc.data() as Map<String, dynamic>;
          final status = data['status'] ?? 'Absent';

          if (status == 'Present')
            present++;
          else if (status == 'Late')
            late++;
          else
            absent++;

          if (date.isNotEmpty) {
            records.add({'date': date, 'status': status});
          }
        }

        records.sort((a, b) => b['date'].compareTo(a['date']));
        if (records.length > 10) {
          records = records.sublist(0, 10);
        }

        int total = present + absent + late;
        double attendanceRate = total > 0 ? (present / total) * 100 : 0;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      title: "Present",
                      value: present.toString(),
                      color: const Color(0xFF16866A),
                      icon: Icons.check_circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (late > 0)
                    Expanded(
                      child: _StatCard(
                        title: "Late",
                        value: late.toString(),
                        color: const Color(0xFFB83270),
                        icon: Icons.access_time,
                      ),
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatCard(
                      title: "Absent",
                      value: absent.toString(),
                      color: Colors.red,
                      icon: Icons.cancel,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _StatCard(
                      title: "Rate",
                      value: "${attendanceRate.toStringAsFixed(1)}%",
                      color: const Color(0xFFB83270),
                      icon: Icons.trending_up,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Card(
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Recent Records',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: records.length,
                        separatorBuilder: (_, __) => const Divider(),
                        itemBuilder: (context, index) {
                          final record = records[index];
                          final date = DateTime.tryParse(record['date']) ?? DateTime.now();
                          final status = record['status'];
                          final statusColor = status == 'Present'
                              ? const Color(0xFF16866A)
                              : (status == 'Late' ? const Color(0xFFB83270) : Colors.red);

                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            leading: Icon(
                              status == 'Present'
                                  ? Icons.check_circle
                                  : (status == 'Late' ? Icons.access_time : Icons.cancel),
                              color: statusColor,
                              size: 18,
                            ),
                            title: Text(
                              DateFormat('dd MMM yyyy').format(date),
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                status,
                                style: TextStyle(
                                  color: statusColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ParentAttendanceViewPage(
                                studentId: studentId,
                                studentName: studentName,
                                className: _currentClassName,
                                section: _currentSection,
                              ),
                            ),
                          );
                        },
                        child: const Text('View Full History →', style: TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final Color color;
  final IconData icon;
  final VoidCallback? onTap;

  const _StatCard({
    required this.title,
    required this.value,
    required this.color,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final scale = (screenWidth / 390).clamp(0.72, 1.25).toDouble();
    final iconBoxSize = (35 * scale).clamp(25.0, 44.0).toDouble();
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: EdgeInsets.symmetric(
            horizontal: (7 * scale).clamp(3.0, 10.0).toDouble(),
            vertical: (12 * scale).clamp(8.0, 15.0).toDouble(),
          ),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.23), width: 1.2),
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.08), blurRadius: 9, offset: const Offset(0, 4)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: iconBoxSize,
                height: iconBoxSize,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13)),
                child: Icon(icon, color: color, size: iconBoxSize * 0.55),
              ),
              SizedBox(height: 7 * scale),
              Text(value, style: TextStyle(fontWeight: FontWeight.w700, fontSize: (15 * scale).clamp(12.0, 18.0).toDouble(), color: color), maxLines: 1, overflow: TextOverflow.ellipsis),
              SizedBox(height: 3 * scale),
              Text(title, style: TextStyle(fontSize: (9 * scale).clamp(8.0, 11.0).toDouble(), color: const Color(0xFF806575), fontWeight: FontWeight.w700), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}