import 'package:flutter/material.dart';
import 'package:hux/hux.dart';
import 'package:neuraline/core/home.dart';

class NeuralineApp extends StatelessWidget {
  const NeuralineApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

      theme: HuxTheme.lightTheme,
      darkTheme: HuxTheme.darkTheme,
      home: HomePage(),
    );
  }
}
