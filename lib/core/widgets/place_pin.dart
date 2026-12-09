import 'package:flutter/material.dart';
import '../theme/venn_colors.dart';
import '../services/places_service.dart';

class PlacePin extends StatefulWidget {
  final String emoji;
  final PlaceEnergy energy;
  final int storyCount;
  final int groupCount;
  final bool isLiveGroup;
  final VoidCallback onTap;

  const PlacePin({
    super.key,
    required this.emoji,
    required this.energy,
    required this.storyCount,
    required this.groupCount,
    required this.isLiveGroup,
    required this.onTap,
  });

  @override
  State<PlacePin> createState() => _PlacePinState();
}

class _PlacePinState extends State<PlacePin>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _pulse;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: widget.energy == PlaceEnergy.wild
            ? 800
            : widget.energy == PlaceEnergy.busy
                ? 1200
                : 2000,
      ),
    )..repeat(reverse: true);

    _pulse = Tween(begin: 0.7, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeInOut,
      ),
    );

    _scale = Tween(begin: 0.96, end: 1.04).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeInOut,
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final energy = widget.energy;
    final isDead = energy == PlaceEnergy.dead;
    final color = energy.color;

    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, __) {
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // Outer glow ring — animated
              if (!isDead)
                Container(
                  width: 64 + (energy.glowRadius * 0.8),
                  height: 64 + (energy.glowRadius * 0.8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        color.withOpacity(0.2 * _pulse.value),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),

              // Pulsing ring for busy/wild
              if (energy == PlaceEnergy.busy ||
                  energy == PlaceEnergy.wild)
                Container(
                  width: 52 + (8 * _pulse.value),
                  height: 52 + (8 * _pulse.value),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: color.withOpacity(0.4 * _pulse.value),
                      width: 1.5,
                    ),
                  ),
                ),

              // Main pin
              Transform.scale(
                scale: isDead ? 1.0 : _scale.value,
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDead
                        ? VennColors.surface
                        : color.withOpacity(0.15),
                    border: Border.all(
                      color: isDead
                          ? VennColors.border
                          : color.withOpacity(0.7),
                      width: isDead ? 1 : 2,
                    ),
                    boxShadow: isDead
                        ? null
                        : [
                            BoxShadow(
                              color: color.withOpacity(
                                  0.3 * _pulse.value),
                              blurRadius: energy.glowRadius,
                              spreadRadius: 1,
                            ),
                          ],
                  ),
                  child: Center(
                    child: Text(
                      widget.emoji,
                      style: TextStyle(
                        fontSize: isDead ? 18 : 22,
                      ),
                    ),
                  ),
                ),
              ),

              // LIVE badge
              if (widget.isLiveGroup)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: VennColors.orange,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: VennColors.surface,
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: VennColors.textPrimary
                                .withOpacity(_pulse.value),
                          ),
                        ),
                        const SizedBox(width: 3),
                        const Text(
                          'LIVE',
                          style: TextStyle(
                            color: VennColors.textPrimary,
                            fontSize: 7,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Story + group count badge
              if (!isDead &&
                  (widget.storyCount > 0 || widget.groupCount > 0))
                Positioned(
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: VennColors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: color.withOpacity(0.5),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.storyCount > 0) ...[
                          Text(
                            '${widget.storyCount}',
                            style: TextStyle(
                              color: color,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.auto_stories_rounded,
                            color: color,
                            size: 8,
                          ),
                        ],
                        if (widget.storyCount > 0 &&
                            widget.groupCount > 0)
                          const SizedBox(width: 4),
                        if (widget.groupCount > 0) ...[
                          Text(
                            '${widget.groupCount}',
                            style: TextStyle(
                              color: color,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.people_rounded,
                            color: color,
                            size: 8,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
