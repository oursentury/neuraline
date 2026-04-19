import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hux/hux.dart';
import 'package:neuraline/theming/colors.dart';
import 'package:neuraline/widgets/sidebar/logic/bar_state.dart';
import 'package:sdga_icons/sdga_icons.dart';

class SidebarItemData {
  final String label;
  final bool? isDropdown;
  final bool? subItemsHaveContextMenu;
  final List<Widget>? contextMenuItems;
  final List<SidebarItemData>? subItems;
  final VoidCallback onPressed;
  final IconData icon;
  final bool Function() guard;

  SidebarItemData({
    required this.label,
    this.isDropdown = false,
    this.subItemsHaveContextMenu = false,
    this.contextMenuItems,
    this.subItems,
    required this.onPressed,
    required this.icon,
    required this.guard,
  });
}

class SidebarItemParentData {
  final String label;
  final IconData icon; // Store IconData to control colors in UI
  final List<SidebarItemData> subItems;
  final bool Function() guard;

  SidebarItemParentData({
    required this.label,
    required this.icon,
    required this.subItems,
    required this.guard,
  });
}

class SidebarGroup {
  final String? title;
  final List<SidebarItemParentData> items;
  SidebarGroup({this.title, required this.items});
}

class Sidebar extends StatelessWidget {
  final List<SidebarGroup> groups;
  const Sidebar({super.key, required this.groups});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SidebarCubit, SidebarState>(
      builder: (context, state) {
        // Accessing the active parent for the secondary rail title
        final activeParent = groups[state.selectedParentGroupIndex]
            .items[state.selectedParentIndex];

        final itemsBeforeGroup = groups
            .take(state.selectedParentGroupIndex)
            .fold(0, (sum, g) => sum + g.items.length);

        return Row(
          children: [
            // --- RAIL 1: GLOBAL NAVIGATION (60px) ---
            Container(
              width: 60,
              decoration: BoxDecoration(
                border: Border(
                  right: BorderSide(color: NeuralineColors.border, width: 0.3),
                ),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  // Profile
                  HuxButton(
                    variant: .ghost,
                    onPressed: () {},
                    child: const SDGAIcon(
                      SDGAIconsBulk.userCircle,
                      color: NeuralineColors.foreground,
                    ),
                  ),
                  // This divider and padding total approx 17px (8 top + 8 bottom + 1 thickness)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Divider(thickness: 0.5, height: 1),
                  ),

                  Expanded(
                    child: Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        // --- THE SLIDING INDICATOR ---
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutBack,
                          // DYNAMIC OFFSET CALCULATION:
                          // 48px per icon (40px button + 8px padding)
                          // + 17px for EVERY group divider that comes BEFORE the selected item
                          // Sum up items in all groups before the selected one

                          // Each item = 48px, each group divider = 17px
                          top:
                              ((itemsBeforeGroup + state.selectedParentIndex) *
                                  49.0) +
                              (state.selectedParentGroupIndex * 17.0),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),

                        // --- THE BUTTONS ---
                        ListView.builder(
                          itemCount: groups.length,
                          padding: EdgeInsets.zero,
                          physics: const NeverScrollableScrollPhysics(),
                          itemBuilder: (context, gIdx) {
                            return Column(
                              children: [
                                ...groups[gIdx].items.asMap().entries.map((
                                  entry,
                                ) {
                                  int iIdx = entry.key;
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ), // The 8px total padding
                                    child: HuxButton(
                                      variant: .ghost,
                                      onPressed: () => context
                                          .read<SidebarCubit>()
                                          .selectParent(gIdx, iIdx),
                                      child: SDGAIcon(
                                        entry.value.icon,
                                        color: NeuralineColors.foreground,
                                      ),
                                    ),
                                  );
                                }),
                                // This is the divider that adds 17px to the Y-axis
                                const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Divider(thickness: 0.5, height: 1),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // --- RAIL 2: CONTEXTUAL DRILL-DOWN ---
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              width: state.isExpanded ? 280 : 70,
              decoration: BoxDecoration(
                color: NeuralineColors.backdrop,
                border: Border(
                  right: BorderSide(color: NeuralineColors.border, width: 0.3),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 20, 8, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (state.isExpanded)
                          Expanded(
                            child: AnimatedOpacity(
                              // Match the duration of your sidebar's AnimatedContainer
                              duration: const Duration(milliseconds: 200),
                              opacity: state.isExpanded ? 1.0 : 0.0,
                              curve: Curves.easeInOut,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Text(
                                  activeParent.label,
                                  maxLines: 1, // Ensure it stays on one line
                                  style: const TextStyle(
                                    color: NeuralineColors.foreground,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  // Keep this for when the text is too long even in expanded mode
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                        HuxButton(
                          variant: .ghost,
                          onPressed: () =>
                              context.read<SidebarCubit>().toggleSidebar(),
                          child: SDGAIcon(
                            state.isExpanded
                                ? SDGAIconsBulk.sidebarRight
                                : SDGAIconsBulk.sidebarLeft,
                            color: NeuralineColors.foreground,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Search Section
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      state.isExpanded ? 18 : 10,
                      0,
                      15,
                      0,
                    ),
                    child: state.isExpanded
                        ? HuxInput(
                            hint: 'Search...',
                            prefixIcon: const SDGAIcon(SDGAIconsBulk.search01),
                          )
                        : HuxButton(
                            variant: .ghost,
                            onPressed: () =>
                                context.read<SidebarCubit>().toggleSidebar(),
                            child: const SDGAIcon(SDGAIconsBulk.search01),
                          ),
                  ),

                  const SizedBox(height: 20),

                  // Sub-Items List
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      children: activeParent.subItems.map((child) {
                        // CASE 1: It's a dropdown/accordion
                        if (child.isDropdown == true) {
                          return NeuralExpansionTile(
                            data: child,
                            isExpanded: state.isExpanded,
                          );
                        }

                        // CASE 2: It's a regular button (Your existing logic)
                        if (!state.isExpanded) {
                          return Container(
                            alignment: Alignment.centerLeft,
                            child: HuxButton(
                              variant: .ghost,
                              onPressed: () =>
                                  context.read<SidebarCubit>().toggleSidebar(),
                              child: SDGAIcon(
                                child.icon,
                                size: 20,
                                color: NeuralineColors.foreground,
                              ),
                            ),
                          );
                        }

                        return Padding(
                          padding: const EdgeInsets.fromLTRB(0, 0, 5, 0),
                          child: HuxButton(
                            variant: .ghost,
                            onPressed: child.onPressed,
                            child: Row(
                              children: [
                                SDGAIcon(
                                  child.icon,
                                  size: 20,
                                  color: NeuralineColors.foreground,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    child.label,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 16,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.clip,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class NeuralExpansionTile extends StatefulWidget {
  final SidebarItemData data;
  final bool isExpanded;

  const NeuralExpansionTile({
    super.key,
    required this.data,
    required this.isExpanded,
  });

  @override
  State<NeuralExpansionTile> createState() => _NeuralExpansionTileState();
}

class _NeuralExpansionTileState extends State<NeuralExpansionTile> {
  bool _isInternalExpanded = false;

  @override
  Widget build(BuildContext context) {
    final bool isActuallyExpanded = widget.isExpanded && _isInternalExpanded;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // PARENT ITEM
        _buildParentHeader(context),

        // SUB-ITEMS DRAWER
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 250),
          firstChild: const SizedBox(width: double.infinity),
          secondChild: Padding(
            padding: const EdgeInsets.only(left: 12.0),
            child: Column(
              children: (widget.data.subItems ?? []).map((item) => _buildSubItem(item)).toList(),
            ),
          ),
          crossFadeState: isActuallyExpanded
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
        ),
      ],
    );
  }

  Widget _buildParentHeader(BuildContext context) {
    return HuxButton(
      variant: .ghost,
      onPressed: () {
        if (!widget.isExpanded) {
          context.read<SidebarCubit>().toggleSidebar();
        }
        setState(() => _isInternalExpanded = !_isInternalExpanded);
      },
      child: Row(
        children: [
          SDGAIcon(widget.data.icon, size: 20, color: NeuralineColors.foreground),
          if (widget.isExpanded) ...[
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.data.label,
                style: const TextStyle(color: Colors.white70, fontSize: 15),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            AnimatedRotation(
              turns: _isInternalExpanded ? 0.5 : 0,
              duration: const Duration(milliseconds: 200),
              child: const SDGAIcon(SDGAIconsStroke.arrowDown01, size: 16, color: Colors.white30),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSubItem(SidebarItemData sub) {
    Widget item = HuxButton(
      variant: .ghost,
      onPressed: sub.onPressed,
      child: Row(
        children: [
          SDGAIcon(sub.icon, size: 16, color: Colors.white30),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              sub.label,
              style: const TextStyle(color: Colors.white54, fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );

    // Check the 'sub' data itself for menu items
    if (sub.subItemsHaveContextMenu == true && sub.contextMenuItems != null) {
      return HuxContextMenu(
        menuItems: sub.contextMenuItems!,
        child: item,
      );
    }

    return item;
  }
}
