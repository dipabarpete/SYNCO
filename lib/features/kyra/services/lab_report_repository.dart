import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/backend.dart';
import '../../../models/kyra_message.dart';
import '../models/lab_report_models.dart';

/// Persists confirmed lab reports and Kyra chat history strictly under the
/// signed-in user's Firestore path (`users/{uid}/lab_reports` and
/// `users/{uid}/kyra_chats`). Never logs report data.
class LabReportRepository {
  final FirebaseFirestore? _firestore;

  LabReportRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? Backend.firestore;

  String? get _uid => Backend.auth?.currentUser?.uid;

  CollectionReference<Map<String, dynamic>>? _reportsRef([String? userId]) {
    final db = _firestore;
    final uid = userId ?? _uid;
    if (db == null || uid == null || uid.isEmpty) return null;
    return db.collection('users').doc(uid).collection('lab_reports');
  }

  CollectionReference<Map<String, dynamic>>? _chatsRef([String? userId]) {
    final db = _firestore;
    final uid = userId ?? _uid;
    if (db == null || uid == null || uid.isEmpty) return null;
    return db.collection('users').doc(uid).collection('kyra_chats');
  }

  Stream<List<ConfirmedLabReport>> streamConfirmedReports([String? userId]) {
    final ref = _reportsRef(userId);
    if (ref == null) return Stream.value(const []);
    return ref
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => ConfirmedLabReport.fromMap(d.id, d.data()))
            .toList());
  }

  Future<void> saveConfirmedReport(ConfirmedLabReport report) async {
    final ref = _reportsRef(report.userId);
    if (ref == null) {
      throw StateError('Sign in required to save lab reports.');
    }
    await ref.doc(report.id).set(report.toMap());
  }

  Future<void> deleteReport(String reportId, [String? userId]) async {
    final ref = _reportsRef(userId);
    if (ref == null) return;
    await ref.doc(reportId).delete();
  }

  Future<void> saveChatMessage(KyraMessage message, [String? userId]) async {
    final ref = _chatsRef(userId);
    if (ref == null) return;
    await ref.doc(message.id).set({
      'id': message.id,
      'sender': message.sender.name,
      'text': message.text,
      'timestamp': message.timestamp.toIso8601String(),
    });
  }

  Future<List<KyraMessage>> loadChatMessages([String? userId]) async {
    final ref = _chatsRef(userId);
    if (ref == null) return const [];
    final snap = await ref.orderBy('timestamp', descending: false).get();
    return snap.docs.map((doc) {
      final data = doc.data();
      final senderName = data['sender']?.toString() ?? 'kyra';
      return KyraMessage(
        id: doc.id,
        sender: senderName == 'user' ? KyraSender.user : KyraSender.kyra,
        text: data['text']?.toString() ?? '',
        timestamp:
            DateTime.tryParse(data['timestamp']?.toString() ?? '') ??
                DateTime.now(),
      );
    }).toList();
  }

  Future<void> deleteAllChats([String? userId]) async {
    final ref = _chatsRef(userId);
    if (ref == null) return;
    final snap = await ref.get();
    for (final doc in snap.docs) {
      await doc.reference.delete();
    }
  }
}
