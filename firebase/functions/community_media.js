const {createHash} = require("node:crypto");
const {gunzipSync} = require("node:zlib");
const {Timestamp} = require("firebase-admin/firestore");
const {lifetime} = require("./community_retention");

const hash = (value) => createHash("sha256").update(value).digest("hex");
const postPattern = /^[a-f0-9]{64}$/;
const types = {image: "image/jpeg", voice: "audio/wav"};
const maxVoiceBytes = 480044;

// The app converts JPEG/PNG to a still JPEG without EXIF and records mono PCM.
// Bound dimensions before exposing any file to the public viewer.
function mediaType(bytes, type) {
  if (!Buffer.isBuffer(bytes)) return null;
  const n = bytes.length;
  if (type === types.voice && n >= 60 && n <= maxVoiceBytes && n % 2 === 0 &&
      bytes.toString("latin1", 0, 4) === "RIFF" && bytes.readUInt32LE(4) === n - 8 &&
      bytes.toString("latin1", 8, 16) === "WAVEfmt " && bytes.readUInt32LE(16) === 16 &&
      bytes.readUInt16LE(20) === 1 && bytes.readUInt16LE(22) === 1 &&
      bytes.readUInt32LE(24) === 8000 && bytes.readUInt32LE(28) === 16000 &&
      bytes.readUInt16LE(32) === 2 && bytes.readUInt16LE(34) === 16 &&
      bytes.toString("latin1", 36, 40) === "data" && bytes.readUInt32LE(40) === n - 44) {
    return "voice";
  }
  if (type !== types.image || n < 32 || n > 600000 ||
      bytes.readUInt16BE(0) !== 0xffd8 || bytes.readUInt16BE(n - 2) !== 0xffd9) return null;
  let frame = false;
  for (let i = 2; i + 4 < n && bytes[i] === 0xff;) {
    const marker = bytes[i + 1];
    const length = bytes.readUInt16BE(i + 2);
    if (length < 2 || i + 2 + length >= n - 2) return null;
    if (marker === 0xda) return frame && length >= 8 ? "image" : null;
    if (marker === 0xc0 || marker === 0xc2) {
      if (length < 11 || frame) return null;
      const h = bytes.readUInt16BE(i + 5), w = bytes.readUInt16BE(i + 7);
      if (!h || !w || h > 1600 || w > 1600) return null;
      frame = true;
    }
    i += length + 2;
  }
  return null;
}

class MediaError extends Error {
  constructor(status, code, suspendedUntil, automaticSuspension = false) {
    super(code);
    this.status = status;
    this.suspendedUntil = suspendedUntil;
    this.automaticSuspension = automaticSuspension;
  }
}
function unavailable() {
  throw new MediaError(404, "not-found");
}

