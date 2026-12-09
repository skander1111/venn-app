/// The vocabulary of intentions on Venn.
///
/// A `category` is the high-level bucket users browse and subscribe to
/// (Tech, Sports, Hobby, …). An `intent` is a starter template inside a
/// category — "Looking for a co-founder", "Need a gym partner". Users
/// pick a template, then tweak the wording.
///
/// All values are stored as plain strings on the `groups` doc:
/// - `category`: stable id, e.g. "tech"
/// - `intent`:   the headline the user picked or wrote, free text
///
/// IDs (not labels) are what we filter / subscribe / index by.

class IntentCategory {
  final String id;
  final String label;
  final String emoji;
  final List<String> intents;

  const IntentCategory({
    required this.id,
    required this.label,
    required this.emoji,
    required this.intents,
  });
}

/// Top-level taxonomy. Order here = order in the picker.
const List<IntentCategory> kIntentCategories = [
  IntentCategory(
    id: 'tech',
    label: 'Tech',
    emoji: '💻',
    intents: [
      'Looking for a coding buddy',
      'Want to learn React together',
      'Pair-program on a side project',
      'Anyone into AI / LLMs?',
      'Build a weekend hackathon team',
    ],
  ),
  IntentCategory(
    id: 'startup',
    label: 'Startup',
    emoji: '🚀',
    intents: [
      'Looking for a co-founder',
      'Need a technical co-founder',
      'Need a designer co-founder',
      'Looking for early users / beta testers',
      'Want to brainstorm ideas',
    ],
  ),
  IntentCategory(
    id: 'sports',
    label: 'Sports',
    emoji: '⚽',
    intents: [
      'Looking for a football team',
      'Need a tennis partner',
      'Pickup basketball nearby?',
      'Looking for a running buddy',
      'Anyone for badminton?',
    ],
  ),
  IntentCategory(
    id: 'fitness',
    label: 'Fitness',
    emoji: '🏋️',
    intents: [
      'Need a gym partner',
      'Looking for a workout accountability buddy',
      'Yoga class together?',
      'CrossFit / HIIT partner',
    ],
  ),
  IntentCategory(
    id: 'study',
    label: 'Study',
    emoji: '📚',
    intents: [
      'Study group for finals',
      'Language exchange partner',
      'Looking for a co-working buddy',
      'Read a book together',
    ],
  ),
  IntentCategory(
    id: 'career',
    label: 'Career',
    emoji: '💼',
    intents: [
      'Mentor wanted',
      'Want to mentor someone',
      'Job-hunting accountability group',
      'Open to networking nearby',
    ],
  ),
  IntentCategory(
    id: 'hobby',
    label: 'Hobby',
    emoji: '🎨',
    intents: [
      'Looking for a painting / drawing buddy',
      'Photography walk anyone?',
      'Pottery / ceramics together',
      'DIY / making projects',
      'Garden / urban-gardening crew',
    ],
  ),
  IntentCategory(
    id: 'outdoor',
    label: 'Outdoor',
    emoji: '🌳',
    intents: [
      'Hiking partner needed',
      'Cycling group',
      'Camping trip mates',
      'Long walk around the city',
    ],
  ),
  IntentCategory(
    id: 'driving',
    label: 'Driving',
    emoji: '🚗',
    intents: [
      'Carpool to a city nearby',
      'Road trip mates',
      'Driving lesson swap',
    ],
  ),
  IntentCategory(
    id: 'gaming',
    label: 'Gaming',
    emoji: '🎮',
    intents: [
      'Looking for a co-op / squad',
      'Local board game night',
      'Chess club',
      'Anyone into TTRPGs?',
    ],
  ),
  IntentCategory(
    id: 'music',
    label: 'Music',
    emoji: '🎵',
    intents: [
      'Looking to start a band',
      'Jam session this weekend',
      'Concert / festival buddy',
      'Vinyl trading meetup',
    ],
  ),
  IntentCategory(
    id: 'food',
    label: 'Food',
    emoji: '🍽️',
    intents: [
      'Try a new restaurant together',
      'Cooking club',
      'Coffee crawl',
      'Looking for a brunch crew',
    ],
  ),
  IntentCategory(
    id: 'travel',
    label: 'Travel',
    emoji: '✈️',
    intents: [
      'Travel buddy for next trip',
      'Weekend getaway crew',
      'Looking for a flatmate while traveling',
    ],
  ),
  IntentCategory(
    id: 'event',
    label: 'Event',
    emoji: '🎫',
    intents: [
      'Hosting a meetup — join me',
      'Going to {event} — anyone else?',
      'Birthday gathering, open invite',
      'Workshop I am running',
    ],
  ),
  IntentCategory(
    id: 'social',
    label: 'Social',
    emoji: '🎉',
    intents: [
      'New in town — meet up?',
      'Looking for new friends',
      'Casual hangout this evening',
      'Game night / drinks',
    ],
  ),
];

IntentCategory? intentCategoryById(String id) {
  for (final c in kIntentCategories) {
    if (c.id == id) return c;
  }
  return null;
}

/// How wide a group's reach should be.
///
/// - cityOnly  → only people in the same city see it / get notified
/// - nearby    → within ~25km radius of the creator's GPS
/// - anywhere  → no geographic filter (rare; for online intents)
enum GroupScope { cityOnly, nearby, anywhere }

extension GroupScopeExt on GroupScope {
  String get id {
    switch (this) {
      case GroupScope.cityOnly: return 'city_only';
      case GroupScope.nearby:   return 'nearby';
      case GroupScope.anywhere: return 'anywhere';
    }
  }

  String get label {
    switch (this) {
      case GroupScope.cityOnly: return 'In my city only';
      case GroupScope.nearby:   return 'Nearby (≤25 km)';
      case GroupScope.anywhere: return 'Anywhere';
    }
  }

  String get emoji {
    switch (this) {
      case GroupScope.cityOnly: return '🏙️';
      case GroupScope.nearby:   return '📍';
      case GroupScope.anywhere: return '🌍';
    }
  }

  static GroupScope fromId(String? id) {
    switch (id) {
      case 'nearby':   return GroupScope.nearby;
      case 'anywhere': return GroupScope.anywhere;
      default:         return GroupScope.cityOnly;
    }
  }
}
