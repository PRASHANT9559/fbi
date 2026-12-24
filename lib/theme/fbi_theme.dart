/// FBI Tactical Intelligence Design System (Palantir Defence Tier).
/// Ported 1:1 from the Kotlin `FbiTheme.kt`.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'app_icons.dart';

abstract final class FbiColors {
  // Backgrounds & Surfaces
  static const bgBase = Color(0xFF080A0D);
  static const surfacePrimary = Color(0xFF11141A);
  static const surfaceElevated = Color(0xFF191E26);
  static const surfaceHighlight = Color(0xFF232B36);
  static const border = Color(0xFF232B36);
  static const divider = Color(0xFF1E2530);

  // Tactical Accents
  static const accentCyan = Color(0xFF00E5FF);
  static const accentAmber = Color(0xFFFFB300);
  static const alertCrimson = Color(0xFFFF1744);
  static const successGreen = Color(0xFF00E676);
  static const infoBlue = Color(0xFF29B6F6);

  // Typography Text Colors
  static const textPrimary = Color(0xFFF0F4F8);
  static const textSecondary = Color(0xFF94A3B8);
  static const textMuted = Color(0xFF64748B);
  static const textInverse = Color(0xFF080A0D);
}

abstract final class FbiSpacing {
  static const space2xs = 4.0;
  static const spaceXs = 8.0;
  static const spaceSm = 12.0;
  static const spaceMd = 16.0;
  static const spaceLg = 24.0;
  static const spaceXl = 32.0;
}

abstract final class FbiShapes {
  static const small = BorderRadius.all(Radius.circular(8));
  static const medium = BorderRadius.all(Radius.circular(12));
  static const large = BorderRadius.all(Radius.circular(16));
  static const pill = BorderRadius.all(Radius.circular(24));
  static const circle = BorderRadius.all(Radius.circular(999));
}

abstract final class FbiText {
  static const displayLarge = TextStyle(
    fontFamily: 'monospace',
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.bold,
    color: FbiColors.textPrimary,
  );
  static const displayMedium = TextStyle(
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w600,
    color: FbiColors.textPrimary,
  );
  static const titleLarge = TextStyle(
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.bold,
    color: FbiColors.textPrimary,
  );
  static const titleMedium = TextStyle(
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w600,
    color: FbiColors.textPrimary,
  );
  static const bodyLarge = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.normal,
    color: FbiColors.textPrimary,
  );
  static const bodyMedium = TextStyle(
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.normal,
    color: FbiColors.textSecondary,
  );
  static const bodySmall = TextStyle(
    fontSize: 11,
    height: 16 / 11,
    fontWeight: FontWeight.w300,
    color: FbiColors.textMuted,
  );
  static const labelLarge = TextStyle(
    fontFamily: 'monospace',
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    color: FbiColors.textPrimary,
  );
  static const labelSmall = TextStyle(
    fontFamily: 'monospace',
    fontSize: 10,
    height: 14 / 10,
    fontWeight: FontWeight.bold,
    color: FbiColors.textSecondary,
  );
}

class FbiTheme extends StatelessWidget {
  const FbiTheme({super.key, this.darkTheme = true, required this.child});

  final bool darkTheme;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = darkTheme ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);
    final scheme = darkTheme
        ? const ColorScheme.dark(
            background: FbiColors.bgBase,
            surface: FbiColors.surfacePrimary,
            primary: FbiColors.accentCyan,
            onPrimary: FbiColors.textInverse,
            secondary: FbiColors.infoBlue,
            error: FbiColors.alertCrimson,
            onBackground: FbiColors.textPrimary,
            onSurface: FbiColors.textPrimary,
            outline: FbiColors.surfaceHighlight,
          )
        : const ColorScheme.light(
            background: Color(0xFFF8FAFC),
            surface: Color(0xFFFFFFFF),
            primary: Color(0xFF007A8C),
            onPrimary: Colors.white,
            error: Color(0xFFD32F2F),
            onBackground: Color(0xFF0F172A),
            onSurface: Color(0xFF0F172A),
            outline: Color(0xFFCBD5E1),
          );

    return Theme(
      data: base.copyWith(
        colorScheme: scheme,
        scaffoldBackgroundColor: darkTheme ? FbiColors.bgBase : const Color(0xFFF8FAFC),
        textTheme: const TextTheme(
          displayLarge: FbiText.displayLarge,
          displayMedium: FbiText.displayMedium,
          titleLarge: FbiText.titleLarge,
          titleMedium: FbiText.titleMedium,
          bodyLarge: FbiText.bodyLarge,
          bodyMedium: FbiText.bodyMedium,
          bodySmall: FbiText.bodySmall,
          labelLarge: FbiText.labelLarge,
          labelSmall: FbiText.labelSmall,
        ),
      ),
      child: child,
    );
  }
}

// ---------------------------------------------------------------------------
// Reusable tactical components
// ---------------------------------------------------------------------------

