import 'package:flutter/material.dart';
import '../theme/venn_colors.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/block_service.dart';
import '../theme/app_theme.dart';

class BlockReportSheet extends StatefulWidget {
  final String targetUid;
  final String targetName;

  const BlockReportSheet({
    super.key,
    required this.targetUid,
    required this.targetName,
  });

  static Future<void> show(
    BuildContext context, {
    required String targetUid,
    required String targetName,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => BlockReportSheet(
        targetUid: targetUid,
        targetName: targetName,
      ),
    );
  }

  @override
  State<BlockReportSheet> createState() => _BlockReportSheetState();
}

class _BlockReportSheetState extends State<BlockReportSheet> {
  final _blockService = BlockService();
  bool _loading = false;

  Future<void> _block() async {
    HapticFeedback.mediumImpact();
    setState(() => _loading = true);
    try {
      await _blockService.blockUser(widget.targetUid, widget.targetName);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${widget.targetName} blocked.'),
          backgroundColor: AppTheme.surface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _report(String reason) async {
    HapticFeedback.mediumImpact();
    setState(() => _loading = true);
    try {
      await _blockService.reportUser(
        targetUid: widget.targetUid,
        targetName: widget.targetName,
        reason: reason,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Report submitted. Thank you.'),
          backgroundColor: AppTheme.surface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showReportReasons() {
    final reasons = [
      'Fake profile',
      'Inappropriate content',
      'Harassment',
      'Spam',
      'Underage user',
      'Other',
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: VennColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
              'Report reason',
              style: GoogleFonts.bricolageGrotesque(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: VennColors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            ...reasons.map(
              (reason) => GestureDetector(
                onTap: () {
                  Navigator.of(context).pop();
                  _report(reason);
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      vertical: 14, horizontal: 16),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: VennColors.border),
                  ),
                  child: Text(
                    reason,
                    style: const TextStyle(
                      color: VennColors.textPrimary,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: VennColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle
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
            widget.targetName,
            style: GoogleFonts.bricolageGrotesque(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: VennColors.textPrimary,
            ),
          ),

          const SizedBox(height: 24),

          if (_loading)
            const CircularProgressIndicator(
              color: AppTheme.rose,
              strokeWidth: 2,
            )
          else ...[
            // Block button
            GestureDetector(
              onTap: _block,
              child: Container(
                width: double.infinity,
                height: 52,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.red.withOpacity(0.4),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.block_rounded,
                        color: Colors.red, size: 20),
                    SizedBox(width: 10),
                    Text(
                      'Block user',
                      style: TextStyle(
                        color: Colors.red,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 10),

            // Report button
            GestureDetector(
              onTap: _showReportReasons,
              child: Container(
                width: double.infinity,
                height: 52,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: VennColors.sun.withOpacity(0.4),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.flag_rounded,
                        color: VennColors.sun, size: 20),
                    SizedBox(width: 10),
                    Text(
                      'Report user',
                      style: TextStyle(
                        color: VennColors.sun,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 10),

            // Cancel
            GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                width: double.infinity,
                height: 52,
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: VennColors.border),
                ),
                child: const Center(
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}