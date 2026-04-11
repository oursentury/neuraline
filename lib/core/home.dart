import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:neuraline/widgets/titlebar.dart';
import 'package:neuraline/widgets/core_webview.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final GlobalKey<CoreWebViewState> _sphereKey = GlobalKey();
  String? _selectedNodeId;
  bool _showEditor = false;

  void _onNodeClick(String nodeId) {
    setState(() {
      _selectedNodeId = nodeId;
      _showEditor = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    // FIX: Use Scaffold as root, not Expanded
    return Scaffold(
      backgroundColor: Colors.black, // Match your Three.js background
      body: Row(
        children: [
          // If you want the editor on the left (the 700px container)
          if (_showEditor)
            Container(
              decoration: BoxDecoration(
                color: Colors.black,
              ),
              width: 700,
              height: double.infinity,
              child: Text("Editor for Node: $_selectedNodeId"),
              // Place your SuperEditor widget here
            ),

          // The Sphere/WebView Area
          Expanded(
            child: Column(
              children: [
                const TitleBar(),
                // FIX: CoreWebView must be Expanded to fill the remaining Column space
                Expanded(
                  child: CoreWebView(
                    key: _sphereKey,
                    onNodeClick: _onNodeClick,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
