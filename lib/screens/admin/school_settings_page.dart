
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class SchoolSettingsPage extends StatefulWidget {
  final String schoolId;

  const SchoolSettingsPage({super.key, required this.schoolId});

  @override
  State<SchoolSettingsPage> createState() => _SchoolSettingsPageState();
}

class _SchoolSettingsPageState extends State<SchoolSettingsPage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _websiteController = TextEditingController();
  final TextEditingController _establishedYearController =
  TextEditingController();
  final TextEditingController _principalNameController =
  TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploading = false;

  // Support both mobile and web
  XFile? _selectedImage;
  String _logoUrl = "";
  String? _schoolCode;
  Uint8List? _webImageBytes; // For web image preview

  final ImagePicker _picker = ImagePicker();

  // Check platform
  bool get isWeb => kIsWeb;

  @override
  void initState() {
    super.initState();
    _loadSchoolData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _websiteController.dispose();
    _establishedYearController.dispose();
    _principalNameController.dispose();
    super.dispose();
  }

  Future<void> _loadSchoolData() async {
    if (mounted) setState(() => _isLoading = true);

    try {
      final doc =
      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .get();

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;

        _nameController.text = data['schoolName'] ?? "";
        _addressController.text = data['address'] ?? "";
        _phoneController.text = data['phone'] ?? "";
        _emailController.text = data['email'] ?? "";
        _websiteController.text = data['website'] ?? "";
        _establishedYearController.text = data['establishedYear'] ?? "";
        _principalNameController.text = data['principalName'] ?? "";
        _logoUrl = data['logoUrl'] ?? "";
        _schoolCode = data['schoolCode'] ??
            'SCH${widget.schoolId.substring(0, widget.schoolId.length < 4 ? widget.schoolId.length : 4)}';
      }
    } catch (e) {
      _showError("Error loading school data: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ============= UPDATED IMAGE PICKING METHODS =============

  /// ✅ PICK LOGO - Works on all platforms
  Future<void> _pickLogo() async {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "Choose Logo",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                if (!isWeb)
                  _buildImageSourceOption(
                    icon: Icons.camera_alt,
                    label: "Camera",
                    onTap: () async {
                      Navigator.pop(context);
                      final picked = await _picker.pickImage(
                        source: ImageSource.camera,
                        imageQuality: 80,
                      );
                      if (picked != null) {
                        final bytes = await picked.readAsBytes();
                        if (!mounted) return;
                        setState(() {
                          _webImageBytes = bytes;
                          _selectedImage = picked;
                        });
                      }
                    },
                  ),
                _buildImageSourceOption(
                  icon: Icons.photo_library,
                  label: "Gallery",
                  onTap: () async {
                    Navigator.pop(context);
                    // ✅ Use pickImage with proper handling
                    final XFile? picked = await _picker.pickImage(
                      source: ImageSource.gallery,
                      imageQuality: 80,
                    );
                    if (picked != null) {
                      final bytes = await picked.readAsBytes();
                      if (!mounted) return;
                      setState(() {
                        _webImageBytes = bytes;
                        _selectedImage = picked;
                      });
                    }
                  },
                ),
                if (_logoUrl.isNotEmpty || _selectedImage != null)
                  _buildImageSourceOption(
                    icon: Icons.delete,
                    label: "Remove",
                    onTap: () {
                      Navigator.pop(context);
                      setState(() {
                        _selectedImage = null;
                        _logoUrl = "";
                        _webImageBytes = null;
                      });
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageSourceOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 30, color: Colors.blue),
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  /// Uploads the selected logo and creates the school document if it is missing.
  /// readAsBytes + putData works on both Flutter Web and mobile.
  Future<void> _uploadLogo() async {
    if (_selectedImage == null) {
      _showError("Please select an image first");
      return;
    }

    if (!mounted) return;
    setState(() => _isUploading = true);

    try {
      final imageBytes = _webImageBytes ?? await _selectedImage!.readAsBytes();
      // Keep the original extension and MIME type so the browser can decode
      // JPEG/PNG/WebP files correctly after they are uploaded.
      final originalName = _selectedImage!.name;
      final extension = originalName.contains('.')
          ? originalName.split('.').last.toLowerCase()
          : 'jpg';
      final contentType = _selectedImage!.mimeType ??
          (extension == 'png'
              ? 'image/png'
              : extension == 'webp'
              ? 'image/webp'
              : extension == 'gif'
              ? 'image/gif'
              : 'image/jpeg');
      final fileName =
          '${widget.schoolId}_${DateTime.now().millisecondsSinceEpoch}.$extension';
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('school_logos')
          .child(fileName);

      await storageRef.putData(
        imageBytes,
        SettableMetadata(contentType: contentType),
      );
      final url = await storageRef.getDownloadURL();

      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .set({
        'logoUrl': url,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;
      setState(() {
        _logoUrl = url;
        _selectedImage = null;
        // Retain the uploaded bytes for an immediate, reliable preview.
        // The saved download URL is loaded again when this page is reopened.
        _webImageBytes = imageBytes;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Logo uploaded successfully"),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      _showError("Error uploading logo: $e");
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _saveSchool() async {
    if (_nameController.text.trim().isEmpty) {
      _showError("School name is required");
      return;
    }

    setState(() => _isSaving = true);

    try {
      final schoolData = {
        "schoolName": _nameController.text.trim(),
        "address": _addressController.text.trim(),
        "phone": _phoneController.text.trim(),
        "email": _emailController.text.trim(),
        "website": _websiteController.text.trim(),
        "establishedYear": _establishedYearController.text.trim(),
        "principalName": _principalNameController.text.trim(),
        "updatedAt": FieldValue.serverTimestamp(),
      };

      await FirebaseFirestore.instance
          .collection('schools')
          .doc(widget.schoolId)
          .set(schoolData, SetOptions(merge: true));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("School details updated successfully"),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      _showError("Error saving school details: $e");
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
    }
  }

  // ============= FIXED: Get image provider =============

  /// ✅ Get image provider for display - Properly handles null
  ImageProvider? _getImageProvider() {
    if (_webImageBytes != null) {
      return MemoryImage(_webImageBytes!);
    }
    if (_logoUrl.trim().isNotEmpty) {
      // Do not add custom headers here: they can trigger CORS/preflight
      // failures when Firebase Storage images are displayed on Flutter Web.
      return NetworkImage(_logoUrl.trim());
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF5F7FC),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(
        title: const Text(
          'School Settings',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.3),
        ),
        centerTitle: false,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF172554),
        elevation: 0,
        surfaceTintColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Refresh school details',
            onPressed: _isSaving || _isUploading ? null : _loadSchoolData,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1050),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildPageHeader(),
                  const SizedBox(height: 22),
                  _buildLogoSecion(),
                  const SizedBox(height: 18),
                  _buildSchoolInfoCard(),
                  const SizedBox(height: 18),
                  _buildContactInfoCard(),
                  const SizedBox(height: 18),
                  _buildAdditionalInfoCard(),
                  const SizedBox(height: 26),
                  _buildSaveButton(),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      'Your school information is securely stored.',
                      style: TextStyle(
                        color: Colors.blueGrey.shade400,
                        fontSize: 12,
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

  Widget _buildPageHeader() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF172554), Color(0xFF2563EB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1D4ED8).withValues(alpha: 0.16),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            child: const Icon(Icons.tune_rounded, color: Colors.white, size: 27),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Manage your school',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Update your school profile, contact details and branding.',
                  style: TextStyle(
                    color: Color(0xFFDCE8FF),
                    height: 1.35,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogoSecion() {
    final imageProvider = _getImageProvider();
    // Uploaded preview bytes may be retained for immediate display; only a
    // newly picked XFile should show the Upload/Cancel actions.
    final hasPendingImage = _selectedImage != null;

    return _settingsCard(
      icon: Icons.verified_rounded,
      title: 'School Branding',
      subtitle: 'Keep your school identity recognisable across the app.',
      child: Column(
        children: [
          const SizedBox(height: 4),
          InkWell(
            onTap: _isUploading ? null : _pickLogo,
            borderRadius: BorderRadius.circular(22),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F9FE),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE5EAF4)),
              ),
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 124,
                        height: 124,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          border: Border.all(
                            color: const Color(0xFFDCE6F8),
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF1E3A8A).withValues(alpha: 0.10),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: imageProvider != null
                              ? Image(
                            image: imageProvider,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _logoPlaceholder(),
                          )
                              : _logoPlaceholder(),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 2,
                        child: Container(
                          height: 36,
                          width: 36,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2563EB),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            color: Colors.white,
                            size: 17,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    hasPendingImage
                        ? 'New logo selected'
                        : imageProvider == null
                        ? 'Add your school logo'
                        : 'Change school logo',
                    style: const TextStyle(
                      color: Color(0xFF172554),
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Tap to choose an image from ${isWeb ? 'your device' : 'camera or gallery'}',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.blueGrey.shade500, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          if (hasPendingImage) ...[
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: _isUploading ? null : _uploadLogo,
                  icon: _isUploading
                      ? const SizedBox(
                    height: 17,
                    width: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : const Icon(Icons.cloud_upload_rounded, size: 18),
                  label: Text(_isUploading ? 'Uploading...' : 'Upload logo'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _isUploading
                      ? null
                      : () => setState(() {
                    _selectedImage = null;
                    _webImageBytes = null;
                  }),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Cancel'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF475569),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ] else if (_logoUrl.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 16),
                SizedBox(width: 6),
                Text(
                  'Logo saved successfully',
                  style: TextStyle(
                    color: Color(0xFF15803D),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
          if (_logoUrl.isNotEmpty && !hasPendingImage) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _pickLogo,
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: const Text('Remove / replace logo'),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFF64748B)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _logoPlaceholder() {
    return Container(
      color: const Color(0xFFEAF1FF),
      alignment: Alignment.center,
      child: const Icon(
        Icons.school_rounded,
        size: 52,
        color: Color(0xFF2563EB),
      ),
    );
  }

  Widget _buildSchoolInfoCard() {
    return _settingsCard(
      icon: Icons.school_rounded,
      title: 'School Information',
      subtitle: 'The basic details used to identify your institution.',
      child: Column(
        children: [
          _buildSettingField(
            controller: _nameController,
            label: 'School name',
            hint: 'Enter school name',
            icon: Icons.business_rounded,
            required: true,
          ),
          const SizedBox(height: 15),
          _buildSettingField(
            controller: _addressController,
            label: 'School address',
            hint: 'Enter complete address',
            icon: Icons.location_on_outlined,
            maxLines: 3,
          ),
          const SizedBox(height: 15),
          _buildSettingField(
            controller: _principalNameController,
            label: 'Principal name',
            hint: "Enter principal's name",
            icon: Icons.person_outline_rounded,
          ),
          if (_schoolCode != null) ...[
            const SizedBox(height: 17),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFD8E8FF)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.qr_code_rounded, color: Color(0xFF2563EB)),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Text(
                      'School code',
                      style: TextStyle(
                        color: Color(0xFF475569),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SelectableText(
                    _schoolCode!,
                    style: const TextStyle(
                      color: Color(0xFF1D4ED8),
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildContactInfoCard() {
    return _settingsCard(
      icon: Icons.contact_phone_rounded,
      title: 'Contact Information',
      subtitle: 'How parents and visitors can reach your school.',
      child: Column(
        children: [
          _buildSettingField(
            controller: _phoneController,
            label: 'Phone number',
            hint: 'Enter contact number',
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 15),
          _buildSettingField(
            controller: _emailController,
            label: 'Email address',
            hint: 'school@example.com',
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 15),
          _buildSettingField(
            controller: _websiteController,
            label: 'Website',
            hint: 'https://www.example.com',
            icon: Icons.language_rounded,
            keyboardType: TextInputType.url,
          ),
        ],
      ),
    );
  }

  Widget _buildAdditionalInfoCard() {
    return _settingsCard(
      icon: Icons.info_outline_rounded,
      title: 'Additional Information',
      subtitle: 'A few extra details about your institution.',
      child: _buildSettingField(
        controller: _establishedYearController,
        label: 'Established year',
        hint: 'e.g. 2000',
        icon: Icons.calendar_month_outlined,
        keyboardType: TextInputType.number,
      ),
    );
  }

  Widget _settingsCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EDF5)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.035),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF4FF),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: const Color(0xFF2563EB), size: 21),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Color(0xFF172554),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.blueGrey.shade500,
                        fontSize: 11.5,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          child,
        ],
      ),
    );
  }

  Widget _buildSettingField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    bool required = false,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      style: const TextStyle(
        color: Color(0xFF172554),
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        hintText: hint,
        prefixIcon: Padding(
          padding: const EdgeInsetsDirectional.only(start: 12, end: 10),
          child: Icon(icon, color: const Color(0xFF64748B), size: 20),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 48),
        filled: true,
        fillColor: const Color(0xFFFAFBFE),
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 17),
        labelStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
        hintStyle: TextStyle(color: Colors.blueGrey.shade200, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFF3B82F6), width: 1.5),
        ),
      ),
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      height: 56,
      child: FilledButton.icon(
        onPressed: _isSaving || _isUploading ? null : _saveSchool,
        icon: _isSaving
            ? const SizedBox(
          height: 19,
          width: 19,
          child: CircularProgressIndicator(
            color: Colors.white,
            strokeWidth: 2,
          ),
        )
            : const Icon(Icons.save_rounded, size: 20),
        label: Text(
          _isSaving ? 'Saving changes...' : 'Save School Settings',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF2563EB),
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF93B4EE),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          elevation: 0,
        ),
      ),
    );
  }
}
