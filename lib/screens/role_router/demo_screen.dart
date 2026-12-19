
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:schoolprojectjan/screens/get_started.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'role_select_screen.dart';

class DemoScreen extends StatefulWidget {
  const DemoScreen({super.key});

  @override
  State<DemoScreen> createState() => _DemoScreenState();
}

class _DemoScreenState extends State<DemoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _schoolNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _messageController = TextEditingController();

  bool _isSubmitting = false;
  bool _hasSubmitted = false;

  // IMPORTANT: Use a newly generated Telegram bot token.
  // The previously supplied token was exposed in the shared code.
  static const String _botToken = 'YOUR_NEW_BOT_TOKEN';
  static const String _chatId = '5230749142';

  static const Color primary = Color(0xFF0F9B8E);
  static const Color secondary = Color(0xFF1EC8D9);
  static const Color dark = Color(0xFF243B43);
  static const Color background = Color(0xFFF5F8FA);

  @override
  void initState() {
    super.initState();
    _checkSubmissionStatus();
  }

  Future<void> _checkSubmissionStatus() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    setState(() {
      _hasSubmitted = prefs.getBool('hasSubmittedLead') ?? false;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _schoolNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _sendTelegramNotification({
    required String name,
    required String schoolName,
    required String email,
    required String phone,
    required String message,
  }) async {
    try {
      final String text = """
🎉 *NEW SCHOOL DEMO REQUEST!* 🎉

🏫 *School:* $schoolName
👤 *Contact:* $name
📧 *Email:* $email
📞 *Phone:* $phone
💬 *Message:* ${message.isEmpty ? 'No message' : message}
📅 *Time:* ${DateTime.now().toString()}

*Action Required:* Contact this school immediately!

#Lead #DemoRequest #SchoolManagement
""";

      final url = "https://api.telegram.org/bot$_botToken/sendMessage";

      final response = await http.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'chat_id': _chatId,
          'text': text,
          'parse_mode': 'Markdown',
        }),
      );

      if (response.statusCode == 200) {
        debugPrint("Telegram notification sent successfully!");
      } else {
        debugPrint("Telegram error: ${response.body}");
      }
    } catch (e) {
      debugPrint("Telegram error: $e");
    }
  }

  Future<void> _submitLead() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final String name = _nameController.text.trim();
      final String schoolName = _schoolNameController.text.trim();
      final String email = _emailController.text.trim().toLowerCase();
      final String phone = _phoneController.text.trim();
      final String message = _messageController.text.trim();

      await FirebaseFirestore.instance.collection('leads').add({
        'name': name,
        'schoolName': schoolName,
        'email': email,
        'phone': phone,
        'message': message,
        'status': 'new',
        'createdAt': FieldValue.serverTimestamp(),
        'source': 'Demo App',
        'isContacted': false,
      });

      debugPrint("Lead saved to Firestore");

      await _sendTelegramNotification(
        name: name,
        schoolName: schoolName,
        email: email,
        phone: phone,
        message: message,
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('hasSubmittedLead', true);
      await prefs.setBool('skipDemo', true);

      if (mounted) {
        _showSuccessDialog();
      }
    } catch (e) {
      debugPrint("Error: $e");

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error: ${e.toString()}"),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 30),
            SizedBox(width: 10),
            Text("Thank You!"),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Our team will contact you soon.",
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "📧 What happens next?",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    "1. You'll receive a confirmation email\n"
                        "2. Our sales team will call you within 24 hours\n"
                        "3. We'll schedule a personalized demo\n"
                        "4. Get your customized school app",
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => const RoleSelectScreen(),
                ),
              );
            },
            child: const Text("Continue to Demo"),
          ),
        ],
      ),
    );
  }

  void _skipToApp() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('skipDemo', true);

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const RoleSelectScreen(),
      ),
    );
  }

  // --------------------------------------------------
  // MAIN UI DESIGN
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: primary,
            size: 20,
          ),
          onPressed: () {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => const GetStarted(),
              ),
            );
          },
        ),
        title: const Text(
          "Get Your School App",
          style: TextStyle(
            color: dark,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        centerTitle: true,
      ),

      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 650;

          return SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 45 : 20,
              vertical: 22,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 650),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [

                    // SUBMISSION STATUS
                    if (_hasSubmitted)
                      Container(
                        padding: const EdgeInsets.all(15),
                        margin: const EdgeInsets.only(bottom: 20),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.green.shade200,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle,
                              color: Colors.green.shade700,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                "Thank you for your interest! Our team will contact you soon.",
                                style: TextStyle(
                                  color: Colors.green.shade700,
                                  fontWeight: FontWeight.w500,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // HERO CARD
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 28,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [primary, secondary],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: primary.withValues(alpha: 0.20),
                            blurRadius: 20,
                            offset: const Offset(0, 9),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Container(
                            height: 85,
                            width: 85,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.3),
                              ),
                            ),
                            child: const Icon(
                              Icons.school_rounded,
                              size: 48,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            "Get Your Own School App",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            "Try the demo then get a fully customized app for your school",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 25),

                    // FORM CARD
                    Container(
                      padding: EdgeInsets.all(isWide ? 28 : 20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: const Color(0xFFE8EFF1),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.045),
                            blurRadius: 22,
                            offset: const Offset(0, 7),
                          ),
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [

                            const Text(
                              "School Details",
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: dark,
                              ),
                            ),

                            const SizedBox(height: 6),

                            Text(
                              "Please fill in your details below",
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.blueGrey.shade400,
                              ),
                            ),

                            const SizedBox(height: 25),

                            _buildTextField(
                              controller: _nameController,
                              label: "Your Name *",
                              icon: Icons.person_outline_rounded,
                            ),

                            const SizedBox(height: 19),

                            _buildTextField(
                              controller: _schoolNameController,
                              label: "School Name *",
                              icon: Icons.school_outlined,
                            ),

                            const SizedBox(height: 19),

                            _buildTextField(
                              controller: _emailController,
                              label: "Email Address *",
                              icon: Icons.email_outlined,
                              keyboardType: TextInputType.emailAddress,
                            ),

                            const SizedBox(height: 19),

                            _buildTextField(
                              controller: _phoneController,
                              label: "Phone Number *",
                              icon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                            ),

                            const SizedBox(height: 19),

                            _buildTextField(
                              controller: _messageController,
                              label: "Message (Optional)",
                              icon: Icons.message_outlined,
                              maxLines: 3,
                            ),

                            const SizedBox(height: 28),

                            // SUBMIT BUTTON
                            SizedBox(
                              width: double.infinity,
                              height: 56,
                              child: ElevatedButton(
                                onPressed: _isSubmitting
                                    ? null
                                    : _submitLead,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primary,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor:
                                  primary.withValues(alpha: 0.5),
                                  elevation: 3,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                ),
                                child: _isSubmitting
                                    ? const SizedBox(
                                  height: 22,
                                  width: 22,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                                    : const Text(
                                  "Get Your School App",
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 12),

                            // TRY DEMO
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: OutlinedButton(
                                onPressed: _skipToApp,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: primary,
                                  side: const BorderSide(
                                    color: primary,
                                    width: 1.2,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Text(
                                  "Try Demo First",
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: dark,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 25),

                    // WHAT YOU WILL GET CARD
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFFE8EFF1),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.workspace_premium_rounded,
                                color: primary,
                                size: 23,
                              ),
                              SizedBox(width: 10),
                              Text(
                                "What You'll Get:",
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17,
                                  color: dark,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 18),

                          _infoRow(
                            Icons.verified_rounded,
                            "Your own branded app with school logo",
                          ),

                          _infoRow(
                            Icons.color_lens_rounded,
                            "Custom colors & school name",
                          ),

                          _infoRow(
                            Icons.store_rounded,
                            "Published on Google Play Store",
                          ),

                          _infoRow(
                            Icons.security_rounded,
                            "Secure & dedicated database",
                          ),

                          _infoRow(
                            Icons.support_agent_rounded,
                            "Free support & lifetime updates",
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 25),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // --------------------------------------------------
  // PROFESSIONAL TEXT FIELD
  // --------------------------------------------------

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      style: const TextStyle(
        fontSize: 14,
        color: dark,
        fontWeight: FontWeight.w500,
      ),
      validator: (value) {
        if (label.contains('*') &&
            (value == null || value.isEmpty)) {
          return "This field is required";
        }

        if (label.contains('Email') &&
            value != null &&
            value.isNotEmpty) {
          if (!value.contains('@') || !value.contains('.')) {
            return "Enter valid email";
          }
        }

        if (label.contains('Phone') &&
            value != null &&
            value.isNotEmpty) {
          if (value.length < 10) {
            return "Enter valid phone number";
          }
        }

        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: Colors.blueGrey.shade500,
          fontSize: 13,
        ),
        prefixIcon: Icon(
          icon,
          color: primary,
          size: 21,
        ),
        filled: true,
        fillColor: const Color(0xFFF7FAFB),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: Color(0xFFE3EBED),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: Color(0xFFE3EBED),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: primary,
            width: 1.6,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: Colors.redAccent,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: Colors.redAccent,
            width: 1.5,
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // INFORMATION ROW
  // --------------------------------------------------

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 27,
            width: 27,
            decoration: BoxDecoration(
              color: const Color(0xFFE8F7F2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 16,
              color: primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 12,
                  color: dark,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
