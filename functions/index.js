const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const { google } = require("googleapis");
admin.initializeApp();

// ── Verify Google Play subscription purchase ──────────────────────────────────
// Called from Flutter after a successful in_app_purchase.
// Sets isPremium=true + premiumExpiry in Firestore after verifying with Google Play.
exports.verifyPlayPurchase = onCall(
  { enforceAppCheck: false },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Not signed in.");

    const { purchaseToken, productId, packageName } = request.data;
    if (!purchaseToken || !productId || !packageName) {
      throw new HttpsError("invalid-argument", "Missing purchase fields.");
    }

    // Use the default App Engine service account (has Play Developer API access
    // if you add it in Google Play Console → Setup → API access).
    const auth = new google.auth.GoogleAuth({
      scopes: ["https://www.googleapis.com/auth/androidpublisher"],
    });
    const authClient = await auth.getClient();
    const androidPublisher = google.androidpublisher({ version: "v3", auth: authClient });

    try {
      // Subscriptions use subscriptions.get; one-time products use purchases.products.get
      const result = await androidPublisher.purchases.subscriptions.get({
        packageName,
        subscriptionId: productId,
        token: purchaseToken,
      });

      const purchase = result.data;

      // paymentState: 1 = received, 2 = free trial, 0 = pending
      const paid = purchase.paymentState === 1 || purchase.paymentState === 2;
      if (!paid) {
        throw new HttpsError("failed-precondition", "Payment not completed.");
      }

      const expiryMs = parseInt(purchase.expiryTimeMillis, 10);
      const expiryDate = new Date(expiryMs);
      const isActive = expiryDate > new Date();

      if (!isActive) {
        // Subscription expired — downgrade
        await admin.firestore().collection("users").doc(uid).update({
          isPremium: false,
          premiumExpiry: null,
        });
        throw new HttpsError("failed-precondition", "Subscription has expired.");
      }

      // All good — activate premium
      await admin.firestore().collection("users").doc(uid).update({
        isPremium: true,
        premiumExpiry: admin.firestore.Timestamp.fromDate(expiryDate),
        premiumProductId: productId,
        premiumToken: purchaseToken,
      });

      console.log(`Premium activated for uid=${uid}, expiry=${expiryDate.toISOString()}`);
      return { success: true, expiryMs };
    } catch (err) {
      if (err instanceof HttpsError) throw err;
      console.error("Play API error:", err.message);
      throw new HttpsError("internal", `Play verification failed: ${err.message}`);
    }
  }
);

// ── Daily job: revoke expired premium subscriptions ───────────────────────────
exports.revokeExpiredPremium = onSchedule(
  { schedule: "every 24 hours" },
  async () => {
    const now = admin.firestore.Timestamp.now();
    const expired = await admin.firestore()
      .collection("users")
      .where("isPremium", "==", true)
      .where("premiumExpiry", "<", now)
      .get();

    const updates = expired.docs.map((doc) =>
      doc.ref.update({ isPremium: false, premiumExpiry: null })
    );
    await Promise.all(updates);
    console.log(`Revoked premium for ${expired.docs.length} expired users`);
  }
);

// ── Redeem promo code for 1 month free premium ───────────────────────────────
// Callable from Flutter. Validates the code against the `promo_codes` collection
// and grants 1 month of premium to the authenticated user.
//
// Firestore structure for a code:
//   promo_codes/{CODE} → { active: true, usedBy: [] }
//
// To create a code in Firestore Console:
//   Collection: promo_codes  |  Document ID: YOURCODE  |  Fields: active=true, usedBy=[]
exports.redeemPromoCode = onCall(
  { enforceAppCheck: false },
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Not signed in.");

    const { code } = request.data;
    if (!code || typeof code !== "string") {
      throw new HttpsError("invalid-argument", "No code provided.");
    }

    const db = admin.firestore();
    const codeRef = db.collection("promo_codes").doc(code.trim().toUpperCase());

    // Check user isn't already premium
    const userDoc = await db.collection("users").doc(uid).get();
    if (userDoc.data()?.isPremium === true) {
      throw new HttpsError("already-exists", "You already have Premium.");
    }

    await db.runTransaction(async (tx) => {
      const codeDoc = await tx.get(codeRef);

      if (!codeDoc.exists || codeDoc.data().active !== true) {
        throw new HttpsError("not-found", "Invalid or expired promo code.");
      }

      const usedBy = codeDoc.data().usedBy || [];
      if (usedBy.includes(uid)) {
        throw new HttpsError("already-exists", "You already used this code.");
      }

      const expiry = new Date();
      expiry.setMonth(expiry.getMonth() + 1);

      tx.update(db.collection("users").doc(uid), {
        isPremium: true,
        premiumExpiry: admin.firestore.Timestamp.fromDate(expiry),
        premiumSource: "promo_code",
        premiumCode: code.trim().toUpperCase(),
      });

      tx.update(codeRef, {
        usedBy: admin.firestore.FieldValue.arrayUnion(uid),
      });
    });

    console.log(`Promo code redeemed: uid=${uid}, code=${code.trim().toUpperCase()}`);
    return { success: true };
  }
);

