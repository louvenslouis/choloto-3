const {createHash} = require("node:crypto");
const {Timestamp} = require("firebase-admin/firestore");
const {lifetime} = require("./community_retention");

const reportThreshold = 3;
const suspensionMs = 24 * 60 * 60 * 1000;

function memberReport(doc) {
  const at = doc.get("memberAt");
  return /^m[a-f0-9]{64}$/.test(doc.id) && at instanceof Timestamp && at.isEqual(doc.get("createdAt"));
}

async function onCommunityReportCreated(report) {
  // The rules bind each key to one UID per story. Anonymous Auth sessions
  // also have UIDs, but cannot write the server-dated memberAt field.
  if (!memberReport(report)) return;
  const reports = report.ref.parent;
  const post = reports.parent;
  const db = post.firestore;
  const receipt = post.collection("review").doc("autoSuspension");
  await db.runTransaction(async (tx) => {
    // Keep this receipt separate from the dashboard's resolvedCount. Lifting
    // a ban or delivering the event twice must never restart the same ban.
    if ((await tx.get(receipt)).exists) return;
    // An author can occupy at most one slot. No full scan, even on a busy post.
    const recent = await tx.get(reports.orderBy("memberAt", "desc").limit(reportThreshold + 1));
    if (recent.size < reportThreshold) return;

    const [root, body, review] = await tx.getAll(post, post.collection("body").doc("post"),
      post.collection("review").doc("reports"));
    const createdAt = root.get("createdAt");
    const uid = body.get("uid");
    if (root.get("removed") !== false || !(createdAt instanceof Timestamp) ||
        typeof uid !== "string" || !uid || uid.includes("/")) return;
    const authorKey = "m" + createHash("sha256").update(post.id + ":" + uid).digest("hex");
    // Even older dashboards write a new review document version on resolution.
    const eligible = recent.docs.filter((doc) => doc.id !== authorKey && memberReport(doc) &&
      (!review.exists || doc.createTime > review.updateTime));
    if (eligible.length < reportThreshold) return;

    const ban = db.collection("communityBans").doc(uid);
    const existing = await tx.get(ban);
    const now = Date.now();
    if (createdAt.toMillis() + lifetime <= now) return;
    const startedAt = Timestamp.fromMillis(now);
    tx.create(receipt, {processedAt: startedAt});
    const until = existing.get("until");
    if (existing.exists && (!(until instanceof Timestamp) || until.toMillis() > now)) return;
    tx.set(ban, {startedAt, until: Timestamp.fromMillis(now + suspensionMs), appliedBy: "automatic"});
  });
}

module.exports = {onCommunityReportCreated, reportThreshold, suspensionMs};
