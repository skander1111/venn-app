import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/nearby_chemistry_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';

class ChemistryToolsSheet extends StatefulWidget {
  final NearbyChemistryService chemService;
  final Function(String) onSendMessage;
  final String otherName;

  const ChemistryToolsSheet({
    super.key,
    required this.chemService,
    required this.onSendMessage,
    required this.otherName,
  });

  static Future<void> show(
    BuildContext context, {
    required NearbyChemistryService chemService,
    required Function(String) onSendMessage,
    required String otherName,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => ChemistryToolsSheet(
        chemService: chemService,
        onSendMessage: onSendMessage,
        otherName: otherName,
      ),
    );
  }

  @override
  State<ChemistryToolsSheet> createState() => _ChemistryToolsSheetState();
}

class _ChemistryToolsSheetState extends State<ChemistryToolsSheet> {
  int _tab = 0;
  PickupTone _tone = PickupTone.funny;
  String _currentPickupLine = '';
  String _currentDare = '';
  String _venueType = 'general';

  @override
  void initState() {
    super.initState();
    _refreshPickupLine();
    _refreshDare();
  }

  void _refreshPickupLine() {
    setState(() {
      _currentPickupLine = widget.chemService.getPickupLine(_tone);
    });
  }

  void _refreshDare() {
    setState(() {
      _currentDare = widget.chemService.getDare(_venueType);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Color(0xFF0A1A0D),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: VennColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          const SizedBox(height: 16),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Break the Ice',
              style: GoogleFonts.cormorantGaramond(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Tab selector
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                color: VennColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: VennColors.border),
              ),
              child: Row(
                children: [
                  _TabBtn(
                    label: '🎮 Games',
                    active: _tab == 0,
                    onTap: () => setState(() => _tab = 0),
                  ),
                  _TabBtn(
                    label: '💬 Lines',
                    active: _tab == 1,
                    onTap: () => setState(() => _tab = 1),
                  ),
                  _TabBtn(
                    label: '🎲 Dares',
                    active: _tab == 2,
                    onTap: () => setState(() => _tab = 2),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _tab == 0
                  ? _GamesTab(
                      onSend: (msg) {
                        widget.onSendMessage(msg);
                        Navigator.of(context).pop();
                      },
                    )
                  : _tab == 1
                      ? _PickupTab(
                          line: _currentPickupLine,
                          tone: _tone,
                          onToneChange: (t) {
                            setState(() => _tone = t);
                            _refreshPickupLine();
                          },
                          onRefresh: _refreshPickupLine,
                          onSend: (msg) {
                            widget.onSendMessage(msg);
                            Navigator.of(context).pop();
                          },
                        )
                      : _DaresTab(
                          dare: _currentDare,
                          venueType: _venueType,
                          onVenueChange: (v) {
                            setState(() => _venueType = v);
                            _refreshDare();
                          },
                          onRefresh: _refreshDare,
                          onSend: (msg) {
                            widget.onSendMessage(msg);
                            Navigator.of(context).pop();
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Tab button ────────────────────────────────────────────────────────────────

class _TabBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _TabBtn({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            gradient: active
                ? const LinearGradient(
                    colors: [VennColors.greenDeep, VennColors.green],
                  )
                : null,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: active ? Colors.white : AppTheme.textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Games tab ─────────────────────────────────────────────────────────────────

class _GamesTab extends StatelessWidget {
  final Function(String) onSend;
  const _GamesTab({required this.onSend});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: kGames.map((game) {
        return GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            onSend(
                '🎮 ${game['name']} — ${game['description']} Who goes first?');
          },
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: VennColors.surface,
              borderRadius: BorderRadius.circular(16),
              border:
                  Border.all(color: VennColors.green.withOpacity(0.2)),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: VennColors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(
                      game['emoji']!,
                      style: const TextStyle(fontSize: 22),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        game['name']!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        game['description']!,
                        style: const TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.play_arrow_rounded,
                  color: VennColors.green,
                  size: 20,
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ── Pickup lines tab ──────────────────────────────────────────────────────────

class _PickupTab extends StatelessWidget {
  final String line;
  final PickupTone tone;
  final Function(PickupTone) onToneChange;
  final VoidCallback onRefresh;
  final Function(String) onSend;

  const _PickupTab({
    required this.line,
    required this.tone,
    required this.onToneChange,
    required this.onRefresh,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'CHOOSE TONE',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMuted,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: PickupTone.values.map((t) {
            final isSelected = t == tone;
            return GestureDetector(
              onTap: () => onToneChange(t),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? VennColors.green.withOpacity(0.15)
                      : VennColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected
                        ? VennColors.green.withOpacity(0.5)
                        : VennColors.border,
                  ),
                ),
                child: Text(
                  t.label,
                  style: TextStyle(
                    fontSize: 12,
                    color: isSelected ? Colors.white : AppTheme.textMuted,
                    fontWeight: isSelected
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 20),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: VennColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: VennColors.green.withOpacity(0.3)),
            boxShadow: [
              BoxShadow(
                color: VennColors.green.withOpacity(0.08),
                blurRadius: 16,
              ),
            ],
          ),
          child: Column(
            children: [
              Text(
                '"$line"',
                style: GoogleFonts.cormorantGaramond(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  height: 1.5,
                  fontStyle: FontStyle.italic,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: VennColors.green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  '👆 Say this in real life — not in chat',
                  style: TextStyle(
                    color: VennColors.green,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: onRefresh,
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: VennColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: VennColors.border),
                  ),
                  child: const Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.refresh_rounded,
                            color: AppTheme.textMuted, size: 16),
                        SizedBox(width: 6),
                        Text(
                          'New line',
                          style: TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                onTap: () => onSend(
                    '😄 Venn gave me a line: "$line" — say that in person if you dare'),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [VennColors.greenDeep, VennColors.green],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: VennColors.green.withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      'Send as challenge',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 24),
      ],
    );
  }
}

// ── Dares tab ─────────────────────────────────────────────────────────────────

class _DaresTab extends StatelessWidget {
  final String dare;
  final String venueType;
  final Function(String) onVenueChange;
  final VoidCallback onRefresh;
  final Function(String) onSend;

  const _DaresTab({
    required this.dare,
    required this.venueType,
    required this.onVenueChange,
    required this.onRefresh,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    const emojis = {
      'gym': '🏋️',
      'cafe': '☕',
      'restaurant': '🍽️',
      'club': '🎵',
      'park': '🌳',
      'general': '📍',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'WHERE ARE YOU?',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppTheme.textMuted,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kVenueDares.keys.map((venue) {
            final isSelected = venue == venueType;
            return GestureDetector(
              onTap: () => onVenueChange(venue),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? VennColors.green.withOpacity(0.15)
                      : VennColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected
                        ? VennColors.green.withOpacity(0.5)
                        : VennColors.border,
                  ),
                ),
                child: Text(
                  '${emojis[venue]} $venue',
                  style: TextStyle(
                    fontSize: 12,
                    color: isSelected ? Colors.white : AppTheme.textMuted,
                    fontWeight: isSelected
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: 20),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: VennColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: VennColors.green.withOpacity(0.3)),
          ),
          child: Column(
            children: [
              const Text('🎲', style: TextStyle(fontSize: 36)),
              const SizedBox(height: 12),
              Text(
                dare,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Text(
                'Play rock paper scissors first — loser does the dare',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: onRefresh,
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: VennColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: VennColors.border),
                  ),
                  child: const Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.refresh_rounded,
                            color: AppTheme.textMuted, size: 16),
                        SizedBox(width: 6),
                        Text(
                          'New dare',
                          style: TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                onTap: () => onSend(
                    '🎲 Dare challenge: $dare — rock paper scissors first, loser does it!'),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [VennColors.greenDeep, VennColors.green],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: VennColors.green.withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      'Send dare',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 24),
      ],
    );
  }
}
