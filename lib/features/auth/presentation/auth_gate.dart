import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/venn_colors.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/services/discovery_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../home/presentation/home_shell.dart';
import '../../profile/presentation/profile_setup_page.dart';
import '../../../core/widgets/venn_logo.dart';
import 'login_page.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.userChanges(),
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: AppTheme.background,
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  VennLogo(height: 56),
                  SizedBox(height: 32),
                  CircularProgressIndicator(
                    color: AppTheme.green,
                    strokeWidth: 2,
                  ),
                ],
              ),
            ),
          );
        }

        final user = authSnapshot.data;

        // Not logged in
        if (user == null) {
          return const LoginPage();
        }

        // Logged in — check profile setup
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .snapshots(),
          builder: (context, profileSnapshot) {
            if (profileSnapshot.hasError) {
              return Scaffold(
                backgroundColor: AppTheme.background,
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.wifi_off_rounded,
                          color: AppTheme.textMuted, size: 48),
                      const SizedBox(height: 16),
                      const Text(
                        'Connection error.\nCheck your internet and try again.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textMuted),
                      ),
                      const SizedBox(height: 20),
                      TextButton(
                        onPressed: () => FirebaseAuth.instance.signOut(),
                        child: const Text('Sign out',
                            style: TextStyle(color: AppTheme.green)),
                      ),
                    ],
                  ),
                ),
              );
            }

            if (profileSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                backgroundColor: AppTheme.background,
                body: Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.green,
                    strokeWidth: 2,
                  ),
                ),
              );
            }

            final doc = profileSnapshot.data;

            if (doc == null || !doc.exists) {
              return const ProfileSetupPage();
            }

            final data = doc.data() ?? {};
            final name = (data['name'] ?? '').toString();

            if (name.isEmpty) {
              return const ProfileSetupPage();
            }

            WidgetsBinding.instance.addPostFrameCallback((_) {
              DiscoveryService().initFromSavedMode();
              AnalyticsService.setUserId(user.uid);
              // Make sure this device's FCM token is on the user doc.
              // NotificationService.init() runs at app launch, but at that
              // point the user might not be signed in yet — this re-saves
              // the token now that we *know* there's a uid.
              NotificationService.saveFcmToken();
            });

            return const HomeShell();
          },
        );
      },
    );
  }
}

// ── Unverified screen ─────────────────────────────────────────────────────────

class _UnverifiedPage extends StatefulWidget {
  final User user;
  const _UnverifiedPage({required this.user});

  @override
  State<_UnverifiedPage> createState() => _UnverifiedPageState();
}

class _UnverifiedPageState extends State<_UnverifiedPage> {
  bool _checking = false;
  bool _resending = false;

  Future<void> _checkVerification() async {
    setState(() => _checking = true);
    try {
      await widget.user.reload();
      final refreshed = FirebaseAuth.instance.currentUser;
      if (refreshed == null || !refreshed.emailVerified) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Email not verified yet. Check your inbox.'),
            backgroundColor: AppTheme.surface,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      } else {
        // Force a server-side token refresh — this guarantees userChanges()
        // emits with the updated emailVerified=true state.
        await refreshed.getIdToken(true);
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _resendEmail() async {
    setState(() => _resending = true);
    try {
      await widget.user.sendEmailVerification();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Verification email sent!'),
          backgroundColor: AppTheme.surface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [
                    VennColors.green,
                    VennColors.sky,
                  ],
                ).createShader(bounds),
                child: const Icon(
                  Icons.mark_email_unread_rounded,
                  size: 72,
                  color: VennColors.onAccent,
                ),
              ),

              const SizedBox(height: 28),

              Text(
                'Verify your email',
                style: GoogleFonts.bricolageGrotesque(
                  fontSize: 34,
                  fontWeight: FontWeight.w600,
                  color: VennColors.textPrimary,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                'We sent a verification link to\n${widget.user.email}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 15,
                  height: 1.6,
                ),
              ),

              const SizedBox(height: 40),

              // Check verification
              GestureDetector(
                onTap: _checking ? null : _checkVerification,
                child: Container(
                  width: double.infinity,
                  height: 54,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        VennColors.green,
                        VennColors.sky,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.green.withOpacity(0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Center(
                    child: _checking
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: VennColors.textPrimary,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            "I've verified my email",
                            style: TextStyle(
                              color: VennColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Resend
              GestureDetector(
                onTap: _resending ? null : _resendEmail,
                child: Container(
                  width: double.infinity,
                  height: 54,
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.green.withOpacity(0.3),
                    ),
                  ),
                  child: Center(
                    child: _resending
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: AppTheme.green,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Resend verification email',
                            style: TextStyle(
                              color: AppTheme.green,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Sign out
              GestureDetector(
                onTap: () => FirebaseAuth.instance.signOut(),
                child: const Text(
                  'Sign out',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
