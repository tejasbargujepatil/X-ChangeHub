import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';

abstract final class Grid8 {
  static const unit = 8.0, inset = 16.0, section = 24.0;
  static const page = EdgeInsets.fromLTRB(inset, inset, inset, section);
  static const gap = SizedBox(height: unit);
}

class AmbientLight extends StatelessWidget {
  const AmbientLight({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.highContrastOf(context)) return child;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(-.8, -.75),
          radius: .95,
          colors: [
            dark ? const Color(0x404b428d) : const Color(0x55c4baff),
            Colors.transparent,
          ],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(1, .24),
            radius: .86,
            colors: [
              dark ? const Color(0x40317777) : const Color(0x5099ead9),
              Colors.transparent,
            ],
          ),
        ),
        child: child,
      ),
    );
  }
}

// Reserve backdrop filtering for the small navigation surface. Scrolling
// cards use translucent ink so that each row doesn't need its own blur pass.
class GlassDock extends StatelessWidget {
  const GlassDock({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final contrast = MediaQuery.highContrastOf(context);
    final surface = Theme.of(context).colorScheme.surface;
    final layer = DecoratedBox(
      decoration: BoxDecoration(
        color: contrast ? surface : null,
        gradient: contrast
            ? null
            : LinearGradient(
                colors: [
                  surface.withValues(alpha: .95),
                  surface.withValues(alpha: .74),
                ],
              ),
        border: Border.all(
          color: contrast
              ? Theme.of(context).colorScheme.outline
              : const Color(0xc0ffffff),
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: child,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1553419f),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: contrast
            ? layer
            : BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: layer,
              ),
      ),
    );
  }
}

class StudioSurface extends StatelessWidget {
  const StudioSurface({super.key, required this.tint, required this.child});
  final Color tint;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final contrast = MediaQuery.highContrastOf(context);
    final radius = BorderRadius.circular(Grid8.section);
    return Material(
      color: contrast ? tint : Colors.transparent,
      clipBehavior: Clip.antiAlias,
      borderRadius: radius,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color: contrast ? Colors.black87 : const Color(0xbfffffff),
          ),
          gradient: contrast
              ? null
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.lerp(tint, Colors.white, .4)!,
                    tint.withValues(alpha: .88),
                    tint,
                  ],
                  stops: const [0, .68, 1],
                ),
        ),
        child: child,
      ),
    );
  }
}

/// A bounded glass surface. The highlight travels when the speaker changes,
/// without running an animation loop between turns.
class CallGlass extends StatelessWidget {
  const CallGlass({
    super.key,
    required this.speaking,
    required this.listening,
    required this.child,
  });
  final bool speaking, listening;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const base = Color(0xff171832);
    final contrast = MediaQuery.highContrastOf(context);
    final radius = BorderRadius.circular(28);
    if (contrast)
      return Material(color: base, borderRadius: radius, child: child);
    final still = MediaQuery.disableAnimationsOf(context);
    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: base)),
          Positioned.fill(
            child: AnimatedAlign(
              duration: Duration(milliseconds: still ? 0 : 650),
              curve: Curves.easeInOutCubic,
              alignment: speaking
                  ? Alignment.topRight
                  : listening
                  ? Alignment.bottomLeft
                  : Alignment.topCenter,
              child: FractionallySizedBox(
                widthFactor: .78,
                heightFactor: 1.5,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      colors: [
                        speaking
                            ? const Color(0x996956db)
                            : const Color(0x8834bbaa),
                        const Color(0x00262754),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: const Color(0x70ffffff)),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0x25ffffff),
                    Color(0x08141332),
                    Color(0x24141139),
                  ],
                ),
              ),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}
