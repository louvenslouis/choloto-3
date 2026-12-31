import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rxdart/rxdart.dart';

import '/services/vip_clock.dart';

bool isConfirmedFreeProfile({
  required String uid,
  required Map<String, dynamic>? data,
  required bool fromCache,
  required bool pendingWrites,
  required DateTime now,
}) {
  if (fromCache || pendingWrites || data == null) return false;
  if (data.containsKey('uid') && data['uid'] != uid) return false;
  final end = data['end_sub'];
  return end is Timestamp && end.toDate().isBefore(now);
}

typedef DrawAdAccount = ({String? freeUid, bool checking});

Stream<DrawAdAccount> watchDrawAdAccount() =>
    FirebaseAuth.instance.authStateChanges().switchMap<DrawAdAccount>((user) {
      const checking = (freeUid: null, checking: true);
      if (user == null || user.isAnonymous) {
        return Stream.value((freeUid: null, checking: false));
      }
      return FirebaseFirestore.instance
          .collection('user')
          .doc(user.uid)
          .snapshots(includeMetadataChanges: true)
          .switchMap<DrawAdAccount>((profile) {
        if (profile.metadata.isFromCache || profile.metadata.hasPendingWrites) {
          return Stream.value(checking);
        }
        return drawAdAccountForProfile(user.uid, profile.data());
      }).startWith(checking);
    }).distinct();

Stream<String?> watchFreeDrawAccount() =>
    watchDrawAdAccount().map((account) => account.freeUid).distinct();

Stream<DrawAdAccount> drawAdAccountForProfile(
    String uid, Map<String, dynamic>? data) {
  final end = data?['end_sub'];
  if (end is! Timestamp || (data!.containsKey('uid') && data['uid'] != uid)) {
    return Stream.value((freeUid: null, checking: false));
  }
  // Preserve the historical strict "before" boundary for ad eligibility.
  return VipClock.instance
      .watch(end.toDate().add(const Duration(milliseconds: 1)))
      .map<DrawAdAccount>((now) {
    if (now == null) return (freeUid: null, checking: true);
    final free = isConfirmedFreeProfile(
        uid: uid, data: data, fromCache: false, pendingWrites: false, now: now);
    return (freeUid: free ? uid : null, checking: false);
  }).distinct();
}
