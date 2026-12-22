import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:schoolprojectjan/app_config.dart';

/// Shows one sent-update entry per published notice.
///
/// Recipient notification documents remain separate so each parent keeps
/// their own read state. Entries sharing the same noticeId are grouped here.
class SentDashboardUpdatesPage extends StatelessWidget {
  const SentDashboardUpdatesPage({super.key});

  DateTime? _date(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  String? _noticeId(Map<String, dynamic> data) {
    final additionalData = data['additionalData'];
    if (additionalData is Map) {
      final value = additionalData['noticeId'];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString();
      }
    }
    final directValue = data['noticeId'];
    if (directValue != null && directValue.toString().trim().isNotEmpty) {
      return directValue.toString();
    }
    return null;
  }

  bool _isVisible(Map<String, dynamic> data) {
    if (data['isDeleted'] == true) return false;
    final expiry = _date(data['expiresAt']);
    return expiry == null || expiry.isAfter(DateTime.now());
  }

  /// Marks every recipient copy of the same notice as deleted.
  /// Does not delete the original document in the notices collection.
  Future<void> _deleteNotice(
      BuildContext context,
      List<QueryDocumentSnapshot<Map<String, dynamic>>> relatedDocs,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete sent update?'),
        content: const Text(
          'This hides this notice from all recipients. '
              'The original notice in the school Notices collection remains unchanged.',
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
      final firestore = FirebaseFirestore.instance;
      // Firestore batches support at most 500 writes.
      for (var start = 0; start < relatedDocs.length; start += 450) {
        final batch = firestore.batch();
        final end = (start + 450 < relatedDocs.length)
            ? start + 450
            : relatedDocs.length;

        for (final doc in relatedDocs.sublist(start, end)) {
          batch.set(
            doc.reference,
            {
              'isDeleted': true,
              'deletedAt': FieldValue.serverTimestamp(),
              'deletedBy': FirebaseAuth.instance.currentUser?.uid,
            },
            SetOptions(merge: true),
          );
        }
        await batch.commit();
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Update deleted for all recipients.')),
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
      return const Scaffold(
        body: Center(child: Text('Please sign in again.')),
      );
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
            return Center(
              child: Text('Unable to load sent updates: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final allVisibleDocs = snapshot.data!.docs
              .where((doc) => _isVisible(doc.data()))
              .toList();

          // Group recipient copies by noticeId. Legacy records without a
          // noticeId are kept individually rather than incorrectly merged.
          final Map<String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>
          grouped = {};

          for (final doc in allVisibleDocs) {
            final noticeId = _noticeId(doc.data());
            final groupKey = noticeId == null
                ? 'legacy_${doc.id}'
                : 'notice_$noticeId';
            grouped.putIfAbsent(groupKey, () => []).add(doc);
          }

          final groups = grouped.values.toList()
            ..sort((a, b) {
              DateTime dateOf(
                  List<QueryDocumentSnapshot<Map<String, dynamic>>> group,
                  ) {
                var latest = DateTime(1970);
                for (final doc in group) {
                  final date = _date(doc.data()['createdAt']);
                  if (date != null && date.isAfter(latest)) latest = date;
                }
                return latest;
              }

              return dateOf(b).compareTo(dateOf(a));
            });

          if (groups.isEmpty) {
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
            itemCount: groups.length,
            separatorBuilder: (_, __) => const SizedBox(height: 9),
            itemBuilder: (context, index) {
              final relatedDocs = groups[index];

              // Use the most recently created recipient copy as the display
              // representative for this notice.
              relatedDocs.sort((a, b) {
                final at = _date(a.data()['createdAt']) ?? DateTime(1970);
                final bt = _date(b.data()['createdAt']) ?? DateTime(1970);
                return bt.compareTo(at);
              });

              final representative = relatedDocs.first;
              final data = representative.data();
              final expiry = _date(data['expiresAt']);
              final created = _date(data['createdAt']);
              final title = (data['title'] ?? 'Update').toString();
              final message = (data['message'] ?? '').toString();

              return Card(
                elevation: 1,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFEAF0FF),
                    child: Icon(
                      Icons.send_outlined,
                      color: Color(0xFF244F9E),
                    ),
                  ),
                  title: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          message,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${data['type'] ?? 'general'}'
                              '${created == null ? '' : ' • ${DateFormat('dd MMM yyyy, hh:mm a').format(created)}'}'
                              '${expiry == null ? '' : '\nExpires: ${DateFormat('dd MMM yyyy').format(expiry)}'}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.blueGrey.shade600,
                          ),
                        ),
                        if (relatedDocs.length > 1) ...[
                          const SizedBox(height: 5),
                          Text(
                            'Sent to ${relatedDocs.length} recipient records',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.blueGrey.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete for everyone',
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                    ),
                    onPressed: () => _deleteNotice(context, relatedDocs),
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
