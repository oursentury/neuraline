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
  List<String> _pendingScripts = [];

  @override
  void initState() {
    super.initState();
    _initController();
  }

  Future<String> _buildHtml() async {
    final html = await rootBundle.loadString('assets/neuraline/universe.html');
    final initialNodesJson = jsonEncode(widget.initialNodes)
        .replaceAll('</', '<\\/')
        .replaceAll('\u2028', '\\u2028')
        .replaceAll('\u2029', '\\u2029');
    return html.replaceFirst('__INITIAL_NODES__', initialNodesJson);
  }

  Future<void> _loadMainInterface() async {
    if (Platform.isWindows) {
      try {
        final content = await _buildHtml();
        await _controller.loadStringContent(content);
      } catch (e) {
        debugPrint('Error loading HTML: $e');
      }
    }
  }

  /// Public method to allow Flutter logic to talk to the Chrome Bridge
  Future<void> executeScript(String script) async {
    if (!_isInitialized) {
      _pendingScripts.add(script);
      debugPrint('executeScript queued until webview is ready');
      return;
    }

    try {
      await _controller.executeScript(script);
      debugPrint('executeScript: sent to webview');
    } catch (e) {
      debugPrint('executeScript error: $e');
    }
  }

  int? _parseNodeId(dynamic rawId) {
    if (rawId is int) return rawId;
    if (rawId is num) return rawId.toInt();
    if (rawId is String) return int.tryParse(rawId);
    return null;
  }

  Future<void> _initController() async {
    try {
      await _controller.initialize();

      _controller.webMessage.listen((dynamic message) {
        debugPrint('WEBVIEW MESSAGE: $message (type: ${message.runtimeType})');
        try {
          final data = message is String ? jsonDecode(message) : message;
          final event = data['event'] as String?;

          if (event == 'nodeClick') {
            final nodeId = _parseNodeId(data['id']);
            widget.onNodeClick?.call(nodeId ?? 0);
          } else if (event == 'nodeRightClick') {
            final nodeId = _parseNodeId(data['id']) ?? 0;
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

      // Flush any pending scripts
      for (final script in _pendingScripts) {
        try {
          await _controller.executeScript(script);
        } catch (e) {
          debugPrint('Error executing pending script: $e');
        }
      }
      _pendingScripts.clear();
    } catch (e) {
      debugPrint('WebView initialization failed: $e');
    }
  }

  void search(String query) {
    executeScript('window.neuraline?.focusNode("$query")');
  }

  void focusNode(String id) {
    executeScript('window.neuraline?.focusNode("$id")');
  }

  // Select and keep node highlighted
  void selectNode(int nodeId) {
    executeScript('window.neuraline?.selectNode("$nodeId")');
  }

  void spawnNode(Map<String, dynamic> nodeData) {
    final json = jsonEncode(nodeData);
    executeScript('window.neuraline?.spawnNode($json)');
  }

  void updateNode(Map<String, dynamic> nodeData) {
    final json = jsonEncode(nodeData);
    executeScript('window.neuraline?.updateNode($json)');
  }

  void removeNode(int nodeId) {
    executeScript('window.neuraline?.removeNode("$nodeId")');
  }

  // Clear selection when editor closes
  void clearSelectedNode() {
    executeScript('window.neuraline?.clearSelectedNode()');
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
