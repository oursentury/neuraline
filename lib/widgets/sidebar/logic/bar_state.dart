import 'package:flutter_bloc/flutter_bloc.dart';

class SidebarState {
  final int selectedParentGroupIndex;
  final int selectedParentIndex;
  final int selectedChildIndex;
  final bool isExpanded;
  final Set<String> expandedSections;

  SidebarState({
    this.selectedParentGroupIndex = 0,
    this.selectedParentIndex = 0,
    this.selectedChildIndex = 0,
    this.isExpanded = false,
    this.expandedSections = const {},
  });

  SidebarState copyWith({
    int? selectedParentGroupIndex,
    int? selectedParentIndex,
    int? selectedChildIndex,
    bool? isExpanded,
    Set<String>? expandedSections,
  }) {
    return SidebarState(
      selectedParentGroupIndex: selectedParentGroupIndex ?? this.selectedParentGroupIndex,
      selectedParentIndex: selectedParentIndex ?? this.selectedParentIndex,
      selectedChildIndex: selectedChildIndex ?? this.selectedChildIndex,
      isExpanded: isExpanded ?? this.isExpanded,
      expandedSections: expandedSections ?? this.expandedSections,
    );
  }
}

class SidebarCubit extends Cubit<SidebarState> {
  SidebarCubit() : super(SidebarState());

  // Corrected to handle the dual-index selection
  void selectParent(int groupIndex, int itemIndex) {
    emit(state.copyWith(
      selectedParentGroupIndex: groupIndex,
      selectedParentIndex: itemIndex,
    ));
  }

  void selectChild(int index) => emit(state.copyWith(selectedChildIndex: index));

  void toggleSidebar() => emit(state.copyWith(isExpanded: !state.isExpanded));

  void toggleSection(String sectionTitle) {
    final newSections = Set<String>.from(state.expandedSections);
    if (newSections.contains(sectionTitle)) {
      newSections.remove(sectionTitle);
    } else {
      newSections.add(sectionTitle);
    }
    emit(state.copyWith(expandedSections: newSections));
  }
}
