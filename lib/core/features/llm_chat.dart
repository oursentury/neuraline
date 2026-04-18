import 'package:flutter/material.dart';
import 'package:hux/hux.dart';
import 'package:neuraline/logic/neuraline.dart';
import 'package:neuraline/theming/colors.dart';

class NeuralineChatPage extends StatefulWidget {
  final List<NeuralineChatMessage> messages;
  final String workflowOverride;
  final bool showWorkflowOverride;
  final String coreBehavior;
  final VoidCallback onClose;
  final ValueChanged<String> onSend;
  final ValueChanged<String> onWorkflowOverrideChanged;
  final ValueChanged<bool> onWorkflowOverrideVisibilityChanged;

  const NeuralineChatPage({
    super.key,
    required this.messages,
    required this.workflowOverride,
    required this.showWorkflowOverride,
    required this.coreBehavior,
    required this.onClose,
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

    if (widget.messages.length != oldWidget.messages.length) {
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
                    constraints: const BoxConstraints(maxWidth: 700),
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
                        Text(
                          message.text,
                          style: TextStyle(
                            fontSize: 16,
                            color: _messageColor(message.role),
                            height: 1.45,
                          ),
                        ),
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
                  onPressed: _submitMessage,
                    child: const Text('Send'),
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
