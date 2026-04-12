import 'package:flutter/material.dart';
import 'package:hux/hux.dart';
import 'package:neuraline/theming/colors.dart';
import 'package:sdga_icons/sdga_icons.dart';

class SidebarItemData {
  final String label;
  final IconData icon;
  final String path;
  final bool Function() guard;
  final String? badge;

  SidebarItemData({
    required this.label,
    required this.icon,
    required this.path,
    required this.guard,
    this.badge,
  });
}

class SidebarItemParentData {
  final String label;
  final SDGAIcon icon;
  final bool Function() guard;
  final List<SidebarItemData> subItems;
  final String? badge;

  SidebarItemParentData({
    required this.label,
    required this.icon,
    required this.guard,
    required this.subItems,
    this.badge,
  });
}

class SidebarGroup {
  final String? title;
  final List<SidebarItemParentData> items;

  SidebarGroup({this.title, required this.items});
}

class Sidebar extends StatefulWidget {
  final List<SidebarGroup> groups;
  const Sidebar({super.key, required this.groups});

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  bool isExpanded = false;
  bool isDoneAnimating = false;
  @override
  Widget build(BuildContext context) {
    return Container(
      height: double.infinity,
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: NeuralineColors.border, width: 0.3),
              ),
            ),
            constraints: BoxConstraints(minWidth: 40),
            child: Padding(
              padding: EdgeInsetsGeometry.fromLTRB(5, 5, 5, 5),
              child: IntrinsicWidth(
                child: Column(
                  children: [
                    HuxButton(
                      variant: .ghost,
                      child: SDGAIcon(
                        SDGAIconsBulk.userCircle,
                        color: NeuralineColors.foreground,
                      ),
                      onPressed: () {},
                    ),
                    Divider(thickness: 0.9),
                    ...widget.groups.map((group) {
                      return Column(
                        children: [
                          ...group.items.map((item) {
                            return HuxButton(
                              variant: .ghost,
                              child: item.icon,
                              onPressed: () {},
                            );
                          }),
                          Divider(thickness: 0.9),
                        ],
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 100),
            curve: Curves.easeInOut,
            onEnd: () {
              setState(() {
                isDoneAnimating = true;
              });
            },
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: NeuralineColors.border, width: 0.3),
                left: BorderSide(color: NeuralineColors.border, width: 0.3),
              ),
              color: NeuralineColors.backdrop
            ),
            constraints: BoxConstraints(
              minWidth: 40,
              maxWidth: isExpanded ? 400 : 80,
              minHeight: MediaQuery.of(context).size.height - 42,
            ),
            child: IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.vertical,
                      child: Padding(
                        padding: const EdgeInsetsGeometry.fromLTRB(5, 5, 5, 5),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 0.0,
                              ),
                              child: Row(
                                children: [
                                  if (isExpanded == true &&
                                      isDoneAnimating == true) ...[
                                    Padding(
                                      padding: EdgeInsetsGeometry.fromLTRB(
                                        11,
                                        0,
                                        0,
                                        5,
                                      ),
                                      child: Text(
                                        widget.groups[0].items[0].label,
                                        style: TextStyle(
                                          color: NeuralineColors.foreground,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 70),
                                  ],
                                  HuxButton(
                                    variant: .ghost,
                                    onPressed: () {
                                      setState(() {
                                        isExpanded = !isExpanded;
                                        isDoneAnimating = false;
                                      });
                                    },
                                    child: isExpanded == true
                                        ? SDGAIcon(
                                            SDGAIconsBulk.sidebarRight,
                                            color: NeuralineColors.foreground,
                                          )
                                        : SDGAIcon(
                                            SDGAIconsBulk.sidebarLeft,
                                            color: NeuralineColors.foreground,
                                          ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 10),
                            isExpanded
                                  ? Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9.0,
                                    ),
                                    child: HuxInput(
                                      hint: 'Search...',
                                      prefixIcon: SDGAIcon(
                                        SDGAIconsBulk.search01,
                                      ),
                                    ))
                                  : HuxButton(
                                      variant: .ghost,
                                      onPressed: () {
                                        setState(() {
                                          isExpanded = !isExpanded;
                                        });
                                      },
                                      child: SDGAIcon(SDGAIconsBulk.search01),
                                    ),
                            // The selected Parent Item's Sub Items
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
