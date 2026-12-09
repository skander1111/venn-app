import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/presentation/auth_gate.dart';

class VennApp extends StatelessWidget {
  const VennApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Venn',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const AuthGate(),
    );
  }
}