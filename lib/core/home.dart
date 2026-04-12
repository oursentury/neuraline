import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:neuraline/logic/neuraline.dart';
import 'package:neuraline/theming/colors.dart';
import 'package:neuraline/widgets/sidebar/sidebar.dart';
import 'package:neuraline/widgets/titlebar.dart';
import 'package:neuraline/widgets/webview.dart';
import 'package:sdga_icons/sdga_icons.dart';

class HomePage extends StatelessWidget {
  HomePage({super.key});

  final GlobalKey<NeuralineWebViewState> _sphereKey = GlobalKey();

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

                        // The Editor Panel (Fixed 700px)
                        if (activeState.showEditor)
                          Container(
                            width: 700,
                            decoration: const BoxDecoration(
                              color: Color(0xFF121212),
                              border: Border(
                                right: BorderSide(color: Colors.white10),
                              ),
                            ),
                            child: Column(
                              children: [
                                // Editor Header (Fakes the alignment of the TitleBar)
                                Container(
                                  height: 40,
                                  alignment: Alignment.centerLeft,
                                  padding: const EdgeInsets.only(left: 16),
                                  child: Text(
                                    "EDITOR: ${activeState.selectedNodeId}",
                                    style: const TextStyle(
                                      color: Colors.white54,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const Expanded(
                                  child: Center(
                                    child: Text("Markdown Editor Content"),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // The WebView Area (Remaining space)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // The TitleBar only exists in this column's width
                              const TitleBar(),

                              Expanded(
                                child:
                                    BlocListener<
                                      NeuralineCubit,
                                      NeuralineState
                                    >(
                                      listenWhen: (prev, curr) =>
                                          curr is NeuralineActive &&
                                          (prev is! NeuralineActive ||
                                              prev.selectedNodeId !=
                                                  curr.selectedNodeId),
                                      listener: (context, state) {
                                        if (state is NeuralineActive &&
                                            state.selectedNodeId != null) {
                                          _sphereKey.currentState?.focusNode(
                                            state.selectedNodeId!,
                                          );
                                        }
                                      },
                                      child: NeuralineWebView(
                                        key: _sphereKey,
                                        onNodeClick: (id) => context
                                            .read<NeuralineCubit>()
                                            .selectNode(id),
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
                    child: Sidebar(groups: getSidebarGroups()),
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

List<SidebarGroup> getSidebarGroups() {
  return [
    SidebarGroup(
      items: [
        SidebarItemParentData(
          label: 'Neuraline',
          icon: SDGAIcon(SDGAIconsBulk.chip, color: NeuralineColors.foreground,),
          guard: () => true,
          subItems: [],
        ),
        SidebarItemParentData(
          label: 'Universe Controls',
          icon: SDGAIcon(SDGAIconsBulk.grid, color: NeuralineColors.foreground,),
          guard: () => true,
          subItems: [],
        ),
      ],
    ),
    SidebarGroup(
      items: [
        SidebarItemParentData(
          label: 'Library',
          icon: SDGAIcon(SDGAIconsBulk.libraries, color: NeuralineColors.foreground,),
          guard: () => true,
          subItems: [],
        ),
        SidebarItemParentData(
          label: 'Tasks',
          icon: SDGAIcon(SDGAIconsBulk.checkList, color: NeuralineColors.foreground,),
          guard: () => true,
          subItems: [],
        ),
      ],
    ),
  ];
}
