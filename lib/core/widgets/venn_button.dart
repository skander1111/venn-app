import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/venn_colors.dart';

enum VennButtonStyle {
  primary,   // deep → electric → lime gradient
  secondary, // glass border
  indigo,    // deep green gradient (backwards compat)
  gold,      // gold gradient
  danger,    // red tint
  ghost,     // transparent
}

class VennButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final VennButtonStyle style;
  final double height;
  final IconData? icon;
  final Widget? trailing;

  // outlined: true maps to style: secondary (backwards compat)
  const VennButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
    bool outlined = false,
    VennButtonStyle style = VennButtonStyle.primary,
    this.height = 52,
    this.icon,
    this.trailing,
  }) : style = outlined ? VennButtonStyle.secondary : style;

  @override
  State<VennButton> createState() => _VennButtonState();
}

class _VennButtonState extends State<VennButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      lowerBound: 0.95,
      upperBound: 1.0,
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(_) {
    _controller.reverse();
    HapticFeedback.lightImpact();
  }

  void _onTapUp(_) {
    _controller.forward();
    if (!widget.loading) widget.onPressed?.call();
  }

  void _onTapCancel() => _controller.forward();

  BoxDecoration _decoration() {
    switch (widget.style) {
      case VennButtonStyle.primary:
        return BoxDecoration(
          gradient: widget.loading
              ? null
              : const LinearGradient(
                  colors: [
                    VennColors.greenDeep,
                    VennColors.green,
                    VennColors.greenBright,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          color: widget.loading ? VennColors.border : null,
          borderRadius: BorderRadius.circular(16),
          boxShadow: widget.loading
              ? []
              : [
                  BoxShadow(
                    color: VennColors.green.withOpacity(0.4),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                    spreadRadius: -4,
                  ),
                  BoxShadow(
                    color: VennColors.greenBright.withOpacity(0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
        );

      case VennButtonStyle.indigo:
        return BoxDecoration(
          gradient: const LinearGradient(
            colors: [VennColors.greenDeep, VennColors.green],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: VennColors.green.withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 8),
              spreadRadius: -2,
            ),
          ],
        );

      case VennButtonStyle.gold:
        return BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              VennColors.goldDeep,
              VennColors.gold,
              VennColors.goldSoft,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: VennColors.gold.withOpacity(0.4),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        );

      case VennButtonStyle.secondary:
        return BoxDecoration(
          color: VennColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: VennColors.green.withOpacity(0.5),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: VennColors.green.withOpacity(0.08),
              blurRadius: 12,
            ),
          ],
        );

      case VennButtonStyle.danger:
        return BoxDecoration(
          color: VennColors.danger.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: VennColors.danger.withOpacity(0.5),
            width: 1.5,
          ),
        );

      case VennButtonStyle.ghost:
        return BoxDecoration(borderRadius: BorderRadius.circular(16));
    }
  }

  Color _textColor() {
    switch (widget.style) {
      case VennButtonStyle.secondary:
        return VennColors.green;
      case VennButtonStyle.danger:
        return VennColors.danger;
      case VennButtonStyle.ghost:
        return VennColors.textMuted;
      case VennButtonStyle.gold:
        return VennColors.ink;
      default:
        return VennColors.onAccent;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.loading ? null : _onTapDown,
      onTapUp: widget.loading ? null : _onTapUp,
      onTapCancel: _onTapCancel,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, child) => Transform.scale(
          scale: _controller.value,
          child: child,
        ),
        child: Container(
          width: double.infinity,
          height: widget.height,
          decoration: _decoration(),
          child: Center(
            child: widget.loading
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: _textColor(),
                      strokeWidth: 2,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(widget.icon,
                            color: _textColor(), size: 18),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        widget.label,
                        style: TextStyle(
                          color: _textColor(),
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                        ),
                      ),
                      if (widget.trailing != null) ...[
                        const SizedBox(width: 8),
                        widget.trailing!,
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
