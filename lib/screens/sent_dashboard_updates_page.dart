import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:schoolprojectjan/app_config.dart';

/// Shows dashboard notification entries created by the signed-in sender.
/// Deleting here soft-deletes only the notification/feed entry, never the
/// linked official notice, homework, marks, attendance or report-card record.
class SentDashboardUpdatesPage extends StatelessWidget {
  const SentDashboardUpdatesPage({super.key});

  DateTime? _date(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  bool _isVisible(Map<String, dynamic> data) {
    if (data['isDeleted'] == true) return false;
    final expiry = _date(data['expiresAt']);
    return expiry == null || expiry.isAfter(DateTime.now());
  }

  Future<void> _delete(BuildContext context,
      DocumentReference<Map<String, dynamic>> ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete sent update?'),
        content: const Text(
          'This will hide this dashboard update for all recipients. '
              'The original school record will remain unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete for everyone'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.set({
        'isDeleted': true,
        'deletedAt': FieldValue.serverTimestamp(),
        'deletedBy': FirebaseAuth.instance.currentUser?.uid,
      }, SetOptions(merge: true));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Update deleted for everyone.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete update: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: Text('Please sign in again.')));
    }
    final query = FirebaseFirestore.instance
        .collection('schools')
        .doc(AppConfig.schoolId)
        .collection('notifications')
        .where('senderUid', isEqualTo: uid);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sent Updates'),
        backgroundColor: const Color(0xFF244F9E),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Unable to load sent updates: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs.where((doc) => _isVisible(doc.data())).toList()
            ..sort((a, b) {
              final at = _date(a.data()['createdAt']) ?? DateTime(1970);
              final bt = _date(b.data()['createdAt']) ?? DateTime(1970);
              return bt.compareTo(at);
            });
          if (docs.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.outbox_outlined, size: 56, color: Colors.grey),
                  SizedBox(height: 10),
                  Text('No active sent updates'),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(14),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 9),
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data();
              final expiry = _date(data['expiresAt']);
              final created = _date(data['createdAt']);
              final title = (data['title'] ?? 'Update').toString();
              final message = (data['message'] ?? '').toString();
              return Card(
                elevation: 1,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFEAF0FF),
                    child: Icon(Icons.send_outlined, color: Color(0xFF244F9E)),
                  ),
                  title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(message, maxLines: 3, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 5),
                        Text(
                          '${data['type'] ?? 'general'}'
                              '${created == null ? '' : ' • ${DateFormat('dd MMM yyyy, hh:mm a').format(created)}'}'
                              '${expiry == null ? '' : '\nExpires: ${DateFormat('dd MMM yyyy').format(expiry)}'}',
                          style: TextStyle(fontSize: 11, color: Colors.blueGrey.shade600),
                        ),
                      ],
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete for everyone',
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => _delete(context, doc.reference),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

