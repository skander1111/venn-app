import 'package:flutter/material.dart';

import '../theme/venn_colors.dart';
class VennLogoAnimated extends StatefulWidget {
  final double height;
  final bool showText;
  final VoidCallback? onComplete;

  const VennLogoAnimated({
    super.key,
    this.height = 48,
    this.showText = true,
    this.onComplete,
  });

  @override
  State<VennLogoAnimated> createState() => _VennLogoAnimatedState();
}

class _VennLogoAnimatedState extends State<VennLogoAnimated>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _leftSlide;
  late Animation<double> _rightSlide;
  late Animation<double> _bounceY;
  late Animation<double> _textFade;
  late Animation<double> _textSlide;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );

    _leftSlide = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.55, curve: Curves.easeInOut),
    );

    _rightSlide = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.55, curve: Curves.easeInOut),
    );

    _bounceY = TweenSequence([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: -8.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -8.0, end: 3.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 3.0, end: -3.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -3.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 25,
      ),
    ]).animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.5, 0.85),
    ));

    _textFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.65, 1.0, curve: Curves.easeOut),
    );

    _textSlide = Tween(begin: 16.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.65, 1.0, curve: Curves.easeOut),
      ),
    );

    _controller.forward().then((_) {
      widget.onComplete?.call();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final circleSize = widget.height * 0.72;
    final overlap = circleSize * 0.38;
    final startDistance = circleSize * 1.4;

    return SizedBox(
      height: widget.height,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (_, __) {
              final progress = _leftSlide.value;
              final leftOffset = startDistance * (1 - progress);
              final rightOffset = startDistance * (1 - progress);
              final bounce = _bounceY.value;

              return Transform.translate(
                offset: Offset(0, bounce),
                child: SizedBox(
                  width: circleSize * 2 - overlap + leftOffset + rightOffset,
                  height: circleSize,
                  child: Stack(
                    children: [
                      Positioned(
                        left: leftOffset,
                        child: Container(
                          width: circleSize,
                          height: circleSize,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [VennColors.greenDark, VennColors.greenDeep],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: leftOffset + circleSize - overlap,
                        right: rightOffset,
                        child: Container(
                          width: circleSize,
                          height: circleSize,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [VennColors.green, VennColors.green],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          if (widget.showText)
            AnimatedBuilder(
              animation: _controller,
              builder: (_, __) => Opacity(
                opacity: _textFade.value,
                child: Transform.translate(
                  offset: Offset(_textSlide.value, 0),
                  child: Padding(
                    padding: EdgeInsets.only(left: widget.height * 0.18),
                    child: Text(
                      'Venn',
                      style: TextStyle(
                        color: VennColors.textPrimary,
                        fontSize: widget.height * 0.62,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.8,
                        height: 1,
                      ),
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