// ── New message notification ──────────────────────────────────────────────────
exports.onNewMessage = onDocumentCreated(
  "chats/{chatId}/messages/{messageId}",
  async (event) => {
    const message = event.data.data();
    const chatId = event.params.chatId;
    const senderId = message.senderId;

    const chatDoc = await admin.firestore().collection("chats").doc(chatId).get();
    const chatData = chatDoc.data();
    const participants = chatData.participants || [];
    const participantNames = chatData.participantNames || {};

    const recipientId = participants.find((uid) => uid !== senderId);
    if (!recipientId) return null;

    const recipientDoc = await admin.firestore().collection("users").doc(recipientId).get();
    const fcmToken = recipientDoc.data()?.fcmToken;
    if (!fcmToken) return null;

    const senderName = participantNames[senderId] || "Someone";

    return admin.messaging().send({
      token: fcmToken,
      notification: {
        title: senderName,
        body: message.text || "Sent you a message",
      },
      data: {
        chatId: chatId,
        senderId: senderId,
        type: "message",
      },
      android: {
        priority: "high",
        notification: {
          channelId: "venn_channel",
          color: "#06D6A0",
          clickAction: "FLUTTER_NOTIFICATION_CLICK",
        },
      },
      apns: {
        payload: { aps: { sound: "default", badge: 1 } },
      },
    });
  }
);

// ── New match notification ────────────────────────────────────────────────────
exports.onNewMatch = onDocumentCreated(
  "matches/{matchId}",
  async (event) => {
    const match = event.data.data();
    const participants = match.participants || [];
    const participantNames = match.participantNames || {};

    const notifications = participants.map(async (uid) => {
      const userDoc = await admin.firestore().collection("users").doc(uid).get();
      const fcmToken = userDoc.data()?.fcmToken;
      if (!fcmToken) return null;

      const otherUid = participants.find((id) => id !== uid);
      const otherName = participantNames[otherUid] || "Someone";

      return admin.messaging().send({
        token: fcmToken,
        notification: {
          title: "New Match! ❤️",
          body: `You matched with ${otherName}`,
        },
        data: { type: "match", matchId: event.params.matchId },
        android: {
          priority: "high",
          notification: { channelId: "venn_channel", color: "#06D6A0" },
        },
        apns: { payload: { aps: { sound: "default", badge: 1 } } },
      });
    });

    return Promise.all(notifications);
  }
);

// ── Story reply notification ──────────────────────────────────────────────────
exports.onStoryReply = onDocumentCreated(
  "story_groups/{groupId}/replies/{replyId}",
  async (event) => {
    const reply = event.data.data();
    const groupId = event.params.groupId;

    const storyDoc = await admin.firestore()
      .collection("story_groups").doc(groupId).get();
    const authorId = storyDoc.data()?.authorId;
    if (!authorId || authorId === reply.authorId) return null;

    const authorDoc = await admin.firestore()
      .collection("users").doc(authorId).get();
    const fcmToken = authorDoc.data()?.fcmToken;
    if (!fcmToken) return null;

    return admin.messaging().send({
      token: fcmToken,
      notification: {
        title: `${reply.authorName} replied to your story`,
        body: reply.text || "Sent a reply",
      },
      data: { type: "story_reply", groupId: groupId },
      android: {
        priority: "high",
        notification: { channelId: "venn_channel", color: "#06D6A0" },
      },
      apns: { payload: { aps: { sound: "default", badge: 1 } } },
    });
  }
);

// ── Place story reply notification ────────────────────────────────────────────
exports.onPlaceStoryReply = onDocumentCreated(
  "places/{placeId}/stories/{storyId}/replies/{replyId}",
  async (event) => {
    const reply = event.data.data();
    const storyId = event.params.storyId;
    const placeId = event.params.placeId;

    const storyDoc = await admin.firestore()
      .collection("places").doc(placeId)
      .collection("stories").doc(storyId).get();

    const authorId = storyDoc.data()?.authorId;
    if (!authorId || authorId === reply.authorId) return null;

    const authorDoc = await admin.firestore()
      .collection("users").doc(authorId).get();
    const fcmToken = authorDoc.data()?.fcmToken;
    if (!fcmToken) return null;

    return admin.messaging().send({
      token: fcmToken,
      notification: {
        title: `${reply.authorName} replied to your place story`,
        body: reply.text || "Sent a reply",
      },
      data: { type: "place_story_reply", placeId: placeId },
      android: {
        priority: "high",
        notification: { channelId: "venn_channel", color: "#06D6A0" },
      },
      apns: { payload: { aps: { sound: "default", badge: 1 } } },
    });
  }
);

