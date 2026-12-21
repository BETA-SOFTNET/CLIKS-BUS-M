import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:falc_module/falc_module.dart';

void main() {
  runApp(
    const ProviderScope(
      child: FalcExampleApp(),
    ),
  );
}

class FalcExampleApp extends StatelessWidget {
  const FalcExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Falc Financial Calculators',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: FalcPage.primary,
        ),
        useMaterial3: true,
      ),
      home: const FalcPage(),
    );
  }
}
