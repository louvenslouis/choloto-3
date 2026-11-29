import 'package:firebase_auth/firebase_auth.dart';

import '/app_state.dart';
import '/backend/backend.dart';

enum BingoReaction { positive, negative }

class BingoReactionUnavailableException implements Exception {
  const BingoReactionUnavailableException();
}

class BingoReactionUpdate {
  const BingoReactionUpdate({
    required this.reaction,
    required this.reference,
  });

  final BingoReaction? reaction;
  final DocumentReference? reference;
}

BingoReaction? bingoReactionFromState(BingoStruct bingo) {
  if (!bingo.hasRefGain() || !bingo.hasGagner()) {
    return null;
  }

  return bingo.gagner ? BingoReaction.positive : BingoReaction.negative;
}

Map<String, int> bingoReactionCounterDeltas({
  required BingoReaction? previous,
  required BingoReaction? next,
}) {
  final deltas = <String, int>{};

  if (previous == BingoReaction.positive) {
    deltas['bingoGain'] = -1;
  } else if (previous == BingoReaction.negative) {
    deltas['bingoRater'] = -1;
  }

  if (next == BingoReaction.positive) {
    deltas.update('bingoGain', (value) => value + 1, ifAbsent: () => 1);
  } else if (next == BingoReaction.negative) {
    deltas.update('bingoRater', (value) => value + 1, ifAbsent: () => 1);
  }

  deltas.removeWhere((_, value) => value == 0);
  return deltas;
}

Future<BingoReaction?> toggleCurrentBingoReaction(
  BingoReaction requestedReaction,
) async {
  final update = await toggleBingoReaction(
    bingo: FFAppState().bingo,
    requestedReaction: requestedReaction,
    updateCurrentState: true,
  );
  return update.reaction;
}

// Resolve Firebase's restored session before starting an anonymous session on
// a guest's first vote. Concurrent taps share that authentication request.
Future<User>? _pendingVoter;

Future<User> _resolveVoter() async {
  final auth = FirebaseAuth.instance;
  final restored = await auth.authStateChanges().first;
  final user = restored ?? (await auth.signInAnonymously()).user;
  if (user == null) throw const BingoReactionUnavailableException();
  return user;
}

Future<BingoReactionUpdate> loadBingoReaction(
    DocumentReference bingo, String uid) async {
  final votes = bingo.collection('bingostats');
  const server = GetOptions(source: Source.server);
  final canonical = await votes.doc(uid).get(server);
  if (canonical.data()?['user'] == uid) {
    return BingoReactionUpdate(
        reaction: _storedReaction(canonical.data()),
        reference: canonical.reference);
  }
  final legacy = await votes.where('user', isEqualTo: uid).limit(1).get(server);
  if (legacy.docs.isEmpty) {
    return const BingoReactionUpdate(reaction: null, reference: null);
  }
  final vote = legacy.docs.first;
  return BingoReactionUpdate(
      reaction: _storedReaction(vote.data()), reference: vote.reference);
}

BingoReaction? _storedReaction(Map<String, dynamic>? vote) =>
    switch (vote?['gain']) {
      true => BingoReaction.positive,
      false => BingoReaction.negative,
      _ => null,
    };

Future<BingoReactionUpdate> toggleBingoReaction({
  required BingoStruct bingo,
  required BingoReaction requestedReaction,
  bool updateCurrentState = false,
}) async {
  final publication = bingo.doc;
  if (publication == null) throw const BingoReactionUnavailableException();
  final voter = await (_pendingVoter ??=
      _resolveVoter().whenComplete(() => _pendingVoter = null));
  final uid = voter.uid;
  final profile = UserRecord.collection.doc(uid);
  await maybeCreateUser(voter, userRecordOverride: profile);

  // Released versions used auto-IDs. Resolve the owner's existing document
  // even when this device has no cached vote for the publication.
  final saved = await loadBingoReaction(publication, uid);
  final canonical = publication.collection('bingostats').doc(uid);
  final update = await publication.firestore
      .runTransaction<BingoReactionUpdate>((tx) async {
    var ref = canonical;
    var snapshot = await tx.get(ref);
    final legacy = saved.reference;
    if (!snapshot.exists && legacy != null && legacy.path != canonical.path) {
      final legacyRef = canonical.parent.doc(legacy.id);
      final existing = await tx.get(legacyRef);
      if (existing.exists) {
        ref = legacyRef;
        snapshot = existing;
      }
    }
    final data = snapshot.data();
    if (snapshot.exists && data?['user'] != uid) {
      throw const BingoReactionUnavailableException();
    }
    final previous = _storedReaction(data);
    // A repeated tap deselects only the vote actually shown to this user.
    final removing = bingoReactionFromState(bingo) == requestedReaction &&
        bingo.refGain == ref;
    final next = removing
        ? (previous == requestedReaction ? null : previous)
        : requestedReaction;
    if (next != previous) {
      if (next == null) {
        tx.delete(ref);
      } else {
        tx.set(
            ref,
            createBingostatsRecordData(
                user: uid, gain: next == BingoReaction.positive),
            SetOptions(merge: true));
      }
      tx.update(profile, {
        for (final delta
            in bingoReactionCounterDeltas(previous: previous, next: next)
                .entries)
          'userStats.${delta.key}': FieldValue.increment(delta.value),
      });
    }
    return BingoReactionUpdate(
        reaction: next, reference: next == null ? null : ref);
  });
  if (updateCurrentState &&
      FFAppState().bingo.doc == publication &&
      FirebaseAuth.instance.currentUser?.uid == uid) {
    FFAppState().updateBingoStruct((value) => value
      ..gagner = update.reaction == null
          ? null
          : update.reaction == BingoReaction.positive
      ..refGain = update.reference);
  }
  return update;
}
