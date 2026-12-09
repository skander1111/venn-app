import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../../core/widgets/venn_button.dart';
import '../../../core/widgets/venn_logo_animated.dart';
import '../../../core/widgets/venn_particle_bg.dart';
import 'register_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage>
    with SingleTickerProviderStateMixin {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();
  bool _loading = false;
  bool _obscure = true;

  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    ));
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _friendlyError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No account found with this email.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Wrong password. Try again or reset it below.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Wait a moment and try again.';
      case 'network-request-failed':
        return 'No internet connection.';
      default:
        return e.message ?? 'Sign in failed. Please try again.';
    }
  }

  Future<void> _login() async {
    if (_loading) return;

    final email = _emailController.text.trim();
    // Register page also trims the password — keep these consistent so
    // accounts created via this app can sign back in.
    final password = _passwordController.text.trim();

    debugPrint('[LoginPage] _login pressed (email: "$email", '
        'pw len: ${password.length})');

    FocusScope.of(context).unfocus();

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your email and password.')),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      debugPrint('[LoginPage] calling FirebaseAuth.signInWithEmailAndPassword');
      await _authService.signIn(email, password);
      debugPrint('[LoginPage] signIn OK, uid='
          '${FirebaseAuth.instance.currentUser?.uid}');

      // Analytics is best-effort — don't let it mask a successful sign-in.
      try {
        await AnalyticsService.logLogin();
      } catch (e, st) {
        debugPrint('[LoginPage] analytics logLogin failed (ignored): $e');
        debugPrintStack(stackTrace: st);
      }
      // AuthGate's userChanges() stream will rebuild and route us away.
    } on FirebaseAuthException catch (e) {
      debugPrint('[LoginPage] FirebaseAuthException '
          'code="${e.code}" message="${e.message}"');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_friendlyError(e)),
          backgroundColor: Colors.red.withOpacity(0.85),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
      );
    } catch (e, st) {
      debugPrint('[LoginPage] generic sign-in error: $e');
      debugPrintStack(stackTrace: st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sign in failed: $e'),
          backgroundColor: Colors.red.withOpacity(0.85),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showForgotPassword() {
    final controller = TextEditingController(
      text: _emailController.text.trim(),
    );
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reset password',
                style: GoogleFonts.bricolageGrotesque(
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  color: VennColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                "We'll send a reset link to your email.",
                style: TextStyle(
                    color: AppTheme.textMuted, fontSize: 13),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: controller,
                keyboardType: TextInputType.emailAddress,
                autofocus: true,
                style: const TextStyle(color: VennColors.textPrimary),
                decoration: const InputDecoration(
                  hintText: 'Email address',
                  prefixIcon: Icon(Icons.mail_outline_rounded,
                      color: AppTheme.textMuted, size: 20),
                ),
              ),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: () async {
                  final email = controller.text.trim();
                  if (email.isEmpty) return;
                  Navigator.of(context).pop();
                  try {
                    await _authService.sendPasswordReset(email);
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                            'Reset link sent to $email'),
                        backgroundColor: AppTheme.surface,
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(12)),
                      ),
                    );
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text(
                              'Could not send reset email. Check the address.')),
                    );
                  }
                },
                child: Container(
                  width: double.infinity,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [VennColors.greenDeep, VennColors.green],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: VennColors.green.withOpacity(0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      'Send reset link',
                      style: TextStyle(
                        color: VennColors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Animated aurora particle background
          const Positioned.fill(
            child: VennParticleBg(style: VennBgStyle.aurora),
          ),

          // Content
          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: SlideTransition(
                position: _slideAnim,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 0, 28, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 60),

                      // Animated Venn logo
                      const VennLogoAnimated(height: 68),
                      const SizedBox(height: 10),
                      Text(
                        'Less scrolling.\nMore living.',
                        style: VennType.display(size: 34, height: 1.05),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Small plans with real people near you.',
                        style: VennType.body(
                            size: 16, color: VennColors.textSecondary),
                      ),

                      const SizedBox(height: 52),

                      // Email field
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        enableSuggestions: false,
                        style: const TextStyle(
                          color: VennColors.textPrimary,
                          fontSize: 15,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Email address',
                          prefixIcon: Icon(
                            Icons.mail_outline_rounded,
                            color: VennColors.textDim,
                            size: 20,
                          ),
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Password field
                      TextField(
                        controller: _passwordController,
                        obscureText: _obscure,
                        textInputAction: TextInputAction.go,
                        onSubmitted: (_) => _login(),
                        style: const TextStyle(
                          color: VennColors.textPrimary,
                          fontSize: 15,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Password',
                          prefixIcon: const Icon(
                            Icons.lock_outline_rounded,
                            color: VennColors.textDim,
                            size: 20,
                          ),
                          suffixIcon: GestureDetector(
                            onTap: () =>
                                setState(() => _obscure = !_obscure),
                            child: Icon(
                              _obscure
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: VennColors.textMuted,
                              size: 20,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 28),

                      VennButton(
                        label: 'Sign in',
                        loading: _loading,
                        onPressed: _login,
                      ),

                      const SizedBox(height: 14),

                      // Forgot password
                      Center(
                        child: GestureDetector(
                          onTap: _showForgotPassword,
                          child: const Text(
                            'Forgot password?',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 13,
                              decoration: TextDecoration.underline,
                              decorationColor: AppTheme.textMuted,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Divider
                      Row(
                        children: [
                          const Expanded(
                            child: Divider(color: VennColors.border),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              'or',
                              style: TextStyle(
                                color: VennColors.textDim,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const Expanded(
                            child: Divider(color: VennColors.border),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      VennButton(
                        label: 'Create account',
                        outlined: true,
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RegisterPage(),
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 40),

                      // Footer
                      Center(
                        child: Text(
                          'By continuing you agree to our Terms & Privacy.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: VennColors.ink.withOpacity(0.2),
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}