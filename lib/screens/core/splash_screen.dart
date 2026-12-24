/// Splash screen that plays the Lottie animation on every app launch.
///
/// Once the animation completes, the app root (app.dart) navigates to the
/// lock screen. This widget is intentionally self-contained and auto-plays
/// the animation so callers only need to place it in the widget tree.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../../theme/fbi_theme.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  /// Duration of the Lottie animation in milliseconds. The animation itself
  /// is short (~2s); we hold the splash a little longer so the brand lands.
  static const _holdMs = 2200;

  @override
  void initState() {
    super.initState();
    _navigateAfterAnimation();
  }

  Future<void> _navigateAfterAnimation() async {
    await Future.delayed(const Duration(milliseconds: _holdMs));
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/lock');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Lottie animation — plays once on every launch.
              SizedBox(
                width: 260,
                height: 260,
                child: Lottie.asset(
                  'assets/lottie/investigator.json',
                  repeat: false,
                  animate: true,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(height: FbiSpacing.spaceLg),
              Text(
                'FIELD-BASED INTELLIGENCE',
                textAlign: TextAlign.center,
                style: FbiText.displayLarge.copyWith(
                  fontSize: 16,
                  letterSpacing: 2,
                  color: FbiColors.textPrimary,
                ),
              ),
              const SizedBox(height: FbiSpacing.spaceSm),
              TacticalBadge(
                text: 'CLASSIFIED',
                color: FbiColors.alertCrimson,
              ),
              const SizedBox(height: FbiSpacing.spaceXs),
              TacticalBadge(
                text: 'AIR-GAPPED',
                color: FbiColors.accentCyan,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
