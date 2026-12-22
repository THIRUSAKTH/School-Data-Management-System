import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:schoolprojectjan/app_config.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:schoolprojectjan/services/notification_service.dart';

class AdminNoticePostPage extends StatefulWidget {
  const AdminNoticePostPage({super.key});

  @override
  State<AdminNoticePostPage> createState() => _AdminNoticePostPageState();
}

class _AdminNoticePostPageState extends State<AdminNoticePostPage> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();

  String _priority = "Normal";
  String _targetAudience = "All";
  List<String> _selectedClasses = [];
  DateTime? _expiryDate;
  bool _isPinned = false;
  bool _isLoading = false;
  bool _isUploading = false;
  int _visibilityDays = 7;

  // File attachments - Properly typed
  List<Map<String, dynamic>> _attachments = [];
  List<PlatformFile> _selectedFiles = [];
  List<XFile> _selectedImages = [];

  final List<String> _priorityOptions = ["Normal", "Important", "Urgent"];
  final List<String> _audienceOptions = [
    "All",
    "Parents",
    "Teachers",
    "Specific Class",
  ];

  List<String> _availableClasses = [];

  final Map<String, Color> _priorityColors = {
    "Normal": Colors.blue,
    "Important": Colors.orange,
    "Urgent": Colors.red,
  };

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadClasses() async {
    try {
      final classesSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('classes')
          .get();

      if (mounted) {
        setState(() {
          _availableClasses =
              classesSnapshot.docs
                  .map(
                    (doc) =>
                doc['className'] as String? ??
                    doc['class'] as String? ??
                    '',
              )
                  .where((name) => name.isNotEmpty)
                  .toList();
        });
      }
    } catch (e) {
      debugPrint('Error loading classes: $e');
      // Fallback to get classes from students
      _loadClassesFromStudents();
    }
  }

  Future<void> _loadClassesFromStudents() async {
    try {
      final studentsSnapshot =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('students')
          .get();

      final Set<String> uniqueClasses = {};
      for (var doc in studentsSnapshot.docs) {
        final className = doc.data()['class'] as String?;
        if (className != null && className.isNotEmpty) {
          uniqueClasses.add(className);
        }
      }

      if (mounted) {
        setState(() {
          _availableClasses = uniqueClasses.toList()..sort();
        });
      }
    } catch (e) {
      debugPrint('Error loading classes from students: $e');
    }
  }

  // ============= FILE PICKING METHODS =============

  /// ✅ For FILES - using file_picker (NO permissions needed with withData: true)
  Future<void> _pickFiles() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        withData: true, // CRITICAL - gets file data without storage permission
      );
      if (result != null && result.files.isNotEmpty && mounted) {
        setState(() {
          _selectedFiles.addAll(result.files);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("${result.files.length} file(s) selected"),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error picking files: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error selecting files: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// ✅ For IMAGES - using image_picker (Works on Android 13+ without permissions)
  Future<void> _pickImages() async {
    try {
      // pickMultiImage uses system photo picker on Android 13+
      // No READ_MEDIA_IMAGES permission needed!
      final List<XFile> images = await ImagePicker().pickMultiImage();

      if (images.isNotEmpty && mounted) {
        setState(() {
          _selectedImages.addAll(images);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("${images.length} image(s) selected"),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error picking images: $e');
      // Fallback for older Android versions or if pickMultiImage fails
      _pickImagesFallback();
    }
  }

  /// ✅ Fallback for older Android versions or single image selection
  Future<void> _pickImagesFallback() async {
    try {
      final XFile? image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
      );
      if (image != null && mounted) {
        setState(() {
          _selectedImages.add(image);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("1 image selected"),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error picking image fallback: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error selecting image: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _removeSelectedFile(int index) {
    setState(() {
      _selectedFiles.removeAt(index);
    });
  }

  void _removeSelectedImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  void _removeUploadedFile(int index) {
    setState(() {
      _attachments.removeAt(index);
    });
  }

  // ============= FILE UPLOAD METHODS =============

  /// ✅ UPLOAD FILES - Handles both FilePicker and ImagePicker files
  Future<void> _uploadFiles() async {
    if (_selectedFiles.isEmpty && _selectedImages.isEmpty) return;

    setState(() => _isUploading = true);

    // Show progress dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              "Uploading ${_selectedFiles.length + _selectedImages.length} files...",
            ),
          ],
        ),
      ),
    );

    try {
      List<Map<String, dynamic>> uploadedFiles = [];

      // ✅ Upload FilePicker files (documents, PDFs, etc.)
      for (var file in _selectedFiles) {
        try {
          final fileName =
              '${DateTime.now().millisecondsSinceEpoch}_${file.name}';
          final storageRef = FirebaseStorage.instance.ref().child(
            'notices/$fileName',
          );

          UploadTask uploadTask;

          if (kIsWeb && file.bytes != null) {
            uploadTask = storageRef.putData(file.bytes!);
          } else if (file.path != null) {
            uploadTask = storageRef.putFile(File(file.path!));
          } else {
            continue;
          }

          final snapshot = await uploadTask;
          final downloadUrl = await snapshot.ref.getDownloadURL();

          uploadedFiles.add({
            'name': fileName,
            'originalName': file.name,
            'url': downloadUrl,
            'type': _getFileType(file.name),
            'size': file.size,
          });
        } catch (e) {
          debugPrint('Error uploading file: $e');
        }
      }

      // ✅ Upload ImagePicker images
      for (var image in _selectedImages) {
        try {
          final fileName =
              '${DateTime.now().millisecondsSinceEpoch}_${image.name}';
          final storageRef = FirebaseStorage.instance.ref().child(
            'notices/$fileName',
          );

          UploadTask uploadTask;

          if (kIsWeb) {
            final bytes = await image.readAsBytes();
            uploadTask = storageRef.putData(bytes);
          } else {
            uploadTask = storageRef.putFile(File(image.path));
          }

          final snapshot = await uploadTask;
          final downloadUrl = await snapshot.ref.getDownloadURL();

          uploadedFiles.add({
            'name': fileName,
            'originalName': image.name,
            'url': downloadUrl,
            'type': 'image',
            'size': await image.length(),
          });
        } catch (e) {
          debugPrint('Error uploading image: $e');
        }
      }

      Navigator.pop(context); // Close dialog

      if (mounted && uploadedFiles.isNotEmpty) {
        setState(() {
          _attachments.addAll(uploadedFiles);
          _selectedFiles.clear();
          _selectedImages.clear();
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "${uploadedFiles.length} file(s) uploaded successfully",
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else if (uploadedFiles.isEmpty &&
          (_selectedFiles.isNotEmpty || _selectedImages.isNotEmpty)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Failed to upload files. Please try again."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error uploading files: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  String _getFileType(String fileName) {
    final extension = fileName.toLowerCase().split('.').last;
    const images = ['jpg', 'jpeg', 'png', 'gif', 'webp', 'heic'];
    const pdfs = ['pdf'];
    const docs = ['doc', 'docx', 'txt', 'xls', 'xlsx', 'ppt', 'pptx'];

    if (images.contains(extension)) return 'image';
    if (pdfs.contains(extension)) return 'pdf';
    if (docs.contains(extension)) return 'document';
    return 'other';
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    const pageBg = Color(0xFFF4F7FC);
    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF172B4D),
        elevation: 0,
        surfaceTintColor: Colors.white,
        titleSpacing: 20,
        title: const Text(
          'Notice centre',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Preview notice',
            icon: const Icon(Icons.visibility_outlined),
            onPressed: _showPreview,
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              _loadClasses();
              setState(() {});
            },
          ),
          const SizedBox(width: 8),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: Color(0xFFE8EDF5)),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeaderCard(),
                  const SizedBox(height: 22),
                  _buildFormCard(),
                  const SizedBox(height: 18),
                  _buildAttachmentsCard(),
                  const SizedBox(height: 18),
                  _buildOptionsCard(),
                  const SizedBox(height: 26),
                  _buildSubmitButton(),
                  const SizedBox(height: 12),
                  const Center(
                    child: Text(
                      'Review your notice before publishing.',
                      style: TextStyle(
                        color: Color(0xFF7B879B),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF172B4D), Color(0xFF2855A6), Color(0xFF3977C9)],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2855A6).withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: const Icon(
              Icons.campaign_rounded,
              color: Colors.white,
              size: 29,
            ),
          ),
          const SizedBox(width: 18),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Create an announcement',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                SizedBox(height: 7),
                Text(
                  'Share school updates, important reminders and documents with your community.',
                  style: TextStyle(
                    color: Color(0xFFE4EDFF),
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Notice Details",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _titleController,
            decoration: _buildInputDecoration(
              "Enter notice title",
              Icons.title,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _messageController,
            maxLines: 5,
            decoration: _buildInputDecoration(
              "Enter notice details...",
              Icons.description,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(
                Icons.priority_high,
                size: 20,
                color: const Color(0xFF315FA8),
              ),
              const SizedBox(width: 8),
              const Text("Priority:"),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _priority,
                  items:
                  _priorityOptions
                      .map(
                        (p) => DropdownMenuItem(
                      value: p,
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: _priorityColors[p],
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(p),
                        ],
                      ),
                    ),
                  )
                      .toList(),
                  onChanged: (value) => setState(() => _priority = value!),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAttachmentsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Attachments",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isUploading ? null : _pickImages,
                  icon: const Icon(Icons.image),
                  label: const Text("Add Images"),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isUploading ? null : _pickFiles,
                  icon: const Icon(Icons.attach_file),
                  label: const Text("Add Files"),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Selected Images
          if (_selectedImages.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
            const Text(
              "Selected Images:",
              style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
            ),
            const SizedBox(height: 8),
            ..._selectedImages.asMap().entries.map((entry) {
              final index = entry.key;
              final image = entry.value;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.image, size: 20, color: Colors.green),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        image.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close,
                        size: 16,
                        color: Colors.red,
                      ),
                      onPressed: () => _removeSelectedImage(index),
                    ),
                  ],
                ),
              );
            }).toList(),
          ],

          // Selected Files
          if (_selectedFiles.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
            const Text(
              "Selected Files:",
              style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
            ),
            const SizedBox(height: 8),
            ..._selectedFiles.asMap().entries.map((entry) {
              final index = entry.key;
              final file = entry.value;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.insert_drive_file,
                      size: 20,
                      color: Colors.blue,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            file.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            _formatFileSize(file.size),
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close,
                        size: 16,
                        color: Colors.red,
                      ),
                      onPressed: () => _removeSelectedFile(index),
                    ),
                  ],
                ),
              );
            }).toList(),
          ],

          // Upload button
          if (_selectedImages.isNotEmpty || _selectedFiles.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isUploading ? null : _uploadFiles,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child:
                  _isUploading
                      ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : Text(
                    "Upload ${_selectedImages.length + _selectedFiles.length} File(s)",
                  ),
                ),
              ),
            ),

          // Uploaded Attachments
          if (_attachments.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
            const Text(
              "Uploaded Attachments:",
              style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
            ),
            const SizedBox(height: 8),
            ..._attachments.asMap().entries.map((entry) {
              final index = entry.key;
              final attachment = entry.value;
              final isImage = attachment['type'] == 'image';
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isImage ? Colors.green.shade50 : Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      isImage ? Icons.image : Icons.insert_drive_file,
                      size: 20,
                      color: isImage ? Colors.green : Colors.blue,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            attachment['originalName'] ?? attachment['name'],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (attachment['size'] != null)
                            Text(
                              _formatFileSize(attachment['size']),
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.grey,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: Colors.red,
                      ),
                      onPressed: () => _removeUploadedFile(index),
                    ),
                  ],
                ),
              );
            }).toList(),
          ],

          if (_selectedImages.isEmpty &&
              _selectedFiles.isEmpty &&
              _attachments.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: Text(
                  "No attachments added",
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildOptionsCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Additional Options",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.people, size: 20, color: const Color(0xFF315FA8)),
              const SizedBox(width: 8),
              const Text("Target Audience:"),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _targetAudience,
                  items:
                  _audienceOptions
                      .map(
                        (audience) => DropdownMenuItem(
                      value: audience,
                      child: Text(audience),
                    ),
                  )
                      .toList(),
                  onChanged:
                      (value) => setState(() => _targetAudience = value!),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ],
          ),
          if (_targetAudience == "Specific Class") ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),
            const Text(
              "Select Classes",
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            if (_availableClasses.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  "No classes available",
                  style: TextStyle(color: Colors.grey),
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                _availableClasses.map((className) {
                  final isSelected = _selectedClasses.contains(className);
                  return FilterChip(
                    label: Text(className),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        if (selected)
                          _selectedClasses.add(className);
                        else
                          _selectedClasses.remove(className);
                      });
                    },
                    backgroundColor: Colors.grey.shade100,
                    selectedColor: const Color(0xFFDCE8FA),
                  );
                }).toList(),
              ),
          ],
          const SizedBox(height: 16),
          const Text("Dashboard visibility duration",
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          DropdownButtonFormField<int>(
            value: _visibilityDays,
            isExpanded: true,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.visibility_outlined),
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 7, child: Text("7 Days")),
              DropdownMenuItem(value: 15, child: Text("15 Days")),
              DropdownMenuItem(value: 30, child: Text("30 Days")),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _visibilityDays = value);
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.calendar_today,
                size: 20,
                color: const Color(0xFF315FA8),
              ),
              const SizedBox(width: 8),
              const Text("Expiry Date:"),
              const SizedBox(width: 12),
              Expanded(
                child: TextButton(
                  onPressed: _selectExpiryDate,
                  child: Text(
                    _expiryDate == null
                        ? "No expiry (Optional)"
                        : DateFormat('dd MMM yyyy').format(_expiryDate!),
                    style: TextStyle(
                      color:
                      _expiryDate == null ? Colors.grey : const Color(0xFF315FA8),
                    ),
                  ),
                ),
              ),
              if (_expiryDate != null)
                IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: () => setState(() => _expiryDate = null),
                ),
            ],
          ),
          SwitchListTile(
            title: const Text("Pin this notice"),
            subtitle: const Text("Pinned notices appear at the top"),
            value: _isPinned,
            onChanged: (value) => setState(() => _isPinned = value),
            activeColor: const Color(0xFF315FA8),
            contentPadding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }

  Future<void> _selectExpiryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) setState(() => _expiryDate = picked);
  }

  Widget _buildSubmitButton() {
    final isValid =
        _titleController.text.isNotEmpty && _messageController.text.isNotEmpty;
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: _isLoading || !isValid ? null : _publishNotice,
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
            : const Icon(Icons.send),
        label: Text(_isLoading ? "Publishing..." : "Publish Notice"),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF315FA8),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 2,
        ),
      ),
    );
  }

  Future<void> _publishNotice() async {
    if (_titleController.text.trim().isEmpty) {
      _showError("Please enter a title");
      return;
    }
    if (_messageController.text.trim().isEmpty) {
      _showError("Please enter a message");
      return;
    }

    setState(() => _isLoading = true);

    try {
      final adminUser = FirebaseAuth.instance.currentUser;
      final adminName = adminUser?.email?.split('@').first ?? "Admin";

      final noticeData = {
        "title": _titleController.text.trim(),
        "description": _messageController.text.trim(),
        "priority": _priority,
        "category":
        _priority == "Urgent"
            ? "Urgent"
            : (_priority == "Important" ? "Important" : "General"),
        "targetAudience": _targetAudience,
        "selectedClasses":
        _targetAudience == "Specific Class" ? _selectedClasses : [],
        "isPinned": _isPinned,
        "expiryDate":
        _expiryDate != null ? Timestamp.fromDate(_expiryDate!) : null,
        "createdBy": adminName,
        "createdByUid": adminUser?.uid,
        "senderUid": adminUser?.uid,
        "senderRole": "admin",
        "senderName": adminName,
        "visibilityDays": _visibilityDays,
        "expiresAt": Timestamp.fromDate(DateTime.now().add(Duration(days: _visibilityDays))),
        "isDeleted": false,
        "createdAt": FieldValue.serverTimestamp(),
        "updatedAt": FieldValue.serverTimestamp(),
        "isActive": true,
        "viewCount": 0,
        "attachments": _attachments,
      };

      // Save notice to Firestore
      final docRef = await FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('notices')
          .add(noticeData);

      // Send notifications based on target audience
      await _sendNotifications(docRef.id);

      // Also create in-app notifications for all users
      await _createInAppNotifications(docRef.id);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Notice published successfully! Notifications sent."),
            backgroundColor: Colors.green,
          ),
        );
        _clearForm();
      }
    } catch (e) {
      _showError("Error: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendNotifications(String noticeId) async {
    final title = _titleController.text.trim();
    final message = _messageController.text.trim();
    final priority = _priority;

    String notificationBody =
    message.length > 100 ? '${message.substring(0, 100)}...' : message;

    String priorityPrefix = '';
    if (priority == 'Urgent') {
      priorityPrefix = '🔴 URGENT: ';
    } else if (priority == 'Important') {
      priorityPrefix = '🟠 IMPORTANT: ';
    } else {
      priorityPrefix = '📢 ';
    }

    final notificationTitle = '$priorityPrefix$title';

    if (_targetAudience == "All") {
      await Future.wait([
        NotificationService.sendToAllParents(
          title: notificationTitle,
          body: notificationBody,
          type: 'notice',
          data: {'noticeId': noticeId, 'priority': priority},
        ),
        NotificationService.sendToAllTeachers(
          title: notificationTitle,
          body: notificationBody,
          type: 'notice',
          data: {'noticeId': noticeId, 'priority': priority},
        ),
      ]);
      print('✅ Notifications sent to ALL parents and teachers');
    } else if (_targetAudience == "Parents") {
      await NotificationService.sendToAllParents(
        title: notificationTitle,
        body: notificationBody,
        type: 'notice',
        data: {'noticeId': noticeId, 'priority': priority},
      );
      print('✅ Notifications sent to ALL parents');
    } else if (_targetAudience == "Teachers") {
      await NotificationService.sendToAllTeachers(
        title: notificationTitle,
        body: notificationBody,
        type: 'notice',
        data: {'noticeId': noticeId, 'priority': priority},
      );
      print('✅ Notifications sent to ALL teachers');
    } else if (_targetAudience == "Specific Class") {
      for (var className in _selectedClasses) {
        await NotificationService.sendToClass(
          className: className,
          title: notificationTitle,
          body: notificationBody,
          type: 'notice',
          data: {
            'noticeId': noticeId,
            'priority': priority,
            'className': className,
          },
        );
        print('✅ Notifications sent to parents of class: $className');
      }
    }
  }

  Future<void> _createInAppNotifications(String noticeId) async {
    final title = _titleController.text.trim();
    final message = _messageController.text.trim();

    // Get all students to send in-app notifications
    final studentsSnapshot =
    await FirebaseFirestore.instance
        .collection('schools')
        .doc(AppConfig.schoolId)
        .collection('students')
        .get();

    for (var studentDoc in studentsSnapshot.docs) {
      final studentData = studentDoc.data();
      final parentUid = studentData['parentUID'] ?? studentData['parentUid'];

      if (parentUid != null && parentUid.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('schools')
            .doc(AppConfig.schoolId)
            .collection('notifications')
            .add({
          'userId': parentUid,
          'title': title,
          'message': message,
          'type': 'notice',
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
          'deletedFor': [],
          'senderUid': FirebaseAuth.instance.currentUser?.uid,
          'senderRole': 'admin',
          'senderName': FirebaseAuth.instance.currentUser?.email?.split('@').first ?? 'Admin',
          'visibilityDays': _visibilityDays,
          'expiresAt': Timestamp.fromDate(DateTime.now().add(Duration(days: _visibilityDays))),
          'isDeleted': false,
          'additionalData': {'noticeId': noticeId, 'priority': _priority},
        });
      }
    }
  }

  void _clearForm() {
    _titleController.clear();
    _messageController.clear();
    setState(() {
      _priority = "Normal";
      _targetAudience = "All";
      _selectedClasses.clear();
      _isPinned = false;
      _expiryDate = null;
      _visibilityDays = 7;
      _attachments.clear();
      _selectedFiles.clear();
      _selectedImages.clear();
    });
  }

  void _showPreview() {
    if (_titleController.text.isEmpty && _messageController.text.isEmpty) {
      _showError("Add some content to preview");
      return;
    }
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text("Notice Preview"),
        content: Container(
          width: double.maxFinite,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _priorityColors[_priority]?.withOpacity(0.05),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _priorityColors[_priority],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _priority.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (_isPinned)
                    const Icon(
                      Icons.push_pin,
                      size: 16,
                      color: const Color(0xFF315FA8),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                _titleController.text.isEmpty
                    ? "Notice Title"
                    : _titleController.text,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _messageController.text.isEmpty
                    ? "Notice message will appear here..."
                    : _messageController.text,
                style: TextStyle(color: Colors.grey.shade700),
              ),
              if (_attachments.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  "Attachments: ${_attachments.length}",
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                "Target: $_targetAudience",
                style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
              ),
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

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  InputDecoration _buildInputDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: const Color(0xFF5274A8)),
      filled: true,
      fillColor: const Color(0xFFF8FAFD),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE5EAF2)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE5EAF2)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF356AC3), width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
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
    );
  }
}
