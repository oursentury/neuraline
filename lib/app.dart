import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:neuraline/core/home.dart';

class NeuralineApp extends ConsumerWidget {
  const NeuralineApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      //theme: neuralineTheme,
      home: const HomePage(),
    );
  }
}