// ── New rating notification ───────────────────────────────────────────────────
exports.onNewRating = onDocumentCreated(
  "ratings/{targetId}/received/{raterId}",
  async (event) => {
    const rating = event.data.data();
    const targetId = event.params.targetId;

    const targetDoc = await admin.firestore()
      .collection("users").doc(targetId).get();
    const fcmToken = targetDoc.data()?.fcmToken;
    if (!fcmToken) return null;

    const stars = rating.stars || 0;
    const starsStr = "⭐".repeat(stars);

    return admin.messaging().send({
      token: fcmToken,
      notification: {
        title: "New rating received",
        body: `Someone rated you ${starsStr}`,
      },
      data: { type: "rating", targetId: targetId },
      android: {
        priority: "high",
        notification: { channelId: "venn_channel", color: "#D4A853" },
      },
      apns: { payload: { aps: { sound: "default", badge: 1 } } },
    });
  }
);

// ── Location-triggered notifications (runs every 30 min) ──────────────────────
exports.nearbyStoriesNotification = onSchedule(
  {
    schedule: "every 30 minutes",
    timeoutSeconds: 300,
  },
  async () => {
    const db = admin.firestore();
    const now = admin.firestore.Timestamp.now();
    const twoHoursAgo = new Date(Date.now() - 2 * 60 * 60 * 1000);

    const activePlaces = await db
      .collection("places")
      .where("storyCount", ">", 0)
      .get();

    if (activePlaces.empty) {
      console.log("No active places — skipping");
      return;
    }

    const places = [];
    for (const placeDoc of activePlaces.docs) {
      const data = placeDoc.data();
      if (!data.lat || !data.lng) continue;

      const storiesSnap = await placeDoc.ref
        .collection("stories")
        .where("expiresAt", ">", now)
        .limit(1)
        .get();

      if (storiesSnap.empty) continue;

      places.push({
        id: placeDoc.id,
        name: data.name || "Nearby place",
        category: data.category || "place",
        lat: data.lat,
        lng: data.lng,
        storyCount: data.storyCount || 1,
        mood: data.currentMood || null,
      });
    }

    if (places.length === 0) return;

    const usersSnap = await db
      .collection("users")
      .where("isVisible", "==", true)
      .where("fcmToken", "!=", null)
      .get();

    let notificationsSent = 0;

    for (const userDoc of usersSnap.docs) {
      const user = userDoc.data();
      const uid = userDoc.id;

      if (!user.lat || !user.lng || !user.fcmToken) continue;

      const lastNotifDoc = await db
        .collection("notification_log")
        .doc(uid)
        .get();

      if (lastNotifDoc.exists) {
        const lastSent = lastNotifDoc.data()?.nearbyStorySentAt?.toDate();
        if (lastSent && lastSent > twoHoursAgo) continue;
      }

      const nearbyPlaces = places.filter((place) => {
        const dist = _distanceKm(user.lat, user.lng, place.lat, place.lng);
        return dist <= 3.0;
      });

      if (nearbyPlaces.length === 0) continue;

      const totalStories = nearbyPlaces.reduce((sum, p) => sum + p.storyCount, 0);
      const topPlace = nearbyPlaces[0];
      const moodLabel = _moodLabel(topPlace.mood);
      const categoryEmoji = _categoryEmoji(topPlace.category);

      let title, body;
      if (nearbyPlaces.length === 1) {
        title = `${categoryEmoji} ${topPlace.name}`;
        body = moodLabel
          ? `${moodLabel} · ${totalStories} active ${totalStories === 1 ? "story" : "stories"} right now`
          : `${totalStories} active ${totalStories === 1 ? "story" : "stories"} right now`;
      } else {
        title = `${nearbyPlaces.length} places are active near you`;
        body = `${totalStories} live stories right now — open the map`;
      }

      try {
        await admin.messaging().send({
          token: user.fcmToken,
          notification: { title, body },
          data: {
            type: "nearby_stories",
            placeId: topPlace.id,
            placeName: topPlace.name,
          },
          android: {
            priority: "high",
            notification: {
              channelId: "venn_nearby",
              color: "#06D6A0",
              clickAction: "FLUTTER_NOTIFICATION_CLICK",
            },
          },
          apns: { payload: { aps: { sound: "default", badge: 1 } } },
        });

        await db.collection("notification_log").doc(uid).set(
          {
            nearbyStorySentAt: admin.firestore.FieldValue.serverTimestamp(),
            lastPlaceId: topPlace.id,
            lastPlaceName: topPlace.name,
          },
          { merge: true }
        );

        notificationsSent++;
      } catch (error) {
        console.error(`Failed to notify ${uid}:`, error);
      }
    }

    console.log(`Sent ${notificationsSent} nearby story notifications`);
  }
);

