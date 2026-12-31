const functions = require("firebase-functions");
const admin = require("firebase-admin");
admin.initializeApp();

const {createUserProfileHandler} = require("./user_profile");

exports.onAuthUserCreated = functions
  .region("northamerica-northeast1")
  .runWith({failurePolicy: true})
  .auth.user()
  .onCreate(createUserProfileHandler({
    auth: admin.auth(),
    firestore: admin.firestore(),
  }));

exports.onUserDeleted = functions
  .region("northamerica-northeast1")
  .auth.user()
  .onDelete(async (user) => {
    let firestore = admin.firestore();
    let userRef = firestore.doc("user/" + user.uid);
  });

const {createWebPushSender} = require("./web_push");
const {createPublicationHandlers} = require("./publication_notifications");
const {createMemberNotificationHandlers} = require("./member_notifications");
const {createGuestBingoPush} = require("./guest_bingo_push");

const sender = createWebPushSender({
  firestore: admin.firestore(),
  messaging: admin.messaging(),
  logger: functions.logger,
});
const guestBingo = createGuestBingoPush({
  messaging: admin.messaging(),
  sendToSubscribers: sender.sendToSubscribers,
});
const publications = createPublicationHandlers(sender.sendToSubscribers, guestBingo.sendBingoToAll);
const member = createMemberNotificationHandlers({send: sender.sendToUser});
const notifications = functions.region("northamerica-northeast1")
  .runWith({memory: "256MB", timeoutSeconds: 120}).firestore;

exports.registerGuestBingoPush = functions.region("northamerica-northeast1")
  .runWith({memory: "256MB", timeoutSeconds: 30, maxInstances: 3})
  .https.onCall(guestBingo.register);

exports.onPredictionCreated = notifications.document("prediction/{predictionId}")
  .onCreate(publications.onPredictionCreated);
exports.onCroixCreated = notifications.document("croix/{croixId}")
  .onCreate(publications.onCroixCreated);
exports.onBingoCreated = notifications.document("bingo/{bingoId}")
  .onCreate(publications.onBingoCreated);
exports.onAssistantReplyCreated = notifications
  .document("support_conversations/{userId}/messages/{messageId}")
  .onCreate(member.onAssistantReplyCreated);
exports.onAccountActivated = notifications.document("user/{userId}")
  .onUpdate(member.onAccountActivated);

const {createPosterTracking} = require("./poster_tracking");
exports.posterTracking = functions.region("northamerica-northeast1")
  .runWith({memory: "256MB", timeoutSeconds: 30, maxInstances: 5})
  .https.onCall(createPosterTracking({firestore: admin.firestore()}));

const {createCommunityStories} = require("./community_stories");
exports.communityStories = functions.region("northamerica-northeast1")
  .runWith({memory: "256MB", timeoutSeconds: 30, maxInstances: 10})
  .https.onCall(createCommunityStories({firestore: admin.firestore()}));

const {createCommunityModeration} = require("./community_moderation");
exports.communityModeration = functions.region("northamerica-northeast1")
  .runWith({memory: "256MB", timeoutSeconds: 540, maxInstances: 3})
  .https.onCall(createCommunityModeration({firestore: admin.firestore()}));

const {onCommunityReportCreated} = require("./community_auto_suspension");
exports.onCommunityReportCreated = functions.region("northamerica-northeast1")
  .runWith({failurePolicy: true, maxInstances: 5})
  .firestore.document("communityFeed/{post}/reports/{key}").onCreate(onCommunityReportCreated);

const {syncCommunityVisibility} = require("./community_visibility");
exports.syncCommunityVisibility = functions.region("northamerica-northeast1")
  .runWith({failurePolicy: true, maxInstances: 3, timeoutSeconds: 120})
  .firestore.document("communityBans/{uid}").onWrite(syncCommunityVisibility);

const {createCommunityMedia} = require("./community_media");
const communityMedia = createCommunityMedia({
  firestore: admin.firestore(),
  bucket: () => admin.storage().bucket(),
  auth: admin.auth(),
});
exports.communityMedia = functions.region("northamerica-northeast1")
  .runWith({timeoutSeconds: 60, maxInstances: 10})
  .https.onRequest(communityMedia.http);
exports.expireCommunityMedia = functions.region("northamerica-northeast1")
  .runWith({timeoutSeconds: 240, maxInstances: 1})
  .pubsub.schedule("* * * * *").onRun(communityMedia.sweep);
exports.deleteCommunityMedia = functions.region("northamerica-northeast1")
  .runWith({failurePolicy: true})
  .firestore.document("communityFeed/{post}/body/post").onDelete(communityMedia.onDelete);

const {createAppAudience} = require("./app_audience");
const audience = createAppAudience({firestore: admin.firestore()});
exports.recordAppVisit = functions.region("northamerica-northeast1")
  .runWith({memory: "256MB", timeoutSeconds: 20, maxInstances: 5})
  .https.onCall(audience.record);
exports.getDashboardAudience = functions.region("northamerica-northeast1")
  .runWith({memory: "256MB", timeoutSeconds: 60, maxInstances: 3})
  .https.onCall(audience.read);
