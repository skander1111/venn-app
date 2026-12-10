// Seeds the LOCAL Firebase emulators (never the real project) with demo
// people, plans and chats for the automated screenshot run.
// Needs FIREBASE_AUTH_EMULATOR_HOST and FIRESTORE_EMULATOR_HOST to be set.
const admin = require('firebase-admin');

if (!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_AUTH_EMULATOR_HOST) {
  console.error('Refusing to run: emulator hosts not set.');
  process.exit(1);
}

admin.initializeApp({ projectId: 'venn-59f2e' });
const auth = admin.auth();
const db = admin.firestore();
const { Timestamp, FieldValue } = admin.firestore;

const DORTMUND = { lat: 51.5136, lng: 7.4653 };
const PASSWORD = 'venn-screenshots-123';

const people = [
  { uid: 'me', name: 'Skander', email: 'skander@venn.test', bio: 'EE student, football on Sundays, always up for coffee.' },
  { uid: 'lena', name: 'Lena', email: 'lena@venn.test', bio: 'New in Dortmund. Bouldering and board games.' },
  { uid: 'jonas', name: 'Jonas', email: 'jonas@venn.test', bio: 'Runner. Phoenix-See every evening.' },
  { uid: 'mia', name: 'Mia', email: 'mia@venn.test', bio: 'Design student, coffee snob.' },
  { uid: 'felix', name: 'Felix', email: 'felix@venn.test', bio: 'Football and techno.' },
];

function at(hoursFromNow) {
  const d = new Date(Date.now() + hoursFromNow * 3600 * 1000);
  d.setMinutes(hoursFromNow % 1 === 0 ? 0 : 30, 0, 0);
  return d;
}

function jitter(i) {
  return { lat: DORTMUND.lat + (i % 3 - 1) * 0.004, lng: DORTMUND.lng + (i % 2 ? 0.005 : -0.004) };
}

async function main() {
  for (const p of people) {
    await auth.createUser({ uid: p.uid, email: p.email, password: PASSWORD, displayName: p.name, emailVerified: true });
    const pos = jitter(people.indexOf(p));
    await db.collection('users').doc(p.uid).set({
      name: p.name,
      bio: p.bio,
      photoUrl: '',
      photos: [],
      intents: ['friends', 'activity'],
      isVisible: true,
      lat: pos.lat,
      lng: pos.lng,
      city: 'Dortmund',
      reputationScore: 0,
      ratingCount: 0,
      createdAt: Timestamp.now(),
    });
  }

  const plans = [
    { id: 'football', creator: 'felix', members: ['felix', 'me', 'jonas', 'lena'], title: 'Sunday football in Westfalenpark', cat: 'sports', emoji: '⚽', label: 'Sports', place: 'Westfalenpark, main lawn', start: at(20), max: 10, note: 'All levels. Bring water, we have a ball.' },
    { id: 'coffee', creator: 'mia', members: ['mia', 'lena'], title: 'Coffee & study session', cat: 'study', emoji: '📚', label: 'Study', place: 'Café Extrablatt, Hansaplatz', start: at(1.5), max: 4, note: 'Bringing my laptop, quiet table by the window.' },
    { id: 'run', creator: 'jonas', members: ['jonas'], title: 'Easy 5k around Phoenix-See', cat: 'sports', emoji: '🏃', label: 'Sports', place: 'Phoenix-See, Kulturinsel', start: at(3), max: 6, note: 'Chill pace, ~6 min/km.' },
    { id: 'games', creator: 'lena', members: ['lena', 'me', 'mia'], title: 'Board games night', cat: 'social', emoji: '🎲', label: 'Social', place: 'Spielbar Dortmund', start: at(48), max: 6, note: 'Catan + Codenames. Newbies welcome!' },
    { id: 'startup', creator: 'me', members: ['me'], title: 'Startup ideas over pizza', cat: 'startup', emoji: '🚀', label: 'Startup', place: 'Pizzeria Da Mimmo', start: at(26), max: 5, note: 'Pitch your idea in 2 minutes, get honest feedback.' },
    { id: 'climb', creator: 'lena', members: ['lena', 'felix', 'mia', 'jonas'], title: 'Bouldering for beginners', cat: 'sports', emoji: '🧗', label: 'Sports', place: 'Bergwerk Bouldern', start: at(72), max: 4, note: 'Full! Next one soon.' },
  ];
  const byUid = Object.fromEntries(people.map(p => [p.uid, p.name]));

  for (const [i, p] of plans.entries()) {
    const pos = jitter(i + 1);
    await db.collection('groups').doc(p.id).set({
      name: p.title,
      description: p.note,
      activityType: p.label,
      activityEmoji: p.emoji,
      groupType: 'open',
      minRating: 0,
      approvalRequired: false,
      creatorId: p.creator,
      creatorName: byUid[p.creator],
      memberIds: p.members,
      memberNames: Object.fromEntries(p.members.map(m => [m, byUid[m]])),
      messageCount: 0,
      isLive: false,
      liveCount: 0,
      categoryId: p.cat,
      intent: p.title,
      scope: 'city',
      city: 'Dortmund',
      cityNormalized: 'dortmund',
      eventStartAt: Timestamp.fromDate(p.start),
      lat: pos.lat,
      lng: pos.lng,
      maxMembers: p.max,
      placeName: p.place,
      isPlan: true,
      createdAt: Timestamp.now(),
      expiresAt: Timestamp.fromDate(new Date(p.start.getTime() + 24 * 3600 * 1000)),
      lastMessage: '',
      lastMessageAt: Timestamp.now(),
    });
  }

  // A few messages in the football plan chat.
  const chat = [
    ['felix', 'Hey everyone! Really looking forward to this 🙌'],
    ['lena', "First time joining a plan like this, how will I find you?"],
    ['felix', "I'll wear something orange 🧡 meet by the big oak at the main lawn"],
    ['jonas', "I'll bring a second ball"],
  ];
  for (const [i, [uid, text]] of chat.entries()) {
    await db.collection('groups').doc('football').collection('messages').add({
      senderId: uid,
      senderName: byUid[uid],
      text,
      createdAt: Timestamp.fromDate(new Date(Date.now() - (60 - i * 10) * 60000)),
    });
  }
  await db.collection('groups').doc('football').update({
    lastMessage: chat[chat.length - 1][1],
    messageCount: chat.length,
  });

  // A direct message thread with Lena.
  await db.collection('chats').doc('me_lena').set({
    participants: ['me', 'lena'],
    participantNames: { me: 'Skander', lena: 'Lena' },
    lastMessage: 'See you Sunday at the park!',
    lastMessageAt: Timestamp.now(),
    createdAt: Timestamp.now(),
  });
  await db.collection('chats').doc('me_lena').collection('messages').add({
    senderId: 'lena',
    text: 'See you Sunday at the park!',
    createdAt: Timestamp.now(),
  });

  console.log(`Seeded ${people.length} people, ${plans.length} plans, ${chat.length} plan messages, 1 DM.`);
}

main().catch(e => { console.error(e); process.exit(1); });