// ── New place story — instant notification to nearby users ────────────────────
exports.onNewPlaceStory = onDocumentCreated(
  "places/{placeId}/stories/{storyId}",
  async (event) => {
    const story = event.data.data();
    const placeId = event.params.placeId;

    if (story.visibility !== "public") return null;

    const db = admin.firestore();
    const placeDoc = await db.collection("places").doc(placeId).get();
    if (!placeDoc.exists) return null;

    const place = placeDoc.data();
    if (!place.lat || !place.lng) return null;

    const categoryEmoji = _categoryEmoji(place.category || "place");
    const authorName = story.authorName || "Someone";
    const text = story.text || null;
    const intent = story.intent || null;

    let body = "";
    if (text && text.length > 0) {
      body = text.length > 60 ? `${text.substring(0, 57)}...` : text;
    } else if (intent) {
      body = intent;
    } else {
      body = "Shared a story here";
    }

    const usersSnap = await db
      .collection("users")
      .where("isVisible", "==", true)
      .get();

    const fifteenMinAgo = new Date(Date.now() - 15 * 60 * 1000);
    const notifications = [];

    for (const userDoc of usersSnap.docs) {
      const user = userDoc.data();
      const uid = userDoc.id;

      if (uid === story.authorId) continue;
      if (!user.lat || !user.lng || !user.fcmToken) continue;

      const dist = _distanceKm(user.lat, user.lng, place.lat, place.lng);
      if (dist > 3.0) continue;

      const logDoc = await db.collection("notification_log").doc(uid).get();
      if (logDoc.exists) {
        const lastInstant = logDoc.data()?.lastInstantPlaceNotif?.toDate();
        if (lastInstant && lastInstant > fifteenMinAgo) continue;
      }

      notifications.push(
        admin.messaging().send({
          token: user.fcmToken,
          notification: {
            title: `${categoryEmoji} ${place.name}`,
            body: `${authorName}: ${body}`,
          },
          data: {
            type: "place_story",
            placeId: placeId,
            placeName: place.name || "",
            storyId: event.params.storyId,
          },
          android: {
            priority: "high",
            notification: {
              channelId: "venn_nearby",
              color: "#06D6A0",
              clickAction: "FLUTTER_NOTIFICATION_CLICK",
            },
          },
          apns: { payload: { aps: { sound: "default", badge: 1 } } },
        }).then(() =>
          db.collection("notification_log").doc(uid).set(
            { lastInstantPlaceNotif: admin.firestore.FieldValue.serverTimestamp() },
            { merge: true }
          )
        )
      );
    }

    await Promise.allSettled(notifications);
    console.log(`Sent ${notifications.length} instant place story notifications`);
    return null;
  }
);

// ── Helper functions ──────────────────────────────────────────────────────────

