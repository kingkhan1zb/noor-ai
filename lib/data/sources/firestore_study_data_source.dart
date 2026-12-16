import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'study_remote_data_source.dart';

class FirestoreStudyDataSource implements StudyRemoteDataSource {
  FirestoreStudyDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  static const List<String> userCollections = <String>[
    'bookmarks',
    'readingProgress',
    'readingLog',
    'tajweedProgress',
    'hifzPlans',
    'memorizedVerses',
    'revisionLogs',
    'aiPlans',
    'quizzes',
    'verseNotes',
  ];

  /// Enables native offline persistence. Web uses its own cache and cannot set
  /// this option, so it is deliberately skipped there.
  static Future<void> configurePersistence(FirebaseFirestore firestore) async {
    if (kIsWeb) return;
    try {
      firestore.settings = const Settings(persistenceEnabled: true);
    } catch (error) {
      debugPrint('Noor AI: Firestore persistence unavailable: $error');
    }
  }

  static Map<String, dynamic> _withId(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = Map<String, dynamic>.from(doc.data() ?? <String, dynamic>{});
    data.putIfAbsent('id', () => doc.id);
    return data;
  }

  @override
  Future<Map<String, List<Map<String, dynamic>>>> loadAll(String uid) async {
    final userDoc = await _firestore.collection('users').doc(uid).get();
    final queries = userCollections.map((collection) async {
      final snapshot = await _firestore
          .collection(collection)
          .where('uid', isEqualTo: uid)
          .get(const GetOptions(source: Source.serverAndCache));
      return MapEntry(
        collection,
        snapshot.docs.map(_withId).toList(growable: false),
      );
    });
    final results = await Future.wait(queries);
    return <String, List<Map<String, dynamic>>>{
      'users': userDoc.exists ? <Map<String, dynamic>>[_withId(userDoc)] : <Map<String, dynamic>>[],
      for (final entry in results) entry.key: entry.value,
    };
  }

  @override
  Future<void> upsert({
    required String collection,
    required String docId,
    required Map<String, dynamic> data,
  }) {
    return _firestore.collection(collection).doc(docId).set(data, SetOptions(merge: true));
  }

  @override
  Future<void> remove({required String collection, required String docId}) {
    return _firestore.collection(collection).doc(docId).delete();
  }
}