class TacticalBadge extends StatelessWidget {
  const TacticalBadge({
    super.key,
    required this.text,
    this.color = FbiColors.accentCyan,
    this.icon,
    this.shape = FbiShapes.small,
  });

  final String text;
  final Color color;
  final IconData? icon;
  final BorderRadius shape;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: shape,
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text.toUpperCase(),
            style: FbiText.labelSmall.copyWith(color: color, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class TacticalCard extends StatelessWidget {
  const TacticalCard({
    super.key,
    this.onClick,
    this.backgroundColor = FbiColors.surfacePrimary,
    this.borderColor = FbiColors.surfaceHighlight,
    this.shape = FbiShapes.medium,
    this.padding,
    required this.child,
  });

  final VoidCallback? onClick;
  final Color backgroundColor;
  final Color borderColor;
  final BorderRadius shape;
  final EdgeInsetsGeometry? padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: shape,
        border: Border.all(color: borderColor),
      ),
      child: child,
    );
    if (onClick == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onClick,
        borderRadius: shape,
        child: content,
      ),
    );
  }
}

class TacticalButton extends StatelessWidget {
  const TacticalButton({
    super.key,
    required this.text,
    required this.onClick,
    this.icon,
    this.isPrimary = true,
    this.isDanger = false,
    this.enabled = true,
    this.expand = false,
  });

  final String text;
  final VoidCallback onClick;
  final IconData? icon;
  final bool isPrimary;
  final bool isDanger;
  final bool enabled;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final background = !enabled
        ? FbiColors.surfaceHighlight
        : isDanger
            ? FbiColors.alertCrimson
            : isPrimary
                ? FbiColors.accentCyan
                : FbiColors.surfaceElevated;
    final contentColor = !enabled
        ? FbiColors.textMuted
        : isDanger
            ? Colors.white
            : isPrimary
                ? FbiColors.textInverse
                : FbiColors.textPrimary;

    final button = Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: FbiShapes.medium,
        side: !isPrimary && !isDanger
            ? const BorderSide(color: FbiColors.surfaceHighlight)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: enabled ? onClick : null,
        borderRadius: FbiShapes.medium,
        child: Container(
          constraints: const BoxConstraints(minWidth: 88, minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: contentColor),
                const SizedBox(width: 8),
              ],
              Text(
                text,
                style: FbiText.titleMedium.copyWith(
                  color: contentColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class TacticalIconButton extends StatelessWidget {
  const TacticalIconButton({
    super.key,
    required this.icon,
    required this.contentDescription,
    required this.onClick,
    this.tint = FbiColors.textPrimary,
    this.backgroundColor = Colors.transparent,
    this.size = 48,
  });

  final IconData icon;
  final String contentDescription;
  final VoidCallback onClick;
  final Color tint;
  final Color backgroundColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onClick,
      tooltip: contentDescription,
      style: IconButton.styleFrom(
        backgroundColor: backgroundColor,
        minimumSize: Size(size, size),
        shape: const CircleBorder(),
      ),
      icon: Icon(icon, color: tint, size: 20),
    );
  }
}

class TacticalChip extends StatelessWidget {
  const TacticalChip({
    super.key,
    required this.text,
    this.isSelected = false,
    required this.onClick,
    this.icon,
  });