function _distanceKm(lat1, lng1, lat2, lng2) {
  const R = 6371;
  const dLat = ((lat2 - lat1) * Math.PI) / 180;
  const dLng = ((lng2 - lng1) * Math.PI) / 180;
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos((lat1 * Math.PI) / 180) *
      Math.cos((lat2 * Math.PI) / 180) *
      Math.sin(dLng / 2) *
      Math.sin(dLng / 2);
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function _moodLabel(mood) {
  const moods = {
    calm: "🌙 Calm",
    social: "👥 Social",
    busy: "🔥 Buzzing",
    training: "💪 Training",
    study: "📚 Study mode",
    flirt: "❤️ Flirt energy",
    networking: "🤝 Networking",
    vibing: "✨ Good vibes",
  };
  return moods[mood] || null;
}

function _categoryEmoji(category) {
  const emojis = {
    cafe: "☕",
    bar: "🍺",
    club: "🎵",
    gym: "🏋️",
    restaurant: "🍽️",
    park: "🌳",
    campus: "🎓",
    mall: "🛍️",
  };
  return emojis[category] || "📍";
}

// ── Auto delete expired stories every hour ────────────────────────────────────
exports.deleteExpiredStories = onSchedule(
  { schedule: "every 60 minutes" },
  async () => {
    const now = admin.firestore.Timestamp.now();
    const db = admin.firestore();

    // Delete expired story_groups
    const expiredGroups = await db
      .collection("story_groups")
      .where("expiresAt", "<", now)
      .get();

    const groupDeletes = expiredGroups.docs.map((doc) => doc.reference.delete());
    await Promise.all(groupDeletes);

    // Delete expired place stories
    const places = await db.collection("places").get();
    for (const place of places.docs) {
      const expiredStories = await place.ref
        .collection("stories")
        .where("expiresAt", "<", now)
        .get();

      const storyDeletes = expiredStories.docs.map(async (doc) => {
        await place.ref.update({
          storyCount: admin.firestore.FieldValue.increment(-1),
        });
        return doc.reference.delete();
      });

      await Promise.all(storyDeletes);
    }

    console.log(`Deleted ${expiredGroups.docs.length} expired story groups`);
  }
);

// ── Dev: seed Dortmund test profiles ─────────────────────────────────────────
// Creates ~30 fake user docs scattered around Dortmund city center so the
// radar / discover have data to show. Idempotent — re-running overwrites.
//
// Callable. Requires the caller to be authenticated (any Firebase user).
// All seeded docs carry `isSeeded: true` so they can be wiped via
// `clearSeededProfiles`.
exports.seedDortmundProfiles = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Not signed in.");
    }

    // Dortmund Hauptbahnhof area
    const centerLat = 51.5136;
    const centerLng = 7.4653;

    const profiles = [
      { name: "Lena",     age: 26, bio: "Coffee, books, late walks along the Phoenixsee." },
      { name: "Mateo",    age: 29, bio: "BVB südtribüne. Ramen. Vinyl finds." },
      { name: "Yara",     age: 24, bio: "Med student. Climbing on weekends. Ask me about plants." },
      { name: "Emil",     age: 31, bio: "Architect. I sketch buildings I'll never build." },
      { name: "Zara",     age: 27, bio: "DJ on weekends, photographer most weekdays." },
      { name: "Noah",     age: 23, bio: "Kreuzviertel local. Cooking is my love language." },
      { name: "Marlene",  age: 30, bio: "Long runs in Westfalenpark. I take dogs more seriously than people." },
      { name: "Kerem",    age: 28, bio: "Game dev by day, chess loser by night." },
      { name: "Aylin",    age: 25, bio: "Make ceramics. Adopted a chubby cat called Pippa." },
      { name: "Jonas",    age: 32, bio: "Engineer at a startup. I will out-talk you about pasta." },
      { name: "Sofia",    age: 26, bio: "Architecture grad. Berliner who finally moved here for love (and rent)." },
      { name: "Tariq",    age: 29, bio: "Coffee snob, movie reviewer for fun. Currently into Wong Kar-wai." },
      { name: "Mia",      age: 22, bio: "Bachelor TU Dortmund. Painting strangers from cafés." },
      { name: "Bastian",  age: 33, bio: "Engineer + competitive baker. Sourdough has opinions." },
      { name: "Leila",    age: 28, bio: "Therapist. Yes, I will actually listen." },
      { name: "Finn",     age: 24, bio: "Cyclist. I'll bring the picnic if you bring the playlist." },
      { name: "Hannah",   age: 27, bio: "Designer. Plant mom. Soft voice, strong opinions." },
      { name: "Sebastian",age: 30, bio: "Teach math to teenagers. Survive on irony." },
      { name: "Naomi",    age: 25, bio: "Biotech researcher. Once danced with an octopus (jellyfish, actually)." },
      { name: "Luca",     age: 31, bio: "Lawyer who'd rather be a chef. Trying to retire by 40." },
      { name: "Ines",     age: 26, bio: "Translator. I read in three languages and overshare in all of them." },
      { name: "Felix",    age: 28, bio: "Photographer. I disappear into Sauerland forests on weekends." },
      { name: "Ada",      age: 24, bio: "PhD candidate. Will explain why your favorite movie is wrong." },
      { name: "Jan",      age: 35, bio: "Dad to a beagle. Marathon two times a year. Bad at small talk." },
      { name: "Greta",    age: 23, bio: "Graphic design student. Stickers, prints, vinyl." },
      { name: "Adel",     age: 27, bio: "Frontend dev. Big into rooftop drinks and small bookshops." },
      { name: "Emma",     age: 29, bio: "Chef at a Kreuzviertel bistro. Don't ask me to cook on dates." },
      { name: "Karim",    age: 26, bio: "DJ + math nerd. Looking for someone who'll dance badly with me." },
      { name: "Pauline",  age: 30, bio: "Architect, half-marathoner, terrible at chess." },
      { name: "Theo",     age: 25, bio: "Music producer. Coffee shop philosopher." },
    ];

    const interests = [
      "🎵 Music", "✈️ Travel", "⚽ Sports", "🍕 Food", "🎨 Art",
      "💻 Tech", "🎮 Gaming", "📚 Books", "🎬 Film", "💃 Dance",
      "🏋️ Fitness", "📸 Photography",
    ];

    const tags = ["chill", "kind", "funny", "deep", "curious", "warm", "playful"];

    // Deterministic pseudo-random so re-runs are stable.
    let seed = 42;
    const rand = () => {
      seed = (seed * 9301 + 49297) % 233280;
      return seed / 233280;
    };

    const batch = admin.firestore().batch();
    const created = [];

    for (let i = 0; i < profiles.length; i++) {
      const p = profiles[i];

      // Spread profiles in a 0–1500m ring around the center.
      // ~10% land within 100m so they show on the radar immediately.
      const distMeters = i < 3 ? rand() * 80 : (rand() * 1450) + 50;
      const bearing = rand() * 2 * Math.PI;

      // Approximate degree-per-meter at this latitude
      const dLat = (distMeters * Math.cos(bearing)) / 111320;
      const dLng = (distMeters * Math.sin(bearing)) /
        (111320 * Math.cos((centerLat * Math.PI) / 180));

      const lat = centerLat + dLat;
      const lng = centerLng + dLng;

      // Random subset of interests + reputation tags
      const userInterests = [];
      while (userInterests.length < 3) {
        const pick = interests[Math.floor(rand() * interests.length)];
        if (!userInterests.includes(pick)) userInterests.push(pick);
      }
      const userTags = {};
      for (let t = 0; t < 3; t++) {
        const tag = tags[Math.floor(rand() * tags.length)];
        userTags[tag] = (userTags[tag] || 0) + Math.floor(rand() * 10) + 1;
      }

      const uid = `seed_dortmund_${String(i).padStart(2, "0")}`;
      const ref = admin.firestore().collection("users").doc(uid);
      const photoUrl = `https://i.pravatar.cc/400?img=${(i % 70) + 1}`;

      batch.set(ref, {
        name: p.name,
        age: String(p.age),
        ageInt: p.age,
        bio: p.bio,
        photoUrl,
        photos: [photoUrl],
        interests: userInterests,
        openTo: ["dating"],
        isVisible: true,
        isSeeded: true,
        seedTag: "dortmund",
        discoveryMode: "both",
        lat,
        lng,
        geo: {
          // Geohash precision 9 — geoflutterfire_plus uses substring matches.
          // We compute it manually below.
          geohash: encodeGeohash(lat, lng, 9),
          geopoint: new admin.firestore.GeoPoint(lat, lng),
        },
        reputationScore: 3.8 + rand() * 1.2,
        reputationTags: userTags,
        lastSeen: admin.firestore.FieldValue.serverTimestamp(),
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });

      created.push({ uid, name: p.name, distMeters: Math.round(distMeters) });
    }

    await batch.commit();

    return {
      ok: true,
      count: created.length,
      profiles: created,
    };
  }
);

