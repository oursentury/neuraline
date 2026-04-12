import 'package:flutter_bloc/flutter_bloc.dart';

sealed class NeuralineState {
  final bool showEditor;
  NeuralineState({this.showEditor = false});
}

class NeuralineIsStarting extends NeuralineState {}

// Use this class for the "Main" app loop
class NeuralineActive extends NeuralineState {
  final String? selectedNodeId;
  final bool isTraversing;

  NeuralineActive({
    super.showEditor, // Passes showEditor to the parent
    this.selectedNodeId,
    this.isTraversing = false,
  });

  // This is the "Secret Sauce" - it copies the old state and changes only what you want
  NeuralineActive copyWith({
    bool? showEditor,
    String? selectedNodeId,
    bool? isTraversing,
  }) {
    return NeuralineActive(
      showEditor: showEditor ?? this.showEditor,
      selectedNodeId: selectedNodeId ?? this.selectedNodeId,
      isTraversing: isTraversing ?? this.isTraversing,
    );
  }
}

class NeuralineCubit extends Cubit<NeuralineState> {
  NeuralineCubit() : super(NeuralineIsStarting());

  // Move from Starting to Active
  void initialize() {
    emit(NeuralineActive());
  }

  void selectNode(String id) {
    final currentState = state;
    if (currentState is NeuralineActive) {
      // Use copyWith to keep showEditor as it was, but update the ID
      emit(currentState.copyWith(selectedNodeId: id, showEditor: true));
    }
  }

  void toggleEditor(bool show) {
    final currentState = state;
    if (currentState is NeuralineActive) {
      // Use copyWith to keep the ID, but update showEditor
      emit(currentState.copyWith(showEditor: show));
    }
  }
}