function createCommunityMedia({firestore: db, bucket, auth, clock = Date.now}) {
  const jobs = db.collection("communityMediaExpiry");
  const post = (id) => db.collection("communityFeed").doc(id);
  const body = (id) => post(id).collection("body").doc("post");
  function file(id, mediaId, media) {
    if (!postPattern.test(id) || !/^[a-zA-Z0-9]{20}$/.test(mediaId) ||
        !Object.hasOwn(types, media)) unavailable();
    const extension = media === "image" ? "jpg" : "wav";
    return bucket().file(`communityMedia/${id}/${mediaId}.${extension}`);
  }

  async function verifiedUser(req) {
    const bearer = /^Bearer (\S+)$/.exec(req.get("Authorization") || "");
    return bearer && auth.verifyIdToken(bearer[1]).catch(() => null);
  }

  async function publish(req) {
    const user = await verifiedUser(req);
    const provider = user?.firebase?.sign_in_provider;
    if (!user?.uid || !provider || provider === "anonymous") throw new MediaError(401, "unauthenticated");
    const requestId = req.get("X-Request-Id") || "";
    const encoded = req.get("X-Community-Caption") || "";
    const caption = Buffer.from(encoded, "base64").toString("utf8");
    const text = caption.trim();
    const type = req.get("Content-Type");
    const compressed = type === "application/gzip";
    let bytes = req.rawBody;
    // Only accept a bounded WAV inside gzip. Hash and time the original PCM
    // so a retry from a client sending plain WAV remains the same post.
    if (compressed) {
      if (!Buffer.isBuffer(bytes) || bytes.length > maxVoiceBytes) {
        throw new MediaError(400, "invalid-argument");
      }
      try {
        bytes = gunzipSync(bytes, {maxOutputLength: maxVoiceBytes});
      } catch {
        throw new MediaError(400, "invalid-argument");
      }
    }
    const media = mediaType(bytes, compressed ? types.voice : type);
    if (!media || !/^[a-zA-Z0-9_-]{16,80}$/.test(requestId) ||
        Buffer.from(caption).toString("base64") !== encoded || Array.from(text).length > 500) {
      throw new MediaError(400, "invalid-argument");
    }
    const uid = user.uid;
    const id = hash(JSON.stringify(["post", uid, requestId]));
    const originalHash = hash(JSON.stringify([media, hash(bytes), text]));
    const ban = db.collection("communityBans").doc(uid);
    const legacyBan = db.collection("communitySuspensions").doc(hash(JSON.stringify(["auth", uid])));
    const receipt = db.collection("communityArchives").doc(hash("community-stats:" + id));
    const job = jobs.doc();

    // Each attempt gets its own private object. Record it BEFORE uploading so
    // a crash, failed commit or losing concurrent retry always has a cleanup job.
    const alreadyPublished = async (tx) => {
      const [suspension, root, content, archive, legacy] = await tx.getAll(ban, post(id), body(id), receipt, legacyBan);
      const until = suspension.get("until");
      if (suspension.exists && (!(until instanceof Timestamp) || until.toMillis() > clock())) {
        throw new MediaError(403, "permission-denied", until instanceof Timestamp ? until.toMillis() : undefined,
          suspension.get("appliedBy") === "automatic");
      }
      if (legacy.get("until") > clock()) {
        throw new MediaError(403, "permission-denied", legacy.get("until"), legacy.get("appliedBy") === "automatic");
      }
      if (archive.exists) unavailable();
      if (!root.exists && !content.exists) return false;
      if (!root.exists || root.get("removed") !== false || !content.exists ||
          root.get("createdAt").toMillis() + lifetime <= clock()) unavailable();
      if (content.get("uid") !== uid || content.get("originalHash") !== originalHash) {
        throw new MediaError(409, "invalid-argument");
      }
      return true;
    };
    if (await db.runTransaction(async (tx) => {
      if (await alreadyPublished(tx)) return true;
      tx.create(job, {id, media, deleteAt: Timestamp.fromMillis(clock() + 600000)});
      return false;
    })) return id;

    await file(id, job.id, media).save(bytes, {
      resumable: false,
      gzip: compressed,
      metadata: {contentType: types[media], cacheControl: "private, no-store"},
      preconditionOpts: {ifGenerationMatch: 0},
    });

    const published = await db.runTransaction(async (tx) => {
      if (await alreadyPublished(tx)) return false;
      const pending = await tx.get(job);
      const now = clock();
      if (!pending.exists || pending.get("abandoned") || pending.get("deleteAt").toMillis() <= now) unavailable();
      // Older clients only render text. A trailing space distinguishes the
      // placeholder from a real, trimmed caption with the same words.
      const language = req.get("Accept-Language");
      const labels = media === "image" ? ["Photo", "Photo", "Foto"] : ["Note vocale", "Voice message", "Nòt vokal"];
      const mediaFallback = labels[language === "cr" ? 2 : language === "en" ? 1 : 0] + " ";
      tx.create(post(id), {removed: false, createdAt: Timestamp.fromMillis(now)});
      tx.create(body(id), {
        uid, originalHash, text: text || mediaFallback, mediaFallback, media, mediaId: job.id,
        ...(media === "voice" && {durationMs: Math.floor((bytes.length - 44) / 16)}),
      });
      // Published files follow body/post through the dashboard's normal purge.
      tx.delete(job);
      return true;
    });
    if (published) {
      try {
        await cleanInterruptedUploads();
      } catch (error) {
        // A cleanup outage must not turn a committed post into a failed upload.
        console.warn("Community upload cleanup deferred", error.code || error.name);
      }
    }
    return id;
  }

  async function read(req, res) {
    const id = req.query.id;
    if (typeof id !== "string" || !postPattern.test(id)) unavailable();
    const [root, content] = await db.getAll(post(id), body(id));
    const removed = root.get("removed");
    const until = root.get("suspendedUntil");
    if (!content.exists || !(root.get("createdAt") instanceof Timestamp) ||
        (removed !== false && !(removed === null && until instanceof Timestamp))) unavailable();
    const expires = root.get("createdAt").toMillis() + lifetime;
    if (clock() >= expires) unavailable();
    // Only a masked story needs credentials. The storage object stays private
    // and neither a moderator nor the author can bypass expiry or deletion.
    if (until instanceof Timestamp && until.toMillis() > clock()) {
      const user = await verifiedUser(req);
      const moderator = user?.admin === true ||
        (user?.email_verified === true && user.email?.toLowerCase() === "sanonmaeva064@gmail.com");
      if (!user?.uid || (!moderator && user.uid !== content.get("uid"))) unavailable();
    }
    const {media, mediaId} = content.data();
    // Legacy readers always receive WAV. New readers can keep the stored
    // representation on the wire and let their HTTP client decompress it.
    const gzip = media === "voice" && req.query.voice === "gzip" &&
      req.get("Accept-Encoding") && req.acceptsEncodings("gzip", "identity") === "gzip";
    const [bytes] = await file(id, mediaId, media).download({decompress: !gzip});
    if (clock() >= expires) unavailable();
    if (gzip && bytes[0] === 0x1f && bytes[1] === 0x8b) res.set("Content-Encoding", "gzip");
    res.type(types[media]).send(bytes);
  }

  // Guests have the same 24-hour read window as the feed. No signed links,
  // persistent download tokens, client-selected paths or public bucket rules.
  async function http(req, res) {
    res.set({
      "Access-Control-Allow-Origin": "*",
      "Access-Control-Allow-Methods": "GET, HEAD, POST, OPTIONS",
      "Access-Control-Allow-Headers": "Authorization, Content-Type, X-Request-Id, X-Community-Caption, Accept-Language",
      "Cache-Control": "private, no-store",
      "X-Content-Type-Options": "nosniff",
    });
    try {
      if (req.method === "OPTIONS") return res.status(204).end();
      if (req.method === "HEAD" && req.query.voice === "gzip") return res.status(204).end();
      if (req.method === "GET") return await read(req, res);
      if (req.method === "POST") return res.json({id: await publish(req)});
      return res.status(405).end();
    } catch (error) {
      if (error instanceof MediaError) {
        return res.status(error.status).json({code: error.message, suspendedUntil: error.suspendedUntil,
          ...(error.automaticSuspension && {automaticSuspension: true})});
      }
      if (error.code === 404) return res.status(404).json({code: "not-found"});
      console.error("Community media operation failed", error.code || error.name);
      return res.status(503).json({code: "unavailable"});
    }
  }

  async function onDelete(snapshot) {
    const {media, mediaId} = snapshot.data();
    if (!mediaId) return;
    const id = snapshot.ref.parent.parent.id;
    await file(id, mediaId, media).delete({ignoreNotFound: true});
    await jobs.doc(mediaId).delete();
  }

  async function cleanInterruptedUploads() {
    // Claim a bounded batch. Concurrent uploads cannot claim the same files,
    // and an interrupted cleanup becomes eligible again on a later upload.
    const abandoned = await db.runTransaction(async (tx) => {
      const now = clock();
      const page = await tx.get(jobs.where("deleteAt", "<=", Timestamp.fromMillis(now))
        .orderBy("deleteAt").limit(4));
      if (page.empty) return [];
      const ids = [...new Set(page.docs.map(job => job.get("id")))];
      const contents = await tx.getAll(...ids.map(body), {fieldMask: ["mediaId"]});
      const winners = new Map(contents.map(doc => [doc.ref.parent.parent.id, doc.get("mediaId")]));
      const stale = [];
      for (const job of page.docs) {
        // Older backends left a 24h job even on success. Retire only that
        // marker. The dashboard and deleteCommunityMedia own the real file.
        if (winners.get(job.get("id")) === job.id) {
          tx.delete(job.ref);
        } else {
          tx.update(job.ref, {abandoned: true, deleteAt: Timestamp.fromMillis(now + 60000)});
          stale.push(job);
        }
      }
      return stale;
    }, {maxAttempts: 2});
    const results = await Promise.allSettled(abandoned.map(async (job) => {
      const {id, media} = job.data();
      await file(id, job.id, media).delete({ignoreNotFound: true});
      await job.ref.delete();
    }));
    const failures = results.filter(result => result.status === "rejected").length;
    if (failures) console.warn("Community upload deletions deferred", failures);
  }
  return {http, onDelete};
}

module.exports = {createCommunityMedia, mediaType};
