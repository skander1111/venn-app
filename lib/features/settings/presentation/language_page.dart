import 'package:flutter/material.dart';
import '../../../core/theme/venn_colors.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/services/language_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../main.dart';

class _Language {
  final String code;
  final String flag;
  final String name;
  final String nativeName;

  const _Language({
    required this.code,
    required this.flag,
    required this.name,
    required this.nativeName,
  });
}

const _languages = [
  _Language(code: 'en', flag: '🇬🇧', name: 'English', nativeName: 'English'),
  _Language(code: 'fr', flag: '🇫🇷', name: 'French', nativeName: 'Français'),
  _Language(code: 'zh', flag: '🇨🇳', name: 'Chinese', nativeName: '中文'),
  _Language(code: 'hi', flag: '🇮🇳', name: 'Hindi', nativeName: 'हिंदी'),
  _Language(code: 'ar', flag: '🇸🇦', name: 'Arabic', nativeName: 'العربية'),
];

class LanguagePage extends StatefulWidget {
  const LanguagePage({super.key});

  @override
  State<LanguagePage> createState() => _LanguagePageState();
}

class _LanguagePageState extends State<LanguagePage> {
  late String _selectedCode;

  @override
  void initState() {
    super.initState();
    _selectedCode = localeNotifier.value.languageCode;
  }

  Future<void> _select(String code) async {
    HapticFeedback.selectionClick();
    setState(() => _selectedCode = code);
    final locale = Locale(code);
    await LanguageService.saveLocale(locale);
    localeNotifier.value = locale;
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 16, 0),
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
                    s.chooseLanguage,
                    style: GoogleFonts.bricolageGrotesque(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      color: VennColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 20),
              child: Text(
                s.chooseLanguageSub,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 13,
                ),
              ),
            ),

            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: _languages.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final lang = _languages[i];
                  final isSelected = lang.code == _selectedCode;
                  return GestureDetector(
                    onTap: () => _select(lang.code),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 16),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppTheme.green.withOpacity(0.08)
                            : AppTheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? AppTheme.green.withOpacity(0.5)
                              : VennColors.border,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Text(
                            lang.flag,
                            style: const TextStyle(fontSize: 28),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lang.name,
                                  style: TextStyle(
                                    color: isSelected
                                        ? VennColors.textPrimary
                                        : VennColors.textPrimary,
                                    fontSize: 15,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  lang.nativeName,
                                  style: TextStyle(
                                    color: isSelected
                                        ? AppTheme.green
                                        : AppTheme.textMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AnimatedOpacity(
                            opacity: isSelected ? 1 : 0,
                            duration: const Duration(milliseconds: 180),
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: AppTheme.green,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                color: VennColors.onAccent,
                                size: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