// Wipe everything we seeded (matches seedTag = "dortmund").
exports.clearSeededProfiles = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Not signed in.");
    }

    const userSnap = await admin.firestore()
      .collection("users")
      .where("isSeeded", "==", true)
      .where("seedTag", "==", "dortmund")
      .get();

    const groupSnap = await admin.firestore()
      .collection("groups")
      .where("isSeeded", "==", true)
      .where("seedTag", "==", "dortmund")
      .get();

    const batch = admin.firestore().batch();
    userSnap.docs.forEach((d) => batch.delete(d.ref));
    groupSnap.docs.forEach((d) => batch.delete(d.ref));
    await batch.commit();

    return {
      ok: true,
      deletedProfiles: userSnap.size,
      deletedGroups: groupSnap.size,
    };
  }
);

// ── Dev: seed example intent groups in Dortmund ──────────────────────────────
//
// Creates ~12 intent-based groups across categories so the Groups feed has
// real data to filter / sort / search. Each group is owned by one of the
// seeded fake users so it shows up under that profile too.
exports.seedDortmundIntentions = onCall(
  { enforceAppCheck: false },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "Not signed in.");
    }

    // Pull the seeded users we created earlier so groups have plausible owners.
    const usersSnap = await admin.firestore()
      .collection("users")
      .where("isSeeded", "==", true)
      .where("seedTag", "==", "dortmund")
      .get();

    if (usersSnap.empty) {
      throw new HttpsError(
        "failed-precondition",
        "Seed Dortmund profiles first.",
      );
    }
    const users = usersSnap.docs.map((d) => ({ id: d.id, ...d.data() }));

    // (categoryId, intent, name, description, scope, expiryHours, eventOffsetH?)
    const intents = [
      ["startup",  "Looking for a co-founder",                       "Fashion-AI co-founder search",  "Building a fashion-AI startup. Looking for a technical co-founder, ideally based in NRW.",          "city_only", 168, null],
      ["startup",  "Looking for early users / beta testers",          "Beta testers for our app",      "Launching a productivity app next week. Looking for 10 testers in Dortmund.",                       "city_only", 72,  null],
      ["tech",     "Pair-program on a side project",                  "Weekend pair-coding",           "Working on a SwiftUI side project. Looking for a buddy to pair on Saturdays.",                      "city_only", 96,  null],
      ["tech",     "Anyone into AI / LLMs?",                          "LLM tinkerers Dortmund",        "Casual meetup for anyone playing with LLMs / agentic stuff. First round on me.",                    "city_only", 168, 48],
      ["sports",   "Looking for a football team",                     "5-a-side, missing one",         "We play 5-a-side every Tuesday at TU Dortmund. Need a 5th. Any level welcome.",                     "city_only", 168, 24],
      ["fitness",  "Need a gym partner",                              "Gym buddy mornings",            "Looking for someone to lift with at 7am Mon/Wed/Fri. McFit Westenhellweg.",                          "city_only", 168, null],
      ["study",    "Language exchange partner",                       "DE ↔ EN tandem",                "Native English speaker, intermediate German. Looking for a language exchange — coffee twice a week.",  "city_only", 168, null],
      ["study",    "Study group for finals",                          "TU finals study group",         "Final exams in 3 weeks. Forming a small study group for stats & ML.",                                "city_only", 96,  null],
      ["hobby",    "Photography walk anyone?",                        "Sunday photo walk",             "Sunday morning photo walk through Phoenix-See area. Bring any camera, even your phone.",            "city_only", 96,  60],
      ["outdoor",  "Cycling group",                                   "Sunday road ride",              "30km loop around Dortmund. Slowish pace, café stop. Sunday 9am.",                                   "city_only", 96,  60],
      ["food",     "Try a new restaurant together",                   "Vietnamese tasting",            "Want to try the new Vietnamese place in Kreuzviertel. Open to anyone.",                              "city_only", 48,  20],
      ["music",    "Looking to start a band",                         "Looking for a drummer",         "Indie-rock project, two guitars + bass. Need a drummer for weekly Sat jams.",                       "city_only", 168, null],
      ["event",    "Hosting a meetup — join me",                      "Designers night out",           "Casual designer hangout this Friday at Pauline. RSVP not needed, just show up.",                    "city_only", 96,  72],
      ["social",   "New in town — meet up?",                          "New to Dortmund — coffee?",     "Just moved here from Berlin. Coffee or a walk this weekend?",                                       "city_only", 96,  null],
      ["career",   "Mentor wanted",                                   "Looking for a product mentor",  "PM with 2yrs experience. Looking for someone senior to mentor me, monthly call.",                   "anywhere",  168, null],
    ];

    let seed = 7;
    const rand = () => {
      seed = (seed * 9301 + 49297) % 233280;
      return seed / 233280;
    };

    const batch = admin.firestore().batch();
    const created = [];

    intents.forEach(([categoryId, intent, name, description, scope, expiryHours, eventOffsetH], i) => {
      const owner = users[i % users.length];
      const ownerLat = owner.lat ?? 51.5136;
      const ownerLng = owner.lng ?? 7.4653;

      const ref = admin.firestore().collection("groups").doc(`seed_intent_${i}`);
      const expiresAt = admin.firestore.Timestamp.fromMillis(
        Date.now() + expiryHours * 3600 * 1000
      );
      const eventStartAt = eventOffsetH == null
        ? null
        : admin.firestore.Timestamp.fromMillis(
            Date.now() + eventOffsetH * 3600 * 1000
          );

      // Pick a category emoji from a small inline lookup so functions code
      // doesn't depend on the Flutter taxonomy.
      const emoji = {
        tech: "💻", startup: "🚀", sports: "⚽", fitness: "🏋️",
        study: "📚", career: "💼", hobby: "🎨", outdoor: "🌳",
        driving: "🚗", gaming: "🎮", music: "🎵", food: "🍽️",
        travel: "✈️", event: "🎫", social: "🎉",
      }[categoryId] || "🎯";

      const label = {
        tech: "Tech", startup: "Startup", sports: "Sports", fitness: "Fitness",
        study: "Study", career: "Career", hobby: "Hobby", outdoor: "Outdoor",
        driving: "Driving", gaming: "Gaming", music: "Music", food: "Food",
        travel: "Travel", event: "Event", social: "Social",
      }[categoryId] || categoryId;

      batch.set(ref, {
        name,
        description,
        intent,
        categoryId,
        activityType: label,
        activityEmoji: emoji,
        scope,
        city: "Dortmund",
        cityNormalized: "dortmund",
        groupType: "open",
        minRating: 0,
        approvalRequired: false,
        creatorId: owner.id,
        creatorName: owner.name || "Seed",
        memberIds: [owner.id],
        memberNames: { [owner.id]: owner.name || "Seed" },
        messageCount: 0,
        isLive: false,
        liveCount: 0,
        lat: ownerLat + (rand() - 0.5) * 0.005,
        lng: ownerLng + (rand() - 0.5) * 0.005,
        eventStartAt,
        isSeeded: true,
        seedTag: "dortmund",
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        expiresAt,
        lastMessage: "",
        lastMessageAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      created.push({ id: ref.id, name, categoryId });
    });

    await batch.commit();
    return { ok: true, count: created.length, intentions: created };
  }
);

