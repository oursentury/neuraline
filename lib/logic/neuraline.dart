import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:neuraline/core/models/objectbox/repositories/note_repository.dart';
import 'package:neuraline/widgets/webview.dart';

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
  final NoteRepository _repository;
  final GlobalKey<NeuralineWebViewState> sphereKey;

  NeuralineCubit(this._repository, this.sphereKey) : super(NeuralineIsStarting());

  void initialize() {
    emit(NeuralineActive());
    // Initial sync of nodes to the universe
    syncUniverse();
  }

  /// Pushes all current notes from ObjectBox into the Three.js Universe
  void syncUniverse() {
    final data = _repository.getUniverseData();
    final jsonString = jsonEncode(data);
    _execute('window.neuraline.setNodes($jsonString)');
  }

  /// The "Neural Path" AI Search
  Future<void> aiSearchTraverse(String userQuery) async {
      final currentState = state;
      if (currentState is! NeuralineActive) return;

      // 1. Enter Traversing Mode (Turns the universe amber/orange)
      _execute('window.neuraline.setLLMState("traversing")');
      emit(currentState.copyWith(isTraversing: true));

      // 2. Fetch Similarity Data from ObjectBox
      // We get the path of notes the AI is "visiting"
      // For now, we simulate with 3 IDs, but you'll use findSimilarNotes()
      final neuralPath = ['10', '42', '7'];

      // 3. Trigger the pulse and heat on the WebView
      _execute('window.neuraline.setTraversed(${jsonEncode(neuralPath)})');

      // 4. Simulate the "Processing" time
      await Future.delayed(const Duration(seconds: 4));

      // 5. Arrive at the final node and cool down
      _execute('window.neuraline.setLLMState("idle")');
      _execute('window.neuraline.focusNode("${neuralPath.last}")');

      emit(currentState.copyWith(
        isTraversing: false,
        selectedNodeId: neuralPath.last,
        showEditor: true
      ));
    }

  void selectNode(String id) {
    final currentState = state;
    if (currentState is NeuralineActive) {
      _execute('window.neuraline.focusNode("$id")');
      emit(currentState.copyWith(selectedNodeId: id, showEditor: true));
    }
  }

  void closeEditor() {
    final currentState = state;
    if (currentState is NeuralineActive) {
      _execute('window.neuraline.clearSelectedNode()');
      emit(currentState.copyWith(showEditor: false, selectedNodeId: null));
    }
  }

  // Helper to talk to the Chrome Bridge
  void _execute(String script) {
    sphereKey.currentState?.executeScript(script);
  }
}
