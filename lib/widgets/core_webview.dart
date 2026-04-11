import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_windows/webview_windows.dart';

class CoreWebView extends StatefulWidget {
  final void Function(String nodeId)? onNodeClick;
  final void Function(String nodeId, String title, double x, double y)?
  onNodeRightClick;

  const CoreWebView({super.key, this.onNodeClick, this.onNodeRightClick});

  @override
  CoreWebViewState createState() => CoreWebViewState();
}

class CoreWebViewState extends State<CoreWebView> {
  // Use WebviewController from webview_windows
  final WebviewController _controller = WebviewController();
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  Future<void> _loadMainInterface() async {
    if (Platform.isWindows) {
      String content = await rootBundle.loadString(
        'assets/neuraline/universe.html',
      );
      await _controller.loadStringContent(content);
    } else {
      //await _controller.loadFlutterAsset('assets/index.html');
    }
  }

  Future<void> _initController() async {
    try {
      // 1. Initialize the controller
      await _controller.initialize();

      // 2. Set up the JavaScript Message Handler
      // In webview_windows, messages are received via a stream
      debugPrint('Setting up webMessage listener...');
      _controller.webMessage.listen((dynamic message) {
        debugPrint('FlutterBridge received: $message');
        try {
          // The message is usually already a Map if sent correctly from JS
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

      // 3. Configure appearance and Load URL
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

  // Use executeScript instead of runJavaScript
  void search(String query) {
    _controller.executeScript('window.neuraline?.focusNode("$query")');
  }

  void focusNode(String id) {
    _controller.executeScript('window.neuraline?.focusNode("$id")');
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

    // Use the Webview widget from the windows package
    return Webview(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