// ── Geohash encoder ──────────────────────────────────────────────────────────
// Standard base32 geohash. Matches what geoflutterfire_plus produces, so the
// existing GeoCollectionReference.subscribeWithin queries work against our
// seeded docs.
function encodeGeohash(latitude, longitude, precision) {
  const base32 = "0123456789bcdefghjkmnpqrstuvwxyz";
  let lat = [-90.0, 90.0];
  let lng = [-180.0, 180.0];
  let geohash = "";
  let bits = 0;
  let bit = 0;
  let even = true;

  while (geohash.length < precision) {
    if (even) {
      const mid = (lng[0] + lng[1]) / 2;
      if (longitude >= mid) {
        bits = (bits << 1) | 1;
        lng[0] = mid;
      } else {
        bits = bits << 1;
        lng[1] = mid;
      }
    } else {
      const mid = (lat[0] + lat[1]) / 2;
      if (latitude >= mid) {
        bits = (bits << 1) | 1;
        lat[0] = mid;
      } else {
        bits = bits << 1;
        lat[1] = mid;
      }
    }
    even = !even;
    bit++;
    if (bit === 5) {
      geohash += base32[bits];
      bits = 0;
      bit = 0;
    }
  }
  return geohash;
}

// ── Notify matching subscribers on new group ────────────────────────────────
//
// Whenever a new group is created with a `categoryId`, look up every user
// who has subscribed to (categoryId × city) — or to (categoryId × _any) —
// and:
//   1. Write a doc at `users/{uid}/intentInbox/{groupId}` for the in-app inbox
//   2. Send an FCM push if the user has an `fcmToken`
//
// Subscribers query is collectionGroup-based, so we need an index on
// `intentSubscriptions.categoryId`. Firestore will auto-suggest the index
// on first run if missing.
exports.notifyMatchingSubscribers = onDocumentCreated(
  "groups/{groupId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const group = snap.data();
    const groupId = event.params.groupId;

    const categoryId = group.categoryId;
    if (!categoryId) {
      // Legacy group — no category. Skip.
      return;
    }

    const cityNormalized = (group.cityNormalized || "").trim().toLowerCase();
    const creatorId = group.creatorId;

    // Find every subscription matching this category. We then filter by city
    // in memory (cheaper than a composite index per pair).
    const subsSnap = await admin.firestore()
      .collectionGroup("intentSubscriptions")
      .where("categoryId", "==", categoryId)
      .get();

    if (subsSnap.empty) return;

    const matches = [];
    subsSnap.docs.forEach((doc) => {
      const sub = doc.data();
      const subCity = (sub.cityNormalized || "").trim().toLowerCase();
      // `_any` (empty cityNormalized) matches everywhere.
      // Otherwise the subscriber's city must equal the group's city.
      if (subCity === "" || subCity === cityNormalized) {
        // Path is users/{uid}/intentSubscriptions/{docId}
        const uid = doc.ref.parent.parent.id;
        if (uid !== creatorId) {
          matches.push(uid);
        }
      }
    });

    if (matches.length === 0) return;

    const intent = group.intent || group.name || "New intention";
    const groupName = group.name || "New group";
    const city = group.city || "";
    const inboxPayload = {
      groupId,
      groupName,
      intent,
      categoryId,
      city,
      cityNormalized,
      creatorId,
      read: false,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
    };

    // Write inbox docs in chunks of 500 (batch limit).
    const chunks = [];
    for (let i = 0; i < matches.length; i += 500) {
      chunks.push(matches.slice(i, i + 500));
    }
    for (const chunk of chunks) {
      const batch = admin.firestore().batch();
      for (const uid of chunk) {
        const ref = admin.firestore()
          .collection("users").doc(uid)
          .collection("intentInbox").doc(groupId);
        batch.set(ref, inboxPayload);
      }
      await batch.commit();
    }

    // Look up FCM tokens (parallel, capped) and send pushes.
    const tokenLookups = await Promise.all(
      matches.map((uid) =>
        admin.firestore().collection("users").doc(uid).get()
          .then((d) => ({ uid, token: d.data()?.fcmToken }))
          .catch(() => ({ uid, token: null }))
      )
    );

    const tokens = tokenLookups
      .map((t) => t.token)
      .filter((t) => typeof t === "string" && t.length > 0);

    if (tokens.length === 0) return;

    // FCM sendEachForMulticast handles up to 500 tokens per call.
    const message = {
      notification: {
        title: `${groupName} · ${city || "Nearby"}`,
        body: intent,
      },
      data: {
        type: "intent_match",
        groupId,
        groupName,
        categoryId,
        city: city || "",
      },
      tokens,
    };

    try {
      await admin.messaging().sendEachForMulticast(message);
    } catch (e) {
      console.warn("FCM multicast failed:", e?.message || e);
    }
  }
);
