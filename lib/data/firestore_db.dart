import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../core/session.dart';

/// Shared Cloud Firestore helpers.
///
/// Data layout (one folder per user):
///   users/{uid}                     name, email
///   users/{uid}/transactions/{id}   type, amount, category, date, note
///   users/{uid}/budgets/{category}  category, monthly_limit
///   users/{uid}/recurring/{id}      type, amount, category, note, day_of_month, last_added
///   users/{uid}/goals/{id}          name, target, saved, created
class FirestoreDb {
  FirestoreDb._();

  static FirebaseFirestore get db => FirebaseFirestore.instance;

  /// users/{uid} of the logged-in user.
  static DocumentReference<Map<String, dynamic>> get userDoc {
    if (Session.uid.isEmpty) throw StateError('No user is logged in');
    return db.collection('users').doc(Session.uid);
  }

  static CollectionReference<Map<String, dynamic>> col(String name) => userDoc.collection(name);

  /// Number ids keep the rest of the app unchanged: the document id is the
  /// number as text (for example "1733734567123456").
  static int _lastId = 0;
  static int newId() {
    var id = DateTime.now().microsecondsSinceEpoch;
    if (id <= _lastId) id = _lastId + 1;
    _lastId = id;
    return id;
  }

  static int idOf(String docId) => int.tryParse(docId) ?? docId.hashCode.abs();

  /// Waits for the server to confirm a write, but not forever: without
  /// internet Firestore saves the change on the phone and uploads it later,
  /// so the app must not freeze waiting for it.
  static Future<void> write(Future<void> action) async {
    try {
      await action.timeout(const Duration(seconds: 4));
    } on TimeoutException {
      debugPrint('Saved on the phone; it will sync when the internet is back.');
    }
  }

  /// Reads a collection (from the server when online, otherwise from the
  /// offline copy on the phone). Each map also gets its 'id'.
  static Future<List<Map<String, dynamic>>> readAll(String name) async {
    final snap = await col(name).get();
    return snap.docs.map((d) => <String, dynamic>{...d.data(), 'id': idOf(d.id)}).toList();
  }

  /// Deletes every document in a collection of the logged-in user.
  static Future<void> clear(String name) async {
    final snap = await col(name).get();
    for (var i = 0; i < snap.docs.length; i += 400) {
      final batch = db.batch();
      for (final d in snap.docs.skip(i).take(400)) {
        batch.delete(d.reference);
      }
      await write(batch.commit());
    }
  }
}
