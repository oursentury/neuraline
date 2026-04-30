import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_windows/webview_windows.dart';

class NeuralineWebView extends StatefulWidget {
  final List<Map<String, dynamic>> initialNodes;
  final void Function(int nodeId)? onNodeClick;
  final void Function(int nodeId, String title, double x, double y)?
      onNodeRightClick;

  const NeuralineWebView({
    super.key,
    required this.initialNodes,
    this.onNodeClick,
    this.onNodeRightClick,
  });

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

  Future<String> _buildHtml() async {
    String html = await rootBundle.loadString(
      'assets/neuraline/universe.html',
    );
    final json = jsonEncode(widget.initialNodes);
    return html.replaceFirst('__INITIAL_NODES__', json);
  }

  Future<void> _loadMainInterface() async {
    if (Platform.isWindows) {
      try {
        final html = await _buildHtml();
        await _controller.loadStringContent(html);
      } catch (e) {
        debugPrint('Error loading HTML: $e');
      }
    }
  }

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
            final nodeId = data['id'] as int?;
            widget.onNodeClick?.call(nodeId ?? 0);
          } else if (event == 'nodeRightClick') {
            final nodeId = data['id'] as int? ?? 0;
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

  void selectNode(int nodeId) {
    _controller.executeScript('window.neuraline?.selectNode("$nodeId")');
  }

  void createNode(Map<String, dynamic> nodeData) {
    final json = jsonEncode(nodeData);
    _controller.executeScript('window.neuraline?.spawnNode($json)');
  }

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