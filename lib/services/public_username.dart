import 'package:cloud_firestore/cloud_firestore.dart';

import '/auth/base_auth_user_provider.dart';

const _names = 'publicUsernames';
const usernameVisibilityField = 'show_username';

/// A public byline is resolved only while its content is on screen. The
/// community reader never receives a UID or a private profile.
class PublicUsername {
  const PublicUsername._(this._uid);
  final String _uid;

  static PublicUsername? forUser(Object? uid) =>
      uid is String && uid.isNotEmpty && !uid.contains('/')
          ? PublicUsername._(uid)
          : null;

  Stream<String?> watch() async* {
    final ref = FirebaseFirestore.instance.collection(_names).doc(_uid);
    yield* ref.snapshots(includeMetadataChanges: true).map((snapshot) {
      // A cached document or an uncommitted opt-in isn't proof of consent.
      final data = snapshot.data();
      final name = data?['username'];
      return !snapshot.metadata.isFromCache &&
              !snapshot.metadata.hasPendingWrites &&
              data?.length == 1 &&
              name is String &&
              name.trim().isNotEmpty
          ? name.trim()
          : null;
    }).distinct();
  }

  @override
  bool operator ==(Object other) =>
      other is PublicUsername && other._uid == _uid;

  @override
  int get hashCode => _uid.hashCode;
}

/// Read the latest consent on each transaction retry. A concurrent rename
/// cannot publish a different name from the one shown at opt-in, and a
/// concurrent edit cannot undo an opt-out.
Future<void> saveProfileUsername({
  required String ownerId,
  required String username,
  bool? visible,
  FirebaseFirestore? firestore,
}) async {
  void checkOwner() {
    if (!loggedIn || ownerId.isEmpty || currentUser?.uid != ownerId) {
      throw StateError('Profile changed');
    }
  }

  checkOwner();
  final db = firestore ?? FirebaseFirestore.instance;
  final profile = db.collection('user').doc(ownerId);
  final public = db.collection(_names).doc(ownerId);
  await db.runTransaction<void>((tx) async {
    final data = (await tx.get(profile)).data();
    checkOwner();
    if (data == null || (data.containsKey('uid') && data['uid'] != ownerId)) {
      throw StateError('Profile unavailable');
    }
    final wasVisible = data[usernameVisibilityField] == true;
    final hasName = username.trim().isNotEmpty;
    if (visible == true && (!hasName || username != data['display_name'])) {
      throw StateError('Username changed');
    }
    final publish = visible ?? (wasVisible && hasName);
    tx.update(profile, {
      if (visible == null) 'display_name': username,
      if (visible != null || publish != wasVisible)
        usernameVisibilityField: publish,
    });
    if (publish) {
      tx.set(public, {'username': username});
    } else if (wasVisible || visible == false) {
      tx.delete(public);
    }
  });
}
