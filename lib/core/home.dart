import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hux/hux.dart';
import 'package:neuraline/core/features/editor.dart';
import 'package:neuraline/core/models/note.dart';
import 'package:neuraline/logic/neuraline.dart';
import 'package:neuraline/logic/notelist.dart';
import 'package:neuraline/theming/colors.dart';
import 'package:neuraline/widgets/sidebar/sidebar.dart';
import 'package:neuraline/widgets/titlebar/logic/window_state.dart';
import 'package:neuraline/widgets/titlebar/titlebar.dart';
import 'package:neuraline/widgets/webview.dart';
import 'package:sdga_icons/sdga_icons.dart';

final GlobalKey<NeuralineWebViewState> sphereKey = GlobalKey();

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _wordCount = 0;
  int _charCount = 0;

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

          return LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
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
                          width: activeState.showEditor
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
                                                    width: 500,
                                                    child: Padding(
                                                      padding:
                                                          EdgeInsetsGeometry.fromLTRB(
                                                            0,
                                                            0,
                                                            0,
                                                            13,
                                                          ),
                                                      child: TextFormField(
                                                        initialValue:
                                                            activeState
                                                                .activeNoteTitle ??
                                                            'Untitled',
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
                                          child:
                                              activeState.activeNoteId != null
                                              ? NeuralineNoteEditor(
                                                  noteId:
                                                      activeState.activeNoteId!,
                                                  initialContent:
                                                      activeState
                                                          .activeNoteContent ??
                                                      "",
onWordCountChanged:
                                                        (words, chars) {
                                                      WidgetsBinding.instance.addPostFrameCallback((_) {
                                                        if (mounted) {
                                                          setState(() {
                                                            _wordCount = words;
                                                            _charCount = chars;
                                                          });
                                                        }
                                                      });
                                                    },
                                                )
                                              : Center(
                                                  child: TextButton.icon(
                                                    onPressed: () => context
                                                        .read<NeuralineCubit>()
                                                        .createNewNote(),
                                                    icon: const Icon(
                                                      Icons.add,
                                                      color: Colors.white54,
                                                    ),
                                                    label: const Text(
                                                      'Create a note',
                                                      style: TextStyle(
                                                        color: Colors.white54,
                                                      ),
                                                    ),
                                                  ),
                                                ),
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
                                      WidgetsBinding.instance.addPostFrameCallback((_) {
                                        sphereKey.currentState?.selectNode(
                                          state.selectedNodeId!,
                                        );
                                      });
                                    }
                                  },
child: NeuralineWebView(
                                    key: sphereKey,
                                    onSphereReady: () {
                                      context.read<NeuralineCubit>().syncUniverse();
                                    },
onNodeClick: (id) {
                                      WidgetsBinding.instance.addPostFrameCallback((_) {
                                        context.read<NeuralineCubit>().selectNode(id);
                                      });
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
                ],
              );
            },
          );
        },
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
              label: 'Whisper to Core',
              onPressed: () {},
              icon: SDGAIconsBulk.aiInnovation01,
              guard: () => true,
            ),
            SidebarItemData(
              label: 'Advanced Search',
              onPressed: () {},
              icon: SDGAIconsBulk.aiSearch,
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
              subItems: [],
              icon: SDGAIconsBulk.delete03,
              guard: () => true,
            ),
            SidebarItemData(
              label: 'Workspace',
              onPressed: () {},
              isDropdown: true,
              subItems: notes
                  .map(
                    (note) => SidebarItemData(
                      // Simple map now!
                      label: note.title.isEmpty ? 'Untitled Note' : note.title,
                      onPressed: () {
                        // Navigate to this note
                        context.read<NeuralineCubit>().selectNode(note.id);
                      },
                      icon: SDGAIconsBulk.note,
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
