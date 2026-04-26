import 'package:flutter/material.dart';
import 'package:hux/hux.dart';
import 'package:neuraline/logic/neuraline.dart';
import 'package:neuraline/theming/colors.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:neuraline/markdown/markdown_text.dart';
import 'package:sdga_icons/sdga_icons.dart';

class NeuralineChatPage extends StatefulWidget {
  final List<NeuralineChatMessage> messages;
  final String workflowOverride;
  final bool showWorkflowOverride;
  final String coreBehavior;
  final bool isCoreReady;
  final bool isCoreDownloading;
  final double coreDownloadProgress;
  final String coreStatusMessage;
  final bool isGenerating;
  final VoidCallback onClose;
  final VoidCallback onRetryCoreDownload;
  final ValueChanged<String> onSend;
  final ValueChanged<String> onWorkflowOverrideChanged;
  final ValueChanged<bool> onWorkflowOverrideVisibilityChanged;

  const NeuralineChatPage({
    super.key,
    required this.messages,
    required this.workflowOverride,
    required this.showWorkflowOverride,
    required this.coreBehavior,
    required this.isCoreReady,
    required this.isCoreDownloading,
    required this.coreDownloadProgress,
    required this.coreStatusMessage,
    required this.isGenerating,
    required this.onClose,
    required this.onRetryCoreDownload,
    required this.onSend,
    required this.onWorkflowOverrideChanged,
    required this.onWorkflowOverrideVisibilityChanged,
  });

  @override
  State<NeuralineChatPage> createState() => _NeuralineChatPageState();
}

class _NeuralineChatPageState extends State<NeuralineChatPage> {
  late final TextEditingController _messageController;
  late final TextEditingController _workflowController;
  final ScrollController _messagesScrollController = ScrollController();

  bool _looksMarkdown(String s) {
    if (s == null) return false;
    final t = s;
    return t.contains(RegExp(r'(#{1,6}\s)')) || t.contains('**') || t.contains('__') || t.contains('`') || t.contains('```') || RegExp(r'^\s*[-\*]\s+', multiLine: true).hasMatch(t);
  }

