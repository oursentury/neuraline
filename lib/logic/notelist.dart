import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:neuraline/core/models/note.dart';
import 'package:neuraline/core/models/objectbox/repositories/note_repository.dart';

class NoteListCubit extends Cubit<List<NeuralineNote>> {
  final NoteRepository _repository;
  StreamSubscription? _subscription;

  NoteListCubit(this._repository) : super([]) {
    // Listen to the database reactively!
    _subscription = _repository.watchAllNotes().listen((notes) {
      emit(notes);
    });
  }

  @override
  Future<void> close() {
    _subscription?.cancel();
    return super.close();
  }
}
