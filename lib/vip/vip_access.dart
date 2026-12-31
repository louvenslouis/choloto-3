import '/auth/firebase_auth/auth_util.dart';
import '/backend/backend.dart';

// The cached profile can lag a sign-out or account switch. Older documents
// don't necessarily contain uid, but their path must always match.
UserRecord? get currentVipProfile {
  final profile = currentUserDocument;
  if (!loggedIn ||
      profile == null ||
      profile.reference.id != currentUserUid ||
      (profile.hasUid() && profile.uid != currentUserUid)) {
    return null;
  }
  return profile;
}