  bool _isMarkdown(String s) {
    final t = s.trim();
    if (t.isEmpty) return false;
    // Simple heuristics for Markdown content
    return t.contains(RegExp(r'(#{1,6}\s)')) || t.contains('**') || t.contains('_') || t.contains('`') || t.contains('```') || t.contains('\n- ');
  }

  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController();
    _workflowController = TextEditingController(text: widget.workflowOverride);
  }

  @override
  void didUpdateWidget(covariant NeuralineChatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_workflowController.text != widget.workflowOverride) {
      _workflowController.text = widget.workflowOverride;
      _workflowController.selection = TextSelection.fromPosition(
        TextPosition(offset: _workflowController.text.length),
      );
    }

    final lastChanged = widget.messages.isNotEmpty && oldWidget.messages.isNotEmpty &&
        (widget.messages.last.text != oldWidget.messages.last.text);
    if (widget.messages.length != oldWidget.messages.length || lastChanged) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_messagesScrollController.hasClients) {
          _messagesScrollController.animateTo(
            _messagesScrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _workflowController.dispose();
    _messagesScrollController.dispose();
    super.dispose();
  }

  void _submitMessage() {
    if (widget.isGenerating) return;
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    widget.onSend(text);
    _messageController.clear();
  }

  Color _messageColor(String role) {
    switch (role) {
      case 'assistant':
        return NeuralineColors.foreground;
      case 'user':
        return NeuralineColors.foreground.withValues(alpha: .6);
      default:
        return NeuralineColors.foreground;
    }
  }

  bool get _showCoreStatus =>
      widget.isCoreDownloading ||
      !widget.isCoreReady ||
      widget.coreStatusMessage.toLowerCase().contains('failed') ||
      widget.coreStatusMessage.toLowerCase().contains('error');

  Color get _coreStatusColor {
    final message = widget.coreStatusMessage.toLowerCase();
    if (widget.isCoreReady) return const Color(0xFF4ADE80);
    if (widget.isCoreDownloading) return const Color(0xFF5B8EFF);
    if (message.contains('failed') || message.contains('error')) {
      return const Color(0xFFFF7A7A);
    }
    return const Color(0xFFFFD166);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: NeuralineColors.editorBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: NeuralineColors.editorBackground,
              border: Border(
                bottom: BorderSide(
                  color: NeuralineColors.border,
                  width: 0.3,
                ),
              ),
            ),
            child: Row(
              children: [
                const Spacer(),
                HuxButton(
                  variant: .ghost,
                  onPressed: () => widget.onWorkflowOverrideVisibilityChanged(
                    !widget.showWorkflowOverride,
                  ),
                  child: Container(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.yellow,
                    ),
                    height: 10,
                    width: 10,
                  ),
                ),
                HuxButton(
                  variant: .ghost,
                  onPressed: widget.onClose,
                  child: Container(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.redAccent,
                    ),
                    height: 10,
                    width: 10,
                  ),
                ),
              ],
            ),
          ),
          if (_showCoreStatus)
            Container(
              margin: const EdgeInsets.fromLTRB(18, 14, 18, 0),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: const Color(0xFF0D131D),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _coreStatusColor.withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: _coreStatusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          widget.isCoreDownloading
                              ? 'Downloading Neuraline Core'
                              : widget.isCoreReady
                                  ? 'Neuraline Core Ready'
                                  : 'Neuraline Core Setup',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      if (!widget.isCoreReady && !widget.isCoreDownloading)
                        HuxButton(
                          variant: .ghost,
                          onPressed: widget.onRetryCoreDownload,
                          child: const Text('Retry'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.coreStatusMessage,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white70,
                      height: 1.4,
                    ),
                  ),
                  if (widget.isCoreDownloading) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 7,
                        value: widget.coreDownloadProgress > 0
                            ? widget.coreDownloadProgress
                                .clamp(0.0, 1.0)
                                .toDouble()
                            : null,
                        backgroundColor: Colors.white10,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFF5B8EFF),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.coreDownloadProgress > 0
                          ? '${(widget.coreDownloadProgress * 100).toStringAsFixed(0)}%'
                          : 'Preparing download...',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.white54,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          if (widget.showWorkflowOverride)
            Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
              decoration: BoxDecoration(
                color: const Color(0x88101922),
                border: Border(
                  bottom: BorderSide(
                    color: NeuralineColors.border,
                    width: 0.3,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Workflow Override',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Shape how the core responds or performs tasks for this workspace.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white60,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _workflowController,
                    minLines: 3,
                    maxLines: 5,
                    onChanged: widget.onWorkflowOverrideChanged,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.white,
                    ),
                    decoration: InputDecoration(
                      hintText:
                          'Example: Prefer concise answers, cite note ids, and suggest next actions.',
                      hintStyle: const TextStyle(color: Colors.white30),
                      filled: true,
                      fillColor: const Color(0xFF0D131D),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                          color: NeuralineColors.border,
                          width: 0.6,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                          color: NeuralineColors.border,
                          width: 0.6,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: Color(0xFF5B8EFF),
                          width: 0.8,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: ListView.builder(
              controller: _messagesScrollController,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
              itemCount: widget.messages.length,
              itemBuilder: (context, index) {
                final message = widget.messages[index];
                final isUser = message.role == 'user';
                return Align(
                  alignment:
                      isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isUser ? 'You' : 'Neuraline',
                          style: TextStyle(
                            fontSize: 12,
                            color: _messageColor(message.role),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        // Markdown render block (no badge)
                        (() {
                          final bool isMd = _looksMarkdown(message.text);
                          return isMd
                              ? MarkdownText(data: message.text)
                              : Text(
                                  message.text,
                                  style: const TextStyle(fontSize: 16, height: 1.45),
                                );
                        }()),
                        // Copy button for assistant messages
                          if (message.role != 'user') ...[
                            Align(
                              alignment: Alignment.topLeft,
                              child: HuxButton(
                                variant: .ghost,
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: message.text));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Copied response')),
                                  );
                                },
                                child: Text('Copy', style: TextStyle(color: Colors.white, fontSize: 12),),
                              ),
                          )
                          ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            decoration: BoxDecoration(
              color: NeuralineColors.editorBackground,
              border: Border(
                top: BorderSide(
                  color: NeuralineColors.border,
                  width: 0.3,
                ),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    enabled: !widget.isGenerating,
                    minLines: 1,
                    maxLines: 5,
                    onSubmitted: (_) => _submitMessage(),
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.white,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Whisper to Neuraline...',
                      hintStyle: const TextStyle(color: Colors.white30),
                      contentPadding: const EdgeInsets.fromLTRB(
                        14,
                        14,
                        14,
                        14,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: HuxButton(
                    variant: .primary,
                    size: .small,
                    onPressed: widget.isGenerating ? null : _submitMessage,
                    child: widget.isGenerating
                        ? const Icon(Icons.stop_circle_outlined, size: 18)
                        : const Text('Send'),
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
