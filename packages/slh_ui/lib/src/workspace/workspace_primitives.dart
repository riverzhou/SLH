import 'package:material_ui/material_ui.dart';

import '../theme/slh_theme.dart';

/// Small uppercase overline used as an editorial wayfinding label.
///
/// It is decorative in weight but always paired with a Chinese primary label
/// when it carries meaning.
class SlhOverline extends StatelessWidget {
  const SlhOverline(this.text, {super.key, this.color, this.fontSize = 10});

  final String text;
  final Color? color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Text(
      text.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: color ?? colors.accent,
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.7,
        height: 1.1,
      ),
    );
  }
}

/// Non-interactive status label shared by the three panes.
class SlhBadge extends StatelessWidget {
  const SlhBadge({
    super.key,
    required this.label,
    this.dotColor,
    this.onDark = false,
    this.compact = false,
  });

  final String label;
  final Color? dotColor;
  final bool onDark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final background = onDark ? colors.badgeOnDarkFill : colors.canvas;
    final border = onDark ? colors.badgeOnDarkBorder : colors.line;
    final textColor = onDark ? colors.onBudget : colors.inkMuted;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              color: textColor,
              fontSize: compact ? 10 : 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

const _brandGradientStart = Color(0xFFFFE7D8);
const _brandGradientMid = Color(0xFFF2BCA4);
const _brandGradientEnd = Color(0xFFE3A28F);
const _brandInk = Color(0xFF3D2E67);

/// The only brand glyph: a luminous rounded square with an orbit and an S.
///
/// The peach gradient and deep-iris S are shared by both appearances so the
/// brand remains a warm anchor on either a light or a midnight rail.
class SlhBrandMark extends StatelessWidget {
  const SlhBrandMark({super.key, this.size = 46});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.3),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_brandGradientStart, _brandGradientMid, _brandGradientEnd],
            stops: [0, 0.52, 1],
          ),
          boxShadow: [
            BoxShadow(
              color: colors.accentBright.withValues(
                alpha: colors.isDark ? 0.16 : 0.28,
              ),
              blurRadius: size * 0.62,
              offset: Offset(0, size * 0.18),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              top: size * 0.13,
              right: size * 0.13,
              child: Container(
                width: size * 0.23,
                height: size * 0.23,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _brandInk.withValues(alpha: 0.24),
                    width: 1.1,
                  ),
                ),
              ),
            ),
            Text(
              'S',
              style: TextStyle(
                color: _brandInk,
                fontSize: size * 0.49,
                fontWeight: FontWeight.w900,
                height: 1,
                letterSpacing: -1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A static radial light used to give a surface gentle depth.
class SlhRadialGlow extends StatelessWidget {
  const SlhRadialGlow({super.key, required this.size, required this.colors});

  final double size;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: colors),
          ),
        ),
      ),
    );
  }
}
