import 'package:flutter/material.dart';
import '../../../core/theme/venn_colors.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_theme.dart';

enum LegalPageType { privacy, terms }

class LegalPage extends StatelessWidget {
  final LegalPageType type;

  const LegalPage({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 24, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_ios_rounded,
                      color: VennColors.textPrimary,
                      size: 20,
                    ),
                  ),
                  Text(
                    type == LegalPageType.privacy
                        ? 'Privacy Policy'
                        : 'Terms of Service',
                    style: GoogleFonts.bricolageGrotesque(
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      color: VennColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
                child: type == LegalPageType.privacy
                    ? const _PrivacyContent()
                    : const _TermsContent(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Privacy Policy ────────────────────────────────────────────────────────────

class _PrivacyContent extends StatelessWidget {
  const _PrivacyContent();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _LastUpdated('March 2026'),

        _Section(
          'Who we are',
          'Venn is a social app that helps people meet in real life: it shows small plans near you that you can join or start, with a short-lived chat to coordinate the meetup.',
        ),

        _Section(
          'What data we collect',
          '• Email address — used for authentication\n'
          '• Display name, age, and bio — shown on your profile\n'
          '• Profile photos — stored securely in Firebase Storage\n'
          '• GPS location — used to show you nearby people and places. We round your coordinates to approximately 10 meters for privacy\n'
          '• Plans and messages — stored in Firestore; plans are visible to other users, plan chats only to the people who joined\n'
          '• Reputation ratings — submitted by other users after real interactions\n'
          '• Device token — used to deliver push notifications',
        ),

        _Section(
          'How we use your data',
          '• To show your profile to nearby users when you are visible\n'
          '• To show you plans and places near you\n'
          '• To deliver messages and notifications\n'
          '• To calculate your reputation score from ratings\n'
          '• To improve app features using anonymous analytics',
        ),

        _Section(
          'Location data',
          'Your GPS location is only used while you have visibility enabled. We never store your exact real-time location permanently. Location is rounded to protect your privacy. You can disable location at any time in your device settings or turn off visibility in the app.',
        ),

        _Section(
          'Who can see your data',
          '• Your profile, photos, and bio are visible to other Venn users when you are set to visible\n'
          '• Plans you start are visible to people near you; plan chats are visible only to people who joined\n'
          '• Your reputation score and tags are publicly visible on your profile\n'
          '• Your messages are only visible to you and the person you are chatting with\n'
          '• We never sell your data to third parties',
        ),

        _Section(
          'Data retention',
          '• Plan chats close automatically a day after the plan\n'
          '• Group chats expire after 6 hours\n'
          '• Account data is kept until you delete your account\n'
          '• When you delete your account, all your data is permanently removed',
        ),

        _Section(
          'Your rights',
          '• You can edit or delete your profile at any time\n'
          '• You can delete your account permanently from Profile → Delete Account\n'
          '• You can turn off visibility to stop appearing in discovery\n'
          '• You can block any user to prevent them seeing your content',
        ),

        _Section(
          'Third party services',
          '• Firebase (Google) — authentication, database, storage, analytics\n'
          '• Foursquare — place data for the map\n'
          '• OpenStreetMap — map tiles\n'
          '• Firebase Cloud Messaging — push notifications',
        ),

        _Section(
          'Children',
          'Venn is not intended for users under 18 years of age. By using the app you confirm you are 18 or older.',
        ),

        _Section(
          'Contact',
          'For any privacy questions or data requests, contact us at:\nprivacy@venn.app',
        ),
      ],
    );
  }
}

// ── Terms of Service ──────────────────────────────────────────────────────────

class _TermsContent extends StatelessWidget {
  const _TermsContent();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _LastUpdated('March 2026'),

        _Section(
          'Acceptance',
          'By using Venn you agree to these Terms of Service. If you do not agree, do not use the app.',
        ),

        _Section(
          'Eligibility',
          'You must be at least 18 years old to use Venn. By creating an account you confirm you are 18 or older.',
        ),

        _Section(
          'Your account',
          '• You are responsible for keeping your account secure\n'
          '• You must provide accurate information when registering\n'
          '• One account per person\n'
          '• You must verify your email to access the app',
        ),

        _Section(
          'Acceptable use',
          'You agree NOT to:\n'
          '• Impersonate any person or use a fake identity\n'
          '• Post content that is illegal, harmful, threatening, or offensive\n'
          '• Harass, stalk, or harm other users\n'
          '• Post sexually explicit content\n'
          '• Use the app to spam or advertise\n'
          '• Attempt to hack or reverse engineer the app\n'
          '• Use automated bots or scripts',
        ),

        _Section(
          'Content',
          '• You own the content you post\n'
          '• By posting, you give Venn a license to display your content to other users\n'
          '• Plan chats close a day after the plan\n'
          '• We may remove content that violates these terms',
        ),

        _Section(
          'Reputation system',
          '• Ratings are submitted by real users after real interactions\n'
          '• Ratings are based on genuine experiences\n'
          '• Submitting fake or malicious ratings is a violation of these terms\n'
          '• We reserve the right to remove ratings that violate community standards',
        ),

        _Section(
          'Termination',
          'We reserve the right to suspend or terminate accounts that violate these terms without notice. You may delete your own account at any time from the app.',
        ),

        _Section(
          'Disclaimer',
          'Venn is provided as-is. We do not guarantee that the app will always be available, error-free, or secure. Use the app at your own risk.',
        ),

        _Section(
          'Changes to terms',
          'We may update these terms at any time. Continued use of the app after changes means you accept the new terms.',
        ),

        _Section(
          'Contact',
          'For any questions about these terms:\nlegal@venn.app',
        ),
      ],
    );
  }
}

// ── Shared widgets ────────────────────────────────────────────────────────────

class _LastUpdated extends StatelessWidget {
  final String date;
  const _LastUpdated(this.date);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Text(
        'Last updated: $date',
        style: const TextStyle(
          color: AppTheme.textMuted,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String body;
  const _Section(this.title, this.body);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: VennColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: const TextStyle(
              color: AppTheme.textMuted,
              fontSize: 13,
              height: 1.7,
            ),
          ),
        ],
      ),
    );
  }
}
