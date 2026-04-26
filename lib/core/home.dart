import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hux/hux.dart';
import 'package:neuraline/core/features/editor.dart';
import 'package:neuraline/core/features/llm_chat.dart';
import 'package:neuraline/core/models/note.dart';
import 'package:neuraline/core/models/objectbox/repositories/note_repository.dart';
import 'package:neuraline/logic/neuraline.dart';
import 'package:neuraline/logic/notelist.dart';
import 'package:neuraline/markdown/markdown_text.dart';
import 'package:neuraline/theming/colors.dart';
import 'package:neuraline/widgets/sidebar/sidebar.dart';
import 'package:neuraline/widgets/titlebar/logic/window_state.dart';
import 'package:neuraline/widgets/titlebar/titlebar.dart';
import 'package:neuraline/widgets/webview.dart';
import 'package:sdga_icons/sdga_icons.dart';
import 'package:neuraline/logic/neuraline_llama_runtime.dart';

final GlobalKey<NeuralineWebViewState> sphereKey = GlobalKey();

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _wordCount = 0;
  int _charCount = 0;
  int? _footerNoteId;
  final TextEditingController _titleController = TextEditingController();
  bool _showInitializeButton = false;
  late final StreamSubscription _statusSub;
  // Thinking panel removed
  final statusMessage = ValueNotifier<String>('');

  @override
  void dispose() {
    _titleController.dispose();
    _statusSub.cancel();
    statusMessage.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
      // Subscribe to Neuraline's global status stream for progress updates
    _statusSub = NeuralineLlamaRuntime.globalStatusStream.listen((snap) {
      final msg = snap.message ?? '';
      if (msg.isNotEmpty) {
        statusMessage.value = msg;
        // Schedule snackbar after frame to ensure context is valid
        WidgetsBinding.instance.addPostFrameCallback((_) {
          context.showHuxSnackbar(message: statusMessage.value);
        });
      }
      // Update UI button visibility based on not-found message
      setState(() {
        _showInitializeButton = (snap.message ?? '').toLowerCase().contains('not found');
      });
    });
    // Thinking stream removed
  }

  void _updateTitleController(String? newTitle) {
    if (_titleController.text != newTitle && newTitle != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _titleController.text != newTitle) {
          _titleController.text = newTitle;
        }
      });
    }
  }

  void _syncFooterNote(int? noteId) {
    if (_footerNoteId != noteId) {
      _footerNoteId = noteId;
      _wordCount = 0;
      _charCount = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: BlocBuilder<NeuralineCubit, NeuralineState>(
        builder: (context, state) {
          if (state is NeuralineIsStarting) {
            return const Center(child: CircularProgressIndicator());
          }

          final activeState = state is NeuralineActive ? state : null;
          if (activeState == null) return const SizedBox.shrink();
          final initialNodes = context.read<NoteRepository>().getUniverseData();
          _syncFooterNote(activeState.activeNoteId);

          // Update title controller when note changes
          if (activeState.activeNoteTitle != null) {
            _updateTitleController(activeState.activeNoteTitle);
          }

    return LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            children: [
              // On-demand Initialize Core button (visible when core is not found)
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: Visibility(
                  visible: _showInitializeButton,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      // Trigger on-demand initialization
                      NeuralineLlamaRuntime.instance.downloadModel(onProgress: (snap) {
                        // Progress updates will flow through the statusStream and snackbars
                      });
                    },
                    icon: Icon(Icons.download),
                    label: Text('Initialize Core'),
                  ),
                ),
              ),
                  // LAYER 1: MAIN CONTENT AREA
                  Positioned.fill(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Space for the Sidebar (Fixed 80px)
                        const SizedBox(width: 120),

                        // The Editor Panel - animated width
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                          width: (activeState.showEditor || activeState.showChat)
                              ? context.read<WindowStateCubit>().state
                                        is WindowMaximized
                                    ? 1000
                                    : 700
                              : 0,
                          child: activeState.showEditor
                              ? Container(
                                  color: NeuralineColors.editorBackground,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: EdgeInsets.fromLTRB(
                                          5,
                                          5,
                                          5,
                                          5,
                                        ),
                                        height: 50,
                                        decoration: BoxDecoration(
                                          color:
                                              NeuralineColors.editorBackground,
                                          border: Border(
                                            bottom: BorderSide(
                                              color: NeuralineColors.border,
                                              width: 0.3,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          children: [
                                            Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    35.0,
                                                    0.0,
                                                    0.0,
                                                    0.0,
                                                  ),
                                              child: Row(
                                                children: [
                                                  Text(
                                                    "Node Title: ",
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                  SizedBox(
                                                    width: 480,
                                                    child: Padding(
                                                      padding:
                                                          EdgeInsetsGeometry.fromLTRB(
                                                            0,
                                                            0,
                                                            0,
                                                            13,
                                                          ),
                                                      child: TextFormField(
                                                        controller:
                                                            _titleController,
                                                        onChanged: (value) {
                                                          context
                                                              .read<
                                                                NeuralineCubit
                                                              >()
                                                              .saveNote(
                                                                title: value,
                                                              );
                                                        },
                                                        style: TextStyle(
                                                          fontWeight:
                                                              FontWeight.w500,
                                                          fontSize: 14,
                                                        ),
                                                        decoration:
                                                            InputDecoration(
                                                              border:
                                                                  InputBorder
                                                                      .none,
                                                              focusedBorder:
                                                                  InputBorder
                                                                      .none,
                                                              enabledBorder:
                                                                  InputBorder
                                                                      .none,
                                                              errorBorder:
                                                                  InputBorder
                                                                      .none,
                                                              disabledBorder:
                                                                  InputBorder
                                                                      .none,
                                                            ),
                                                        maxLines: 1,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Expanded(child: SizedBox()),
                                            HuxButton(
                                              variant: .ghost,
                                              onPressed: () => context
                                                  .read<NeuralineCubit>()
                                                  .saveNote(),
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: Colors.greenAccent,
                                                ),
                                                height: 10,
                                                width: 10,
                                              ),
                                            ),
                                            HuxButton(
                                              variant: .ghost,
                                              onPressed: () => context
                                                  .read<NeuralineCubit>()
                                                  .closeEditor(),
                                              child: Container(
                                                decoration: BoxDecoration(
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
                                      const SizedBox(height: 10),
                                      Expanded(
                                        child: Padding(
                                          padding: EdgeInsets.fromLTRB(
                                            20,
                                            20,
                                            20,
                                            20,
                                          ),
                                          child: Builder(
                                                  builder: (context) {
                                                    debugPrint(
                                                      'HomePage: rendering NeuralineNoteEditor with noteId=${activeState.activeNoteId}, content length=${activeState.activeNoteContent?.length ?? 0}',
                                                    );
                                                    return NeuralineNoteEditor(
                                                      key: ValueKey(
                                                        activeState
                                                            .activeNoteId,
                                                      ),
                                                      noteId: activeState
                                                          .activeNoteId!,
                                                      initialContent:
                                                          activeState
                                                              .activeNoteContent ??
                                                          "",
                                                      onWordCountChanged:
                                                          (words, chars) {
                                                            setState(() {
                                                              _wordCount =
                                                                  words;
                                                              _charCount =
                                                                  chars;
                                                            });
                                                          },
                                                    );
                                                  },
                                                )
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Container(
                                        padding: EdgeInsets.fromLTRB(
                                          5,
                                          5,
                                          5,
                                          5,
                                        ),
                                        height: 50,
                                        decoration: BoxDecoration(
                                          color:
                                              NeuralineColors.editorBackground,
                                          border: Border(
                                            top: BorderSide(
                                              color: NeuralineColors.border,
                                              width: 0.3,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          children: [
                                            Padding(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                    35.0,
                                                    0.0,
                                                    0.0,
                                                    0.0,
                                                  ),
                                              child: Row(
                                                children: [
                                                  Text(
                                                    "Ref: ${activeState.referenceCount ?? 0}, Links: ${activeState.linkCount ?? 0}, Words: $_wordCount, Chars: $_charCount",
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Expanded(child: SizedBox()),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : activeState.showChat
                                  ? NeuralineChatPage(
                                      messages: activeState.chatMessages,
                                      workflowOverride:
                                          activeState.workflowOverride,
                                      showWorkflowOverride:
                                          activeState.showWorkflowOverride,
                                      coreBehavior: activeState.coreBehavior,
                                      isCoreReady: activeState.isCoreReady,
                                      isCoreDownloading:
                                          activeState.isCoreDownloading,
                                      coreDownloadProgress:
                                          activeState.coreDownloadProgress,
                                      coreStatusMessage:
                                          activeState.coreStatusMessage,
                                      isGenerating: activeState.isGenerating,
                                      onClose: () => context
                                          .read<NeuralineCubit>()
                                          .closeChat(),
                                      onRetryCoreDownload: () => context
                                          .read<NeuralineCubit>()
                                          .retryCoreDownload(),
                                      onSend: (value) => context
                                          .read<NeuralineCubit>()
                                          .sendChatMessage(value),
                                      onWorkflowOverrideChanged: (value) =>
                                          context
                                              .read<NeuralineCubit>()
                                              .updateWorkflowOverride(value),
                                      onWorkflowOverrideVisibilityChanged:
                                          (visible) => context
                                              .read<NeuralineCubit>()
                                              .setWorkflowOverrideVisible(
                                                visible,
                                              ),
                                    )
                              : const SizedBox.shrink(),
                        ),

                        // The WebView Area (Remaining space)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // The TitleBar only exists in this column's width
                              const TitleBar(),

                              Expanded(
                                child: BlocListener<NeuralineCubit, NeuralineState>(
                                  listenWhen: (prev, curr) =>
                                      curr is NeuralineActive &&
                                      (prev is! NeuralineActive ||
                                          prev.selectedNodeId !=
                                              curr.selectedNodeId),
                                  listener: (context, state) {
                                    if (state is NeuralineActive &&
                                        state.selectedNodeId != null) {
                                      // Keep node selected while editor is open
                                      sphereKey.currentState?.selectNode(
                                        state.selectedNodeId!,
                                      );
                                    }
                                  },
                                  child: NeuralineWebView(
                                    key: sphereKey,
                                    initialNodes: initialNodes,
                                    onNodeClick: (id) {
                                      context.read<NeuralineCubit>().selectNode(
                                        id,
                                      );
                                      // Keep it selected
                                      sphereKey.currentState?.selectNode(id);
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // LAYER 2: THE SIDEBAR (FLOATING OVERLAY)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: BlocBuilder<NoteListCubit, List<NeuralineNote>>(
                      builder: (context, notes) {
                        // 'notes' is now a reactive List<NeuralineNote> managed by the Cubit
                        return Sidebar(
                          groups: getSidebarGroups(
                            context: context,
                            notes: notes,
                          ),
                    );
                  },
                ),
              ),
                  if (!activeState.isCoreReady || activeState.isCoreDownloading)
                    Positioned(
                      right: 18,
                      bottom: 18,
                      child: IgnorePointer(
                        ignoring: true,
                        child: _CoreStatusBadge(
                          message: activeState.coreStatusMessage,
                          isDownloading: activeState.isCoreDownloading,
                          progress: activeState.coreDownloadProgress,
                        ),
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _CoreStatusBadge extends StatelessWidget {
  final String message;
  final bool isDownloading;
  final double progress;

  const _CoreStatusBadge({
    required this.message,
    required this.isDownloading,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 280,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xE60D131D),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0x665B8EFF),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: isDownloading
                      ? const Color(0xFF5B8EFF)
                      : const Color(0xFFFFD166),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                isDownloading
                    ? 'Neuraline Core Download'
                    : 'Neuraline Core Setup',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          if (isDownloading) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                minHeight: 6,
                value: progress > 0
                    ? progress.clamp(0.0, 1.0).toDouble()
                    : null,
                backgroundColor: Colors.white10,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xFF5B8EFF),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

List<SidebarGroup> getSidebarGroups({
  required BuildContext context,
  required List<NeuralineNote> notes,
}) {
  return [
    SidebarGroup(
      items: [
        SidebarItemParentData(
          label: 'Neuraline',
          icon: SDGAIconsBulk.chip,
          guard: () => true,
          subItems: [
            SidebarItemData(
              label: 'Whisperer',
              onPressed: () {
                context.read<NeuralineCubit>().openChat();
              },
              icon: SDGAIconsBulk.aiInnovation01,
              guard: () => true,
            ),
            SidebarItemData(
              label: 'Cognitive Search',
              onPressed: () {},
              icon: SDGAIconsBulk.aiSearch,
              guard: () => true,
            ),
            SidebarItemData(
              label: 'Workflow Override',
              onPressed: () {
                context
                    .read<NeuralineCubit>()
                    .openChat(openWorkflowOverride: true);
              },
              icon: SDGAIconsTwotone.workflowSquare01,
              guard: () => true,
            ),
          ],
        ),
        SidebarItemParentData(
          label: 'Universe Controls',
          icon: SDGAIconsBulk.grid,
          guard: () => true,
          subItems: [],
        ),
      ],
    ),
    SidebarGroup(
      items: [
        SidebarItemParentData(
          label: 'Library',
          icon: SDGAIconsBulk.libraries,
          guard: () => true,
          subItems: [
            SidebarItemData(
              label: 'Create New',
              onPressed: () {
                context.read<NeuralineCubit>().createNewNote();
              },
              icon: SDGAIconsBulk.addCircle,
              guard: () => true,
            ),
            SidebarItemData(
              label: 'Trashed Ideas',
              onPressed: () {},
              isDropdown: true,
              subItems: notes
                  .where((note) => note.isTrashed == true)
                  .map(
                    (note) => SidebarItemData(
                      label: note.title,
                      onPressed: () =>
                          context.read<NeuralineCubit>().selectNode(note.id),
                      subItemsHaveContextMenu: true,
                      contextMenuItems: _buildTrashedNoteContextMenu(
                        context,
                        note,
                      ),
                      icon: SDGAIconsStroke.cancel01,
                      guard: () => true,
                    ),
                  )
                  .toList(),
              icon: SDGAIconsBulk.delete03,
              guard: () => true,
            ),
            SidebarItemData(
              label: 'Workspace',
              onPressed: () {},
              isDropdown: true,
              subItems: notes
                  .where((note) => note.isTrashed == false)
                  .map(
                    (note) => SidebarItemData(
                      // Simple map now!
                      label: note.title.isEmpty ? 'Untitled Note' : note.title,
                      onPressed: () {
                        // Navigate to this note
                        context.read<NeuralineCubit>().selectNode(note.id);
                      },
                      subItemsHaveContextMenu: true,
                      contextMenuItems: _buildNoteContextMenu(context, note),
                      icon: SDGAIconsBulk.note01,
                      guard: () => true,
                    ),
                  )
                  .toList(),
              icon: SDGAIconsBulk.archive02,
              guard: () => true,
            ),
            SidebarItemData(
              label: 'Nodes Manager',
              isDropdown: true,
              subItems: [],
              onPressed: () {},
              icon: SDGAIconsBulk.keyframesMultipleAdd,
              guard: () => true,
            ),
          ],
        ),
        SidebarItemParentData(
          label: 'Tasks',
          icon: SDGAIconsBulk.checkList,
          guard: () => true,
          subItems: [],
        ),
      ],
    ),
  ];
}



List<Widget> _buildNoteContextMenu(BuildContext context, NeuralineNote note) {
  return [
    HuxContextMenuItem(
      icon: SDGAIconsStroke.eye,
      text: 'View/Edit Note',
      onTap: () => context.read<NeuralineCubit>().selectNode(note.id),
    ),
    HuxContextMenuItem(
      icon: SDGAIconsStroke.link02,
      text: 'Link to...',
      onTap: () => print("Link logic for ${note.id}"),
    ),
    const HuxContextMenuDivider(),
    HuxContextMenuItem(
      onTap: () => context.read<NeuralineCubit>().trashNote(note.id),
      icon: SDGAIconsStroke.delete03,
      isDestructive: true,
      text: 'Move to Trash',
    ),
    HuxContextMenuItem(
      onTap: () => context.read<NeuralineCubit>().deleteNote(note.id),
      icon: SDGAIconsStroke.cancel01,
      isDestructive: true,
      text: 'Delete Permanently',
    ),
  ];
}

List<Widget> _buildTrashedNoteContextMenu(
  BuildContext context,
  NeuralineNote note,
) {
  return [
    HuxContextMenuItem(
      icon: SDGAIconsStroke.eye,
      text: 'View Trashed Note',
      onTap: () => context.read<NeuralineCubit>().selectNode(note.id),
    ),
    HuxContextMenuItem(
      icon: SDGAIconsStroke.link02,
      text: 'Restore from Trash',
      onTap: () => context.read<NeuralineCubit>().restoreNote(note.id),
    ),
    const HuxContextMenuDivider(),
    HuxContextMenuItem(
      onTap: () => context.read<NeuralineCubit>().deleteNote(note.id),
      icon: SDGAIconsStroke.delete03,
      isDestructive: true,
      text: 'Delete Permanently',
    ),
  ];
}
