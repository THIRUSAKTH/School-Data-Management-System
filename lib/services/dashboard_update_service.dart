import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Metadata and lifecycle helpers for dashboard-only update/notification records.
/// Official records (attendance, homework, exam_results and report_cards) must not
/// be deleted when an item in the dashboard feed expires or is removed.
class DashboardUpdateService {
  DashboardUpdateService._();

  static const List<int> allowedVisibilityDays = <int>[7, 15, 30];

  static DateTime expiryFrom(DateTime createdAt, int visibilityDays) {
    final days = allowedVisibilityDays.contains(visibilityDays)
        ? visibilityDays
        : 7;
    return createdAt.add(Duration(days: days));
  }

  static Map<String, dynamic> senderMetadata({
    required String senderRole,
    required String senderName,
    required int visibilityDays,
    DateTime? createdAt,
  }) {
    final user = FirebaseAuth.instance.currentUser;
    final now = createdAt ?? DateTime.now();
    final days = allowedVisibilityDays.contains(visibilityDays)
        ? visibilityDays
        : 7;
    return <String, dynamic>{
      'senderUid': user?.uid,
      'senderRole': senderRole,
      'senderName': senderName,
      'visibilityDays': days,
      'expiresAt': Timestamp.fromDate(expiryFrom(now, days)),
      'isDeleted': false,
    };
  }

  static bool isVisible(Map<String, dynamic> data, {DateTime? now}) {
    if (data['isDeleted'] == true) return false;
    final rawExpiry = data['expiresAt'];
    DateTime? expiry;
    if (rawExpiry is Timestamp) {
      expiry = rawExpiry.toDate();
    } else if (rawExpiry is DateTime) {
      expiry = rawExpiry;
    }
    return expiry == null || expiry.isAfter(now ?? DateTime.now());
  }

  /// Soft-delete the feed entry for everyone. This deliberately does not delete
  /// the linked official notice/homework/marks/report-card document.
  static Future<void> deleteForEveryone(
      DocumentReference<Map<String, dynamic>> notificationRef,
      ) async {
    await notificationRef.set(<String, dynamic>{
      'isDeleted': true,
      'deletedAt': FieldValue.serverTimestamp(),
      'deletedBy': FirebaseAuth.instance.currentUser?.uid,
    }, SetOptions(merge: true));
  }

  /// Hide the feed entry only for the current recipient.
  static Future<void> deleteForRecipient(
      DocumentReference<Map<String, dynamic>> notificationRef,
      String recipientUid,
      ) async {
    await notificationRef.set(<String, dynamic>{
      'deletedFor': FieldValue.arrayUnion(<String>[recipientUid]),
    }, SetOptions(merge: true));
  }
}
