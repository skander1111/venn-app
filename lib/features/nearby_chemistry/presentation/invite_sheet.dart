import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/nearby_chemistry_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';

class InviteSheet extends StatelessWidget {
  final String targetUid;
  final String targetName;
  final NearbyChemistryService chemService;

  const InviteSheet({
    super.key,
    required this.targetUid,
    required this.targetName,
    required this.chemService,
  });

  static Future<void> show(
    BuildContext context, {
    required String targetUid,
    required String targetName,
    required NearbyChemistryService chemService,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => InviteSheet(
        targetUid: targetUid,
        targetName: targetName,
        chemService: chemService,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0A1A0D),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: VennColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          const SizedBox(height: 20),

          Text(
            'Invite $targetName',
            style: GoogleFonts.cormorantGaramond(
              fontSize: 28,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'Send a low-pressure invite. They can accept or ignore.',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
          ),

          const SizedBox(height: 24),

          GridView.count(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.5,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: kInviteTypes.map((invite) {
              return GestureDetector(
                onTap: () async {
                  HapticFeedback.lightImpact();
                  await chemService.sendInvite(
                    targetUid: targetUid,
                    inviteType: invite['label']!,
                    inviteEmoji: invite['emoji']!,
                  );
                  if (!context.mounted) return;
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          '${invite['emoji']} Invite sent to $targetName'),
                      backgroundColor: VennColors.surface,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  );
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: VennColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: VennColors.green.withOpacity(0.25),
                    ),
                  ),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          invite['emoji']!,
                          style: const TextStyle(fontSize: 16),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          invite['label']!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
