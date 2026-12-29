import 'package:flutter/material.dart';

import 'network/secure_storge.dart';
import 'widgets/ui.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    checkLogin();
  }

  Future<void> checkLogin() async {
    final token = await SecureStorageService.getToken();
    final role = await SecureStorageService.getRole();

    // Long enough to be seen, not a flash
    await Future.delayed(const Duration(seconds: 1));

    if (!mounted) return;

    final loggedIn = token != null && token.isNotEmpty;
    Navigator.pushReplacementNamed(
      context,
      switch (role) {
        'owner' when loggedIn => '/dashboardScreen',
        'member' when loggedIn => '/dashboardContainer',
        _ => '/login',
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppGap.xl),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 400),
              builder: (_, shown, child) => Opacity(opacity: shown, child: child),
              child: const Brand(logo: 112),
            ),
          ),
        ),
      ),
    );
  }
}
