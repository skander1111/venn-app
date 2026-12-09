import 'package:flutter/material.dart';
import '../../../core/theme/venn_colors.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/discovery_service.dart';
import '../../../core/theme/app_theme.dart';

class DiscoveryModePage extends StatefulWidget {
  const DiscoveryModePage({super.key});

  @override
  State<DiscoveryModePage> createState() => _DiscoveryModePageState();
}

class _DiscoveryModePageState extends State<DiscoveryModePage> {
  final _discoveryService = DiscoveryService();
  DiscoveryMode _currentMode = DiscoveryMode.both;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadMode();
  }

  Future<void> _loadMode() async {
    final mode = await _discoveryService.getDiscoveryMode();
    if (mounted) setState(() { _currentMode = mode; _loading = false; });
  }

  Future<void> _selectMode(DiscoveryMode mode) async {
    if (_saving) return;
    HapticFeedback.lightImpact();
    setState(() { _currentMode = mode; _saving = true; });

    try {
      await _discoveryService.setDiscoveryMode(mode);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Switched to ${_modeLabel(mode)} mode'),
          backgroundColor: AppTheme.surface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _modeLabel(DiscoveryMode mode) {
    switch (mode) {
      case DiscoveryMode.gps: return 'GPS Only';
      case DiscoveryMode.ble: return 'Bluetooth Only';
      case DiscoveryMode.both: return 'GPS + Bluetooth';
    }
  }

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
                    icon: const Icon(Icons.arrow_back_ios_rounded,
                        color: VennColors.textPrimary, size: 20),
                  ),
                  Text(
                    'Discovery Mode',
                    style: GoogleFonts.bricolageGrotesque(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      color: VennColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 6),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Choose how Venn finds people near you.',
                style: const TextStyle(
                    color: AppTheme.textMuted, fontSize: 14),
              ),
            ),

            const SizedBox(height: 28),

            if (_loading)
              const Expanded(
                child: Center(
                  child: CircularProgressIndicator(
                      color: AppTheme.rose, strokeWidth: 2),
                ),
              )
            else
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      _ModeCard(
                        icon: '🌍',
                        title: 'GPS Only',
                        lines: [
                          'Up to 5km range',
                          'Works outdoors and through walls',
                          'Stays active in background',
                          'Battery: moderate',
                        ],
                        warning: null,
                        isSelected: _currentMode == DiscoveryMode.gps,
                        isRecommended: false,
                        saving: _saving,
                        onTap: () => _selectMode(DiscoveryMode.gps),
                      ),

                      const SizedBox(height: 12),

                      _ModeCard(
                        icon: '📡',
                        title: 'Bluetooth Only',
                        lines: [
                          'Up to 30m range via Nearby Connections',
                          'Uses Wi-Fi + Bluetooth for best range',
                          'Only detects other Venn users',
                          'Battery: low',
                        ],
                        warning: null,
                        isSelected: _currentMode == DiscoveryMode.ble,
                        isRecommended: false,
                        saving: _saving,
                        onTap: () => _selectMode(DiscoveryMode.ble),
                      ),

                      const SizedBox(height: 12),

                      _ModeCard(
                        icon: '🔥',
                        title: 'GPS + Bluetooth',
                        lines: [
                          'GPS finds people up to 5km away',
                          'Bluetooth shows who is physically closest',
                          'Most complete experience',
                          'Battery: higher',
                        ],
                        warning: null,
                        isSelected: _currentMode == DiscoveryMode.both,
                        isRecommended: true,
                        saving: _saving,
                        onTap: () => _selectMode(DiscoveryMode.both),
                      ),

                      const SizedBox(height: 24),

                      // Info box
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: VennColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.info_outline_rounded,
                                    color: AppTheme.textMuted, size: 16),
                                SizedBox(width: 8),
                                Text(
                                  'Privacy',
                                  style: TextStyle(
                                    color: VennColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              '• Your GPS position is rounded to ~10m\n'
                              '• Bluetooth only broadcasts your Venn ID\n'
                              '• Going invisible stops all broadcasting\n'
                              '• No exact location is ever stored',
                              style: TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 12,
                                height: 1.6,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Mode card ─────────────────────────────────────────────────────────────────

class _ModeCard extends StatelessWidget {
  final String icon;
  final String title;
  final List<String> lines;
  final String? warning;
  final bool isSelected;
  final bool isRecommended;
  final bool saving;
  final VoidCallback onTap;

  const _ModeCard({
    required this.icon,
    required this.title,
    required this.lines,
    required this.warning,
    required this.isSelected,
    required this.isRecommended,
    required this.saving,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: saving ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.rose.withOpacity(0.08)
              : AppTheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? AppTheme.rose.withOpacity(0.5)
                : VennColors.border,
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: isSelected
              ? [BoxShadow(
                  color: AppTheme.rose.withOpacity(0.1),
                  blurRadius: 16)]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Icon container
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.rose.withOpacity(0.15)
                        : VennColors.surface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: Text(icon,
                        style: const TextStyle(fontSize: 22)),
                  ),
                ),

                const SizedBox(width: 14),

                // Title + badge
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: VennColors.textPrimary,
                        ),
                      ),
                      if (isRecommended) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                VennColors.orange,
                                VennColors.orangeDeep,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Best',
                            style: TextStyle(
                              color: VennColors.onAccent,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Check circle
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: isSelected
                        ? const LinearGradient(
                            colors: [
                              VennColors.orange,
                              VennColors.orangeDeep,
                            ],
                          )
                        : null,
                    border: isSelected
                        ? null
                        : Border.all(
                            color: VennColors.border,
                            width: 2),
                  ),
                  child: isSelected
                      ? const Icon(Icons.check_rounded,
                          color: VennColors.textPrimary, size: 14)
                      : null,
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Feature lines
            ...lines.map(
              (line) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      size: 13,
                      color: isSelected
                          ? AppTheme.rose
                          : AppTheme.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      line,
                      style: TextStyle(
                        fontSize: 12,
                        color: isSelected
                            ? VennColors.ink.withOpacity(0.8)
                            : AppTheme.textMuted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // iOS warning
            if (warning != null) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      size: 13, color: VennColors.sun),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      warning!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: VennColors.sun,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}