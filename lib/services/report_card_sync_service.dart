import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:schoolprojectjan/app_config.dart';

/// Shared persistence layer used by Individual, Bulk and Upload Marks pages.
/// One canonical document per student, exam name and academic year.
class ReportCardSyncService {
  static CollectionReference<Map<String, dynamic>> get reports =>
      FirebaseFirestore.instance
          .collection('schools')
          .doc(AppConfig.schoolId)
          .collection('report_cards');

  static String documentId({
    required String studentId,
    required String examName,
    required String academicYear,
  }) {
    final raw =
        '$studentId|${examName.trim().toLowerCase()}|${academicYear.trim()}';
    return base64Url.encode(utf8.encode(raw)).replaceAll('=', '');
  }

  static DocumentReference<Map<String, dynamic>> reportRef({
    required String studentId,
    required String examName,
    required String academicYear,
  }) =>
      reports.doc(documentId(
        studentId: studentId,
        examName: examName,
        academicYear: academicYear,
      ));

  static Future<DocumentReference<Map<String, dynamic>>> canonicalRef({
    required String studentId,
    required String examName,
    required String academicYear,
  }) async {
    final canonical = reportRef(
      studentId: studentId,
      examName: examName,
      academicYear: academicYear,
    );

    final studentReports =
    await reports.where('studentId', isEqualTo: studentId).get();

    final matches = studentReports.docs.where((doc) {
      final data = doc.data();
      return (data['examName'] ?? '').toString().trim().toLowerCase() ==
          examName.trim().toLowerCase() &&
          (data['academicYear'] ?? '').toString().trim() ==
              academicYear.trim();
    }).toList();

    if (matches.isEmpty ||
        (matches.length == 1 && matches.first.id == canonical.id)) {
      return canonical;
    }

    final canonicalSnapshot = await canonical.get();
    final merged = <String, dynamic>{};
    final subjectByName = <String, Map<String, dynamic>>{};

    final ordered = [...matches];
    ordered.sort((a, b) =>
    a.id == canonical.id ? 1 : (b.id == canonical.id ? -1 : 0));

    for (final doc in ordered) {
      final data = doc.data();
      merged.addAll(data);
      for (final raw in (data['subjects'] as List<dynamic>? ?? const [])) {
        if (raw is Map) {
          final item = Map<String, dynamic>.from(raw);
          final key =
          (item['subjectName'] ?? '').toString().trim().toLowerCase();
          if (key.isNotEmpty) subjectByName[key] = item;
        }
      }
    }

    if (canonicalSnapshot.exists) merged.addAll(canonicalSnapshot.data()!);
    merged['subjects'] = subjectByName.values.toList();
    merged['updatedAt'] = FieldValue.serverTimestamp();

    final batch = FirebaseFirestore.instance.batch();
    batch.set(canonical, merged, SetOptions(merge: true));
    for (final doc in matches) {
      if (doc.id != canonical.id) batch.delete(doc.reference);
    }
    await batch.commit();
    return canonical;
  }

  /// Saving marks never publishes. Only the teacher's explicit publish action
  /// should change the report status to published.
  static Future<void> upsertSubjectMarks({
    required String studentId,
    required String studentName,
    required String className,
    required String section,
    required String examId,
    required String examName,
    required String academicYear,
    required String subjectName,
    required num maxMarks,
    required num obtainedMarks,
    required List<String> allExamSubjects,
    required String teacherId,
    String remarks = '',
  }) async {
    final ref = await canonicalRef(
      studentId: studentId,
      examName: examName,
      academicYear: academicYear,
    );

    await FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(ref);
      final old = snapshot.data() ?? <String, dynamic>{};
      final oldSubjects = (old['subjects'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      final index = oldSubjects.indexWhere((item) =>
      item['subjectName']?.toString().trim().toLowerCase() ==
          subjectName.trim().toLowerCase());

      final subjectData = <String, dynamic>{
        'subjectName': subjectName,
        'maxMarks': maxMarks,
        'obtainedMarks': obtainedMarks,
        'remarks': remarks,
      };

      if (index >= 0) {
        oldSubjects[index] = subjectData;
      } else {
        oldSubjects.add(subjectData);
      }

      final maxTotal = oldSubjects.fold<double>(
          0, (sum, item) =>
      sum + ((item['maxMarks'] as num?)?.toDouble() ?? 0));
      final obtainedTotal = oldSubjects.fold<double>(
          0, (sum, item) =>
      sum + ((item['obtainedMarks'] as num?)?.toDouble() ?? 0));
      final percentage =
      maxTotal > 0 ? obtainedTotal / maxTotal * 100 : 0.0;

      final data = <String, dynamic>{
        'studentId': studentId,
        'studentName': studentName,
        'className': className,
        'section': section,
        'examId': examId,
        'examName': examName,
        'academicYear': academicYear,
        'subjects': oldSubjects,
        'totalMarks': maxTotal,
        'obtainedMarks': obtainedTotal,
        'percentage': double.parse(percentage.toStringAsFixed(2)),
        'grade': _grade(percentage),
        'result': percentage >= 35 ? 'Pass' : 'Fail',
        'teacherId': teacherId,
        'updatedAt': FieldValue.serverTimestamp(),
        'status': 'draft',
      };

      if (!snapshot.exists) {
        data['createdAt'] = FieldValue.serverTimestamp();
      }

      transaction.set(ref, data, SetOptions(merge: true));
    });
  }

  static String _grade(double percentage) {
    if (percentage >= 90) return 'A+';
    if (percentage >= 80) return 'A';
    if (percentage >= 70) return 'B';
    if (percentage >= 60) return 'C';
    if (percentage >= 50) return 'D';
    if (percentage >= 35) return 'E';
    return 'F';
  }
}
