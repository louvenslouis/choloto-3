import { createHash } from "node:crypto";

// Real client batches and permissions on the direct schema. The caller supplies
// the same local demo users as the historical compatibility suite.
export async function checkCommunityDirect({
  projectId,
  owner,
  other,
  anonymousGuest,
  admin,
  firestoreRequest: read,
  firestoreCommit: commit,
  expectStatus: check,
}) {
  if (projectId !== "demo-choloto")
    throw new Error("Run against demo-choloto only");
  const hash = (s) => createHash("sha256").update(s).digest("hex");
  const path = "communityFeed/" + hash("direct regression");
  const str = (stringValue) => ({ stringValue });
  const bool = (booleanValue) => ({ booleanValue });
  const date = (ms) => ({ timestampValue: new Date(ms).toISOString() });
  const name = (p) =>
    "projects/" + projectId + "/databases/(default)/documents/" + p;
  const write = (p, fields, time) => ({
    update: { name: name(p), fields },
    ...(time && {
      updateTransforms: [{ fieldPath: time, setToServerValue: "REQUEST_TIME" }],
    }),
  });
  const post = (uid, text) => [
    write(path, { removed: bool(false) }, "createdAt"),
    write(path + "/body/post", {
      uid: str(uid),
      text: str(text),
      originalHash: str(hash(text)),
    }),
  ];
  for (const token of [undefined, anonymousGuest.token]) {
    check(
      await commit(post(owner.uid, "Bonjour"), { token }),
      403,
      "publishing requires a member",
    );
  }
  check(
    await commit(post(other.uid, "Bonjour"), { token: owner.token }),
    403,
    "post UID must match its author",
  );
  check(
    await commit([post(owner.uid, "Bonjour")[0]], { token: owner.token }),
    403,
    "body and feed are atomic",
  );
  const forged = post(owner.uid, "Bonjour");
  forged[1].update.fields.media = str("voice");
  forged[1].update.fields.mediaId = str("a".repeat(20));
  check(await commit(forged, { token: owner.token }), 403,
    "only the media service may attach a file");
  const expiry = "communityMediaExpiry/" + "a".repeat(20);
  for (const token of [undefined, owner.token, other.token]) {
    check(await read(expiry, { token }), 403, "cleanup jobs are private");
    check(await commit([write(expiry, { deleteAt: date(Date.now()) })], { token }),
      403, "clients cannot schedule or postpone removal");
  }
  check(
    await commit(post(owner.uid, "Bonjour"), { token: owner.token }),
    200,
    "member publishes",
  );
  check(await read(path + "/body/post"), 200, "guest reads live story");
  const changeText = (text) => ({
    ...write(path + "/body/post", { text: str(text) }),
    updateMask: { fieldPaths: ["text"] },
  });
  check(
    await commit([changeText("Mwen")], { token: other.token }),
    403,
    "only the author edits",
  );
  check(
    await commit([changeText("Mwen")], { token: owner.token }),
    200,
    "author edits",
  );
  const commentPath = path + "/comments/" + hash("one comment");
  const comment = (uid) =>
    write(commentPath, { uid: str(uid), text: str("Salut") }, "createdAt");
  check(await commit([comment(owner.uid)], {}), 403, "guest cannot comment");
  check(
    await commit([comment(other.uid)], { token: owner.token }),
    403,
    "comment UID cannot be forged",
  );
  check(
    await commit([comment(other.uid)], { token: other.token }),
    200,
    "member comments",
  );
  const ban = "communityBans/" + other.uid;
  const bingo = "bingo/public-bingo";
  const bingoComment = bingo + "/comments/" + other.uid;
  const newComment = bingo + "/comments/comment_56780000-0000-4000-8000-000000000001";
  const bingoFields = {
    user: str(other.uid), text: str("Bèl tiraj"), createdAt: date(Date.now()), updatedAt: date(Date.now()),
  };
  const author = { token: other.token };
  check(await commit([write(bingoComment, bingoFields)], author), 200, "comment before suspension");
  const suspension = write(ban, {
    startedAt: date(Date.now()),
    until: date(Date.now() + 86400000),
  });
  check(
    await commit([suspension], { token: owner.token }),
    403,
    "members cannot moderate",
  );
  check(
    await commit([suspension], { token: admin.token }),
    403,
    "unverified legacy admin email cannot moderate",
  );
  check(await commit([suspension], { token: "owner" }), 200, "seed suspension");
  check(await commit([write(newComment, bingoFields)], author), 403, "suspension blocks Bingo comments");
  check(await commit([write(bingoComment, { ...bingoFields, text: str("Edit") })], author),
    403, "suspension blocks legacy Bingo comment edits");
  check(await read(bingoComment, author), 200, "suspended account still reads discussions");
  check(await commit([write(bingo + "/bingostats/suspended-vote",
    { user: str(other.uid), gain: bool(true) })], author), 200, "votes remain available");
  check(await commit([write(bingoComment + "/likes/" + other.uid, {}, "createdAt")], author),
    200, "likes remain available");
  check(await commit([{ delete: name(bingoComment) }], author), 200, "owner deletion remains available");
  check(await commit([write(bingoComment, bingoFields)], author), 403, "legacy creation also blocked");
  check(await commit([write(newComment, { ...bingoFields, user: str(owner.uid) })], { token: owner.token }),
    200, "another member is unaffected");
  const blocked = write(
    path + "/comments/" + hash("suspended"),
    { uid: str(other.uid), text: str("Salut") },
    "createdAt",
  );
  check(
    await commit([blocked], { token: other.token }),
    403,
    "suspended member cannot comment",
  );
  const blockedPost = post(other.uid, "Bonjour").map((entry) => ({
    ...entry,
    update: {
      ...entry.update,
      name: entry.update.name.replace(
        hash("direct regression"),
        hash("suspended post"),
      ),
    },
  }));
  check(
    await commit(blockedPost, { token: other.token }),
    403,
    "suspended member cannot publish",
  );
  check(
    await read(ban, { token: owner.token }),
    403,
    "other suspension is private",
  );
  const key = "m" + hash(path.split("/").pop() + ":" + other.uid);
  check(
    await commit([write(path + "/likes/" + key, { liked: bool(true) })], {
      token: other.token,
    }),
    200,
    "suspended member may like",
  );
  check(
    await commit([write(path + "/reports/" + key, {}, "createdAt")], {
      token: other.token,
    }),
    200,
    "suspended member may report",
  );
  check(
    await read(path + "/reports/" + key, { token: owner.token }),
    403,
    "report is private",
  );
  const memberReport = (uid) => {
    const entry = write(path + "/reports/m" + hash(path.split("/").pop() + ":" + uid), {}, "createdAt");
    entry.updateTransforms.push({ fieldPath: "memberAt", setToServerValue: "REQUEST_TIME" });
    return entry;
  };
  for (const token of [undefined, other.token, anonymousGuest.token]) {
    check(
      await commit([memberReport(owner.uid)], { token }), 403,
      "a member report cannot use another account's key",
    );
  }
  check(
    await commit([memberReport(anonymousGuest.uid)], { token: anonymousGuest.token }), 403,
    "an anonymous Firebase session cannot attest membership",
  );
  const legacyAnonymous = memberReport(anonymousGuest.uid);
  legacyAnonymous.updateTransforms.pop();
  check(
    await commit([legacyAnonymous], { token: anonymousGuest.token }), 200,
    "anonymous sessions may still report for manual review",
  );
  const forgedDate = memberReport(owner.uid);
  forgedDate.updateTransforms.pop();
  forgedDate.update.fields.memberAt = date(Date.now() + 86400000);
  check(
    await commit([forgedDate], { token: owner.token }), 403,
    "the reporter cannot choose the membership timestamp",
  );
  check(
    await commit([memberReport(owner.uid)], { token: owner.token }), 200,
    "new member report keeps the existing path and creation time",
  );
  check(
    await commit([memberReport(owner.uid)], { token: owner.token }), 403,
    "the same account cannot refresh a report",
  );
  const automatic = path + "/review/autoSuspension";
  for (const token of [undefined, anonymousGuest.token, other.token, owner.token]) {
    check(await read(automatic, { token }), 403, "automatic decision is private");
    check(await commit([write(automatic, {}, "processedAt")], { token }), 403,
      "clients cannot preempt automatic moderation");
  }
  const secret = hash("private per-story guest credential"),
    guestKey = "g" + hash(secret);
  const like = write(path + "/likes/" + guestKey, { liked: bool(true) });
  const proof = write(
    path + "/proofs/" + guestKey,
    { secret: str(secret) },
    "at",
  );
  check(
    await commit([like], {}),
    403,
    "public reaction ID alone cannot change a guest reaction",
  );
  check(
    await commit([proof], {}),
    403,
    "a fresh guest credential requires a reaction",
  );
  check(
    await commit([proof, like], {}),
    200,
    "guest commits a scoped reaction",
  );
  const guestReport = write(path + "/reports/" + guestKey, {}, "createdAt");
  guestReport.updateTransforms.push({ fieldPath: "memberAt", setToServerValue: "REQUEST_TIME" });
  check(await commit([proof, guestReport], { token: owner.token }), 403,
    "even a member cannot use guest credentials to add extra member reports");
  guestReport.updateTransforms.pop();
  check(await commit([proof, guestReport], {}), 200, "guest report remains available for review");
  check(
    await read(path + "/proofs/" + guestKey),
    403,
    "guest credential is private",
  );
  check(
    await commit(
      [write(path + "/likes/" + guestKey, { liked: bool(false) })],
      {},
    ),
    403,
    "old proof cannot be reused",
  );
  check(await commit([write(ban, {
    startedAt: date(Date.now() - 86401000), until: date(Date.now() - 1000),
  })], { token: "owner" }), 200, "simulate the end of a 24-hour suspension");
  check(await commit([blocked], { token: other.token }), 200,
    "the suspended member can comment again without deleting the expired ban");
  check(await commit([write(bingoComment, bingoFields)], author), 200, "Bingo commenting resumes too");
  const legacyBan = "communitySuspensions/" + hash(JSON.stringify(["auth", other.uid]));
  check(await commit([write(legacyBan, { until: { integerValue: String(Date.now() + 60000) } })],
    { token: "owner" }), 200, "seed original callable suspension");
  check(await commit([write(bingoComment, { ...bingoFields, text: str("Edit") })], author), 403,
    "the original callable's suspension also applies to Bingo comments");
  check(await commit(blockedPost, author), 403, "legacy suspension also blocks direct publication");
  check(await commit([{ delete: name(legacyBan) }], { token: "owner" }), 200, "lift original ban");
  check(await commit([write(bingoComment, { ...bingoFields, text: str("Edit") })], author), 200,
    "comment editing restored after lift");

  // Suspensions keep the legacy feed index readable but hide all content.
  const mask = write(path, {
    removed: { nullValue: null },
    suspendedUntil: date(Date.now() + 60000),
    ownerTag: str(hash("community-owner:" + path.split("/").pop() + ":" + owner.uid)),
  });
  mask.updateMask = { fieldPaths: Object.keys(mask.update.fields) };
  check(await commit([mask], { token: owner.token }), 403, "an author cannot forge a suspension");
  check(await commit([mask], { token: "owner" }), 200, "suspend visibility");
  for (const token of [undefined, other.token, anonymousGuest.token]) {
    check(await read(path, { token }), 200, "legacy pagination remains readable");
    check(await read(path + "/body/post", { token }), 403, "hidden story by direct link");
    check(await read(commentPath, { token }), 403, "hidden discussion");
  }
  check(await read(path + "/body/post", { token: owner.token }), 200, "owner may access hidden story");
  check(await commit([write(path + "/likes/" + key, { liked: bool(false) })], { token: other.token }),
    403, "third parties cannot react to a hidden story");
  check(await commit([{
    ...write(path, { removed: bool(false) }), updateMask: { fieldPaths: ["removed"] },
  }], { token: owner.token }), 403, "an owner cannot restore visibility");
  mask.update.fields.suspendedUntil = date(Date.now() - 1000);
  check(await commit([mask], { token: "owner" }), 200, "visibility suspension expires");
  check(await read(path + "/body/post"), 200, "a still-live story is readable after expiry");
  const old = write(path, {
    createdAt: date(Date.now() - 86401000),
    removed: bool(false),
  });
  check(await commit([old], { token: "owner" }), 200, "seed expired index");
  for (const token of [undefined, owner.token, anonymousGuest.token]) {
    check(
      await read(path + "/body/post", { token }),
      403,
      "expired story text is inaccessible",
    );
    check(
      await read(commentPath, { token }),
      403,
      "expired comment is inaccessible",
    );
  }
  check(
    await commit([changeText("Non")], { token: owner.token }),
    403,
    "expired post is immutable to members",
  );
  console.log(
    "Direct Community permissions, UID ownership, guest interactions, suspension and 24h expiry passed.",
  );
}