  final String text;
  final bool isSelected;
  final VoidCallback onClick;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final background = isSelected ? FbiColors.accentCyan : FbiColors.surfaceElevated;
    final textColor = isSelected ? FbiColors.textInverse : FbiColors.textSecondary;
    final borderColor = isSelected ? FbiColors.accentCyan : FbiColors.surfaceHighlight;
    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: FbiShapes.small,
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        onTap: onClick,
        borderRadius: FbiShapes.small,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: textColor),
                const SizedBox(width: 6),
              ],
              Text(
                text,
                style: FbiText.labelLarge.copyWith(
                  color: textColor,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TacticalHeader extends StatelessWidget {
  const TacticalHeader({
    super.key,
    required this.title,
    this.onBack,
    this.subtitle,
    this.actions,
  });

  final String title;
  final VoidCallback? onBack;
  final String? subtitle;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: FbiColors.bgBase,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          if (onBack != null) ...[
            TacticalIconButton(
              icon: Icons.arrow_back,
              contentDescription: 'Navigate back',
              onClick: onBack!,
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: FbiText.titleLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          if (actions != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < actions!.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  actions![i],
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class TacticalCollisionAlert extends StatelessWidget {
  const TacticalCollisionAlert({
    super.key,
    required this.title,
    required this.message,
    this.badgeText = 'CRITICAL ALERT',
    this.isCrimson = true,
  });

  final String title;
  final String message;
  final String badgeText;
  final bool isCrimson;

  @override
  Widget build(BuildContext context) {
    final alertColor = isCrimson ? FbiColors.alertCrimson : FbiColors.accentAmber;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: alertColor.withValues(alpha: 0.12),
        borderRadius: FbiShapes.medium,
        border: Border.all(color: alertColor, width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: alertColor, shape: BoxShape.circle),
            child: const Icon(Icons.warning_amber_rounded, size: 20, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    TacticalBadge(text: badgeText, color: alertColor),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        title,
                        style: FbiText.titleMedium.copyWith(fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: FbiText.bodyMedium.copyWith(color: FbiColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TacticalShimmerLoading extends StatefulWidget {
  const TacticalShimmerLoading({super.key, this.height = 72});

  final double height;

  @override
  State<TacticalShimmerLoading> createState() => _TacticalShimmerLoadingState();
}

class _TacticalShimmerLoadingState extends State<TacticalShimmerLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final alpha = 0.25 + (_controller.value * 0.5);
        return Container(
          width: double.infinity,
          height: widget.height,
          decoration: BoxDecoration(
            color: FbiColors.surfaceElevated.withValues(alpha: alpha),
            borderRadius: FbiShapes.medium,
            border: Border.all(color: FbiColors.surfaceHighlight.withValues(alpha: alpha)),
          ),
        );
      },
    );
  }
}

/// Gender-coloured avatar used by the dossier, relationship list and graph.
class TacticalAvatar extends StatefulWidget {
  const TacticalAvatar({
    super.key,
    this.gender,
    this.size = 44,
    this.animated = false,
  });

  final String? gender;
  final double size;
  final bool animated;

  @override
  State<TacticalAvatar> createState() => _TacticalAvatarState();
}

class _TacticalAvatarState extends State<TacticalAvatar> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animated) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant TacticalAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animated && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.animated && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final asset = avatarAssetForGender(widget.gender);
    final borderColor = asset == AppIcons.avatarFemale
        ? FbiColors.accentCyan
        : asset == AppIcons.avatarMale
            ? FbiColors.infoBlue
            : FbiColors.textMuted;

    final avatar = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: FbiColors.surfaceElevated,
        border: Border.all(color: borderColor, width: 2),
      ),
      child: ClipOval(
        child: Padding(
          padding: EdgeInsets.all(widget.size * 0.08),
          child: SvgIcon(name: asset, size: widget.size),
        ),
      ),
    );

    if (!widget.animated) return avatar;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final scale = 0.92 + (_controller.value * 0.16);
        return Transform.scale(scale: scale, child: child);
      },
      child: avatar,
    );
  }
}

/// Animated loading indicator: rotating loader + pulsing avatar + shimmer rows.
class TacticalLoadingIndicator extends StatefulWidget {
  const TacticalLoadingIndicator({super.key, this.label = 'LOADING', this.gender});

  final String label;
  final String? gender;

  @override
  State<TacticalLoadingIndicator> createState() => _TacticalLoadingIndicatorState();
}

class _TacticalLoadingIndicatorState extends State<TacticalLoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 72,
          height: 72,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  return Transform.rotate(
                    angle: _controller.value * 2 * math.pi,
                    child: child,
                  );
                },
                child: SvgIcon(name: AppIcons.loaderCircle, size: 64),
              ),
              TacticalAvatar(gender: widget.gender, size: 40, animated: true),
            ],
          ),
        ),
        const SizedBox(height: FbiSpacing.spaceSm),
        Text(widget.label, style: FbiText.labelLarge.copyWith(color: FbiColors.accentCyan)),
        const SizedBox(height: FbiSpacing.spaceSm),
        const TacticalShimmerLoading(height: 10),
        const SizedBox(height: FbiSpacing.spaceXs),
        const TacticalShimmerLoading(height: 10),
      ],
    );
  }
}

/// Offline SVG renderer — assets ship inside the app, no network required.
class SvgIcon extends StatelessWidget {
  const SvgIcon({
    super.key,
    required this.name,
    this.contentDescription,
    this.size,
    this.color,
  });

  final String name;
  final String? contentDescription;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/svg/$name',
      width: size,
      height: size,
      fit: BoxFit.contain,
      colorFilter: color == null ? null : ColorFilter.mode(color!, BlendMode.srcIn),
      semanticsLabel: contentDescription,
    );
  }
}

/// Gender-based avatar asset — F/M/O from indian_user_master.gender.
String avatarAssetForGender(String? gender) {
  final value = (gender ?? '').trim();
  final lower = value.toLowerCase();
  if (lower == 'f' ||
      lower == 'female' ||
      lower.contains('woman') ||
      lower.contains('girl') ||
      value.contains('महिला')) {
    return AppIcons.avatarFemale;
  }
  if (lower == 'm' ||
      lower == 'male' ||
      lower.contains('man') ||
      lower.contains('boy') ||
      value.contains('पुरुष')) {
    return AppIcons.avatarMale;
  }
  return AppIcons.avatarUnknown;
}

/// Required on every module that is NOT connected to a real data source.
class DemoDataBanner extends StatelessWidget {
  const DemoDataBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: const Color(0xFF5A2E00),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Color(0xFFFFB300), size: 18),
          SizedBox(width: 8),
          Text(
            'DEMO DATA — NOT REAL INTELLIGENCE',
            style: TextStyle(
              color: Color(0xFFFFE0B2),
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}
