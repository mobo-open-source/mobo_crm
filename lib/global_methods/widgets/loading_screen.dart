import 'package:flutter/material.dart';

/// Full-screen loading overlay with animated fade-in effect.
///
/// Features:
///   - Takes over the entire screen with primary color background
///   - An 800ms fade animation is created on mount but not yet applied to the body
///   - Optional `isRoute` flag (currently unused)
///   - Lightweight: no spinners or other widgets (the body is empty)
///
/// Typical use:
///   - Splash-like loading screen during app initialization
///   - Full-screen overlay during long API calls or data sync
///   - Transition screen between routes (when `isRoute: true`)
///
/// Example:
/// ```dart
/// Navigator.push(
///   context,
///   MaterialPageRoute(builder: (_) => LoadingScreen(isRoute: true)),
/// );
/// ```
class LoadingScreen extends StatefulWidget {
  /// Accepted for route-aware behaviour; not read by the current implementation.
  final bool isRoute;
  const LoadingScreen({super.key, this.isRoute = true});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

/// State for [LoadingScreen]: drives the 800ms fade controller.
class _LoadingScreenState extends State<LoadingScreen>
    with SingleTickerProviderStateMixin {
  /// Controller of the 800ms fade animation, started in `initState`.
  late AnimationController _controller;

  /// Tween from 0 to 1 over [_controller]; not applied to the body yet.
  late Animation<double> fadeAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    fadeAnimation = Tween<double>(begin: 0, end: 1).animate(_controller);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).primaryColor,
      body: const SizedBox.shrink(),
    );
  }
}
