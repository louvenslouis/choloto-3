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
