import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_windows/webview_windows.dart';

class NeuralineWebView extends StatefulWidget {
  final void Function(String nodeId)? onNodeClick;
  final void Function(String nodeId, String title, double x, double y)?
  onNodeRightClick;

  const NeuralineWebView({super.key, this.onNodeClick, this.onNodeRightClick});

  @override
  NeuralineWebViewState createState() => NeuralineWebViewState();
}

class NeuralineWebViewState extends State<NeuralineWebView> {
  final WebviewController _controller = WebviewController();
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  Future<void> _loadMainInterface() async {
    if (Platform.isWindows) {
      try {
        String content = await rootBundle.loadString(
          'assets/neuraline/universe.html',
        );
        await _controller.loadStringContent(content);
      } catch (e) {
        debugPrint('Error loading HTML: $e');
      }
    }
  }

  /// Public method to allow Flutter logic to talk to the Chrome Bridge
    Future<void> executeScript(String script) async {
      if (!_isInitialized) return;
      try {
        await _controller.executeScript(script);
      } catch (e) {
        debugPrint('Error executing script: $e');
      }
    }

  Future<void> _initController() async {
    try {
      await _controller.initialize();

      _controller.webMessage.listen((dynamic message) {
        try {
          final data = message is String ? jsonDecode(message) : message;
          final event = data['event'] as String?;

          if (event == 'nodeClick') {
            final nodeId = data['id'] as String?;
            widget.onNodeClick?.call(nodeId ?? '');
          } else if (event == 'nodeRightClick') {
            final nodeId = data['id'] as String? ?? '';
            final title = data['title'] as String? ?? '';
            final x = (data['x'] as num?)?.toDouble() ?? 0;
            final y = (data['y'] as num?)?.toDouble() ?? 0;
            widget.onNodeRightClick?.call(nodeId, title, x, y);
          }
        } catch (e) {
          debugPrint('Error parsing web message: $e');
        }
      });

      await _controller.setBackgroundColor(Colors.black);
      await _loadMainInterface();

      if (!mounted) return;
      setState(() {
        _isInitialized = true;
      });
    } catch (e) {
      debugPrint('WebView initialization failed: $e');
    }
  }

  void search(String query) {
    _controller.executeScript('window.neuraline?.focusNode("$query")');
  }

  void focusNode(String id) {
    _controller.executeScript('window.neuraline?.focusNode("$id")');
  }

  // Select and keep node highlighted
  void selectNode(String nodeId) {
    _controller.executeScript('window.neuraline?.selectNode("$nodeId")');
  }

  // Create new node
  void createNode(Map<String, dynamic> nodeData) {
    final json = jsonEncode(nodeData);
    _controller.executeScript('window.neuraline?.createNode($json)');
  }

  // Clear selection when editor closes
  void clearSelectedNode() {
    _controller.executeScript('window.neuraline?.clearSelectedNode()');
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return Container(
        color: Colors.black,
        child: const Center(
          child: CircularProgressIndicator(color: Colors.white24),
        ),
      );
    }

    return Webview(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
