import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/reminder.dart';

class ReminderService {
  ReminderService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _remindersRef(String userId) {
    return _firestore.collection('users').doc(userId).collection('reminders');
  }

  Stream<List<Reminder>> watchReminders(String userId) {
    return _remindersRef(userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Reminder.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Future<Reminder> createReminder(Reminder reminder) async {
    final docRef = _remindersRef(reminder.userId).doc();
    final now = DateTime.now();
    final created = reminder.copyWith(
      id: docRef.id,
      createdAt: now,
      updatedAt: now,
    );
    await docRef.set(created.toMap());
    return created;
  }

  Future<void> updateReminder(Reminder reminder) async {
    final updated = reminder.copyWith(updatedAt: DateTime.now());
    await _remindersRef(reminder.userId).doc(reminder.id).update(updated.toMap());
  }

  Future<void> updateStatus({
    required String userId,
    required String reminderId,
    required ReminderStatus status,
  }) async {
    await _remindersRef(userId).doc(reminderId).update({
      'status': status.name,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteReminder({
    required String userId,
    required String reminderId,
  }) async {
    await _remindersRef(userId).doc(reminderId).delete();
  }
}
