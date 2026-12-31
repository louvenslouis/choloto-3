const {createHash} = require("node:crypto");
const {https: {HttpsError}} = require("firebase-functions");
const {FieldValue} = require("firebase-admin/firestore");

const windowMs = 30 * 86400000;
const uuid = /^[\da-f]{8}-[\da-f]{4}-4[\da-f]{3}-[89ab][\da-f]{3}-[\da-f]{12}$/;
const valid = value => typeof value === "string" && uuid.test(value);
const digest = value => createHash("sha256").update(value).digest("hex");
const timestamp = () => FieldValue.serverTimestamp();
const personal = id => typeof id === "string" && /^p1_[a-f0-9]{32}$/.test(id);
function personalId(uid, visitorId) {
  const key = JSON.stringify(["choloto-poster-v1",
    uid ? "member" : "guest", uid || visitorId]);
  return "p1_" + digest(key).slice(0, 32);
}

// Only shareId travels in the public link. A guest retains both private
// random values locally until the first authenticated account claims the visit.
function createPosterTracking({firestore}) {
  // Server-only membership check. No raw account or installation ID is stored.
  const deviceRef = (uid, hash) => firestore.collection("posterDevices")
    .doc(digest(JSON.stringify([uid, hash])));
  async function remember(tx, uid, hash) {
    if (!uid) return;
    const ref = deviceRef(uid, hash);
    if (!(await tx.get(ref)).exists) tx.create(ref, {created_at: timestamp()});
  }
  return async (data, context) => {
    const {action, source, shareId, visitorId, visitId, requestId} = data || {};
    const {auth} = context;
    const provider = auth?.token?.firebase?.sign_in_provider;
    const uid = provider && provider !== "anonymous" ? auth.uid : null;
    if (action === "device") {
      if (!uid) throw new HttpsError("unauthenticated", "Sign in to register a device.");
      if (!valid(visitorId) || Object.keys(data).length !== 2) {
        throw new HttpsError("invalid-argument", "Invalid device.");
      }
      await firestore.runTransaction(tx => remember(tx, uid, digest(visitorId)));
      return {ok: true};
    }
    const permanent = personal(shareId);
    const {publicationId = "", ticket = "0"} = data || {};
    const validSource = ["bingo", "croix"].includes(source) ||
      (permanent && ["draw", "community"].includes(source));
    if (permanent && (!validSource || typeof publicationId !== "string" ||
        publicationId.includes("/") || Buffer.byteLength(publicationId) > 1500 ||
        typeof ticket !== "string" || !/^(0|[1-9]\d{0,5})$/.test(ticket) ||
        (source !== "bingo" && ticket !== "0"))) {
      throw new HttpsError("invalid-argument", "Invalid destination.");
    }
    if ((!permanent && !valid(shareId)) || !valid(visitorId) ||
        !["register", "open", "claim"].includes(action) ||
        (action === "register" ? !validSource : !valid(visitId))) {
      throw new HttpsError("invalid-argument", "Invalid poster event.");
    }
    if (action === "claim" && !uid) {
      throw new HttpsError("unauthenticated", "Sign in to claim a visit.");
    }
    const visitor = digest(visitorId);
    // The same public referral code works across every destination. Bind
    // clicks to the exact content registered by the sender, never to a UID
    // or an arbitrary destination supplied by the recipient.
    const linkId = permanent ? digest(JSON.stringify([shareId, source, publicationId, ticket])) : shareId;
    const metadata = permanent ?
      {referral: shareId, publication_id: publicationId, ticket: Number(ticket)} : {};
    const linkRef = firestore.collection(permanent ? "posterLinks" : "posterShares").doc(linkId);
    if (action === "register" && permanent) {
      if (!valid(requestId) || shareId !== personalId(uid, visitorId)) {
        throw new HttpsError("permission-denied", "Invalid poster owner.");
      }
      const eventRef = firestore.collection("posterShares").doc("send_" + requestId);
      await firestore.runTransaction(async tx => {
        const [current, event] = await tx.getAll(linkRef, eventRef);
        if (event.exists) return;
        await remember(tx, uid, visitor);
        if (!current.exists) {
          tx.create(linkRef, {
            ...metadata, source, author_uid: uid, author_hash: visitor, created_at: timestamp(),
          });
        } else if (current.get("author_uid") !== uid || current.get("source") !== source) {
          throw new HttpsError("permission-denied", "Invalid poster owner.");
        }
        tx.create(eventRef, {
          ...metadata, source, author_uid: uid, share_id: linkId, created_at: timestamp(),
          link_created_at: current.exists ? current.get("created_at") : timestamp(),
        });
      });
      return {ok: true};
    }
    // Legacy one-off UUIDs still resolve to their original document.
    if (action === "register") {
      await firestore.runTransaction(async tx => {
        if ((await tx.get(linkRef)).exists) return;
        await remember(tx, uid, visitor);
        tx.create(linkRef, {
          source, author_uid: uid, author_hash: visitor, created_at: timestamp(),
        });
      });
      return {ok: true};
    }

    const visitRef = firestore.collection("posterVisits").doc(digest(visitId));
    return firestore.runTransaction(async tx => {
      const link = (await tx.get(linkRef)).data();
      if (!link) throw new HttpsError("not-found", "Unknown poster.");
      const previous = (await tx.get(visitRef)).data();
      const self = visitor === link.author_hash || (!!uid && uid === link.author_uid) ||
        (!!link.author_uid && (await tx.get(deviceRef(link.author_uid, visitor))).exists);
      // The first device is already known from legacy links. Record any new
      // signed-in device, including a guest who signs in after opening a link.
      if (action === "open" || previous) await remember(tx, uid, visitor);
      if (previous) {
        if (previous.share_id !== linkId || previous.visitor_hash !== visitor) {
          throw new HttpsError("permission-denied", "Invalid visit.");
        }
        if (uid && !previous.user_uid && !previous.self &&
            Date.now() - previous.opened_at.toMillis() <= windowMs) {
          tx.update(visitRef, self ? {self: true} : {user_uid: uid, bound_at: timestamp()});
        }
      } else if (action === "open" && !self) {
        tx.create(visitRef, {
          ...metadata, source: link.source, share_id: linkId, visitor_hash: visitor,
          author_uid: link.author_uid ?? null, link_created_at: link.created_at,
          opened_at: timestamp(),
          ...(uid ? {user_uid: uid, bound_at: timestamp()} : {}),
        });
      }
      // Do not reveal whether another account owns this link or visit.
      return {ok: true};
    });
  };
}

module.exports = {createPosterTracking};
