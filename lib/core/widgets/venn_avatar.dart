import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../theme/venn_colors.dart';

class VennAvatar extends StatelessWidget {
  final String? photoUrl;
  final String name;
  final double size;
  final bool showOnlineDot;
  final bool isOnline;

  const VennAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.size = 50,
    this.showOnlineDot = false,
    this.isOnline = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [
                VennColors.green.withOpacity(0.3),
                VennColors.blue.withOpacity(0.3),
              ],
            ),
            border: Border.all(
              color: VennColors.green.withOpacity(0.4),
              width: 1.5,
            ),
          ),
          child: ClipOval(
            child: _buildImage(),
          ),
        ),
        if (showOnlineDot)
          Positioned(
            bottom: 1,
            right: 1,
            child: Container(
              width: size * 0.22,
              height: size * 0.22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isOnline
                    ? VennColors.leaf
                    : AppTheme.textMuted,
                border: Border.all(
                  color: AppTheme.background,
                  width: 1.5,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildImage() {
    // Has a real photo URL
    if (photoUrl != null && photoUrl!.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: photoUrl!,
        fit: BoxFit.cover,
        width: size,
        height: size,
        placeholder: (context, url) => _buildInitials(),
        errorWidget: (context, url, error) => _buildInitials(),
      );
    }

    return _buildInitials();
  }

  Widget _buildInitials() {
    return Container(
      width: size,
      height: size,
      color: Colors.transparent,
      child: Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: GoogleFonts.bricolageGrotesque(
            fontSize: size * 0.4,
            fontWeight: FontWeight.w600,
            color: VennColors.textPrimary,
          ),
        ),
      ),
    );
  }
}