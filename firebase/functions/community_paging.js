const {FieldPath} = require("firebase-admin/firestore");
const {HttpsError} = require("firebase-functions/v1/https");
const pageSize = 30;
const idPattern = /^[a-f0-9]{64}$/;

function orderedPage(query, cursor, field = "createdAt") {
  query = query.orderBy(field, "desc").orderBy(FieldPath.documentId(), "desc");
  if (cursor != null) {
    if (typeof cursor !== "string" || cursor.length > 96) throw new HttpsError("invalid-argument", "Invalid page cursor.");
    const parts = cursor.split(".");
    if (parts.length !== 2 || !/^\d{1,16}$/.test(parts[0]) || !idPattern.test(parts[1])) throw new HttpsError("invalid-argument", "Invalid page cursor.");
    query = query.startAfter(Number(parts[0]), parts[1]);
  }
  return query.limit(pageSize + 1);
}

function pageCursor(docs, field = "createdAt") {
  if (docs.length <= pageSize) return null;
  const last = docs[pageSize - 1];
  return `${last.get(field)}.${last.id}`;
}

module.exports = {orderedPage, pageCursor, pageSize, idPattern};
