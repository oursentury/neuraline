import 'package:flutter_bloc/flutter_bloc.dart';

class SidebarState {
  final int selectedParentIndex;
  final bool isExpanded;
  final Set<String> expandedSections; // To track open/closed accordions (e.g., "Due Today")

  SidebarState({
    this.selectedParentIndex = 1, // Default to Tasks based on image
    this.isExpanded = true,
    this.expandedSections = const {"Due today", "In progress", "Completed"},
  });

  SidebarState copyWith({
    int? selectedParentIndex,
    bool? isExpanded,
    Set<String>? expandedSections,
  }) {
    return SidebarState(
      selectedParentIndex: selectedParentIndex ?? this.selectedParentIndex,
      isExpanded: isExpanded ?? this.isExpanded,
      expandedSections: expandedSections ?? this.expandedSections,
    );
  }
}

class SidebarCubit extends Cubit<SidebarState> {
  SidebarCubit() : super(SidebarState());

  void selectParent(int index) => emit(state.copyWith(selectedParentIndex: index));

  void toggleSidebar() => emit(state.copyWith(isExpanded: !state.isExpanded));

  void toggleSection(String title) {
    final newSections = Set<String>.from(state.expandedSections);
    if (newSections.contains(title)) {
      newSections.remove(title);
    } else {
      newSections.add(title);
    }
    emit(state.copyWith(expandedSections: newSections));
  }
}
