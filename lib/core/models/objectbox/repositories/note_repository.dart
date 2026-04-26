import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:neuraline/core/models/folder.dart';
import 'package:neuraline/core/models/note.dart';
import 'package:neuraline/core/models/objectbox/boxstore.dart';
import 'package:neuraline/core/models/reference.dart';
import 'package:neuraline/objectbox.g.dart';

class NoteRepository {
  final Box<NeuralineNote> _noteBox;
  final Box<NoteReference> _refBox;

  NoteRepository(ObjectBoxStore store)
    : _noteBox = store.store.box<NeuralineNote>(),
      _refBox = store.store.box<NoteReference>();

  // --- BASIC CRUD ---

  int saveNote(NeuralineNote note) {
    note.lastModified = DateTime.now();
    return _noteBox.put(note);
  }

  NeuralineNote? getNote(int id) {
    final note = _noteBox.get(id);
    return note;
  }

  List<NeuralineNote> getAllNotes() {
    final query = _noteBox
        .query()
        .order(NeuralineNote_.lastModified, flags: Order.descending)
        .build();
    final notes = query.find();
    query.close();
    return notes;
  }

  bool trashNote(int id) {
    final note = _noteBox.get(id);
    if (note == null) return false;
    note.isTrashed = true;
    note.lastModified = DateTime.now();
    _noteBox.put(note);
    return true;
  }

  bool restoreNote(int id) {
    final note = _noteBox.get(id);
    if (note == null) return false;
    note.isTrashed = false;
    note.lastModified = DateTime.now();
    _noteBox.put(note);
    return true;
  }

  Set<int> deleteNote(int id) {
    final note = _noteBox.get(id);
    if (note == null) return const {};

    final impactedNoteIds = <int>{};

    final outgoingRefs = _refBox.query(NoteReference_.sourceNote.equals(id)).build();
    final outgoingNotes = outgoingRefs.find();
    for (final ref in outgoingNotes) {
      final targetId = ref.targetNote.targetId;
      if (targetId != 0 && targetId != id) {
        impactedNoteIds.add(targetId);
      }
    }
    _refBox.removeMany(outgoingNotes.map((ref) => ref.id).toList());
    outgoingRefs.close();

    final incomingRefs = _refBox.query(NoteReference_.targetNote.equals(id)).build();
    final incomingNotes = incomingRefs.find();
    for (final ref in incomingNotes) {
      final sourceId = ref.sourceNote.targetId;
      if (sourceId != 0 && sourceId != id) {
        impactedNoteIds.add(sourceId);
      }
    }
    _refBox.removeMany(incomingNotes.map((ref) => ref.id).toList());
    incomingRefs.close();

    _noteBox.remove(id);
    return impactedNoteIds;
  }

  // --- REACTIVE STREAMS ---

  /// Watches all notes for UI updates (Sidebar, etc.)
  Stream<List<NeuralineNote>> watchAllNotes() {
    return _noteBox
        .query()
        .order(NeuralineNote_.lastModified, flags: Order.descending)
        .watch(triggerImmediately: true)
        .map((query) => query.find());
  }

  // --- UNIVERSE DATA TRANSFORMATION ---

  /// Converts notes into a format the Three.js Universe understands.
  /// This includes the 'orbitSignature' derived from the vector.
  List<Map<String, dynamic>> getUniverseData() {
    final notes = _noteBox.getAll();
    return notes.map((note) {
      // Use the first float of the embedding to group orbits
      double signature = 0.0;
      if (note.vectorEmbedding != null && note.vectorEmbedding!.isNotEmpty) {
        signature = note.vectorEmbedding![0];
      }

      return {
        'id': note.id.toString(),
        'title': note.title,
        'sentiment': note.sentiment,
        'isFavorite': note.isFavorite,
        'isTrashed': note.isTrashed,
        'orbitSignature': signature,
        'referenceCount': note.referencesOut.length,
        // Map outgoing links for the edge visualizer
        'linkedIds': note.referencesOut
            .map((ref) => ref.targetNote.targetId.toString())
            .toList(),
      };
    }).toList();
  }

  // --- ADVANCED AI & GRAPH LOGIC ---

  /// Finding similar notes for the "Similarity Orbit" cluster.
  /// Returns notes sorted by how close they are to the query vector.
  List<NeuralineNote> findSimilarNotes(
    Float32List queryVector, {
    int limit = 5,
  }) {
    final query = _noteBox
        .query(
          NeuralineNote_.vectorEmbedding.nearestNeighborsF32(
            queryVector,
            limit,
          ),
        )
        .build();
    return query.find();
  }

  /// Creates a contextual reference between two notes.
  /// This is what allows you to see 'referencedText' in the backlink panel.
  void linkNotes({
    required NeuralineNote source,
    required NeuralineNote target,
    String? text,
    String? path,
  }) {
    final reference = NoteReference(referencedText: text, selectionPath: path);
    reference.sourceNote.target = source;
    reference.targetNote.target = target;
    _refBox.put(reference);
  }

  /// Gets all notes that mention the current note (Backlinks)
  List<NoteReference> getBacklinks(int noteId) {
    final query = _refBox
        .query(NoteReference_.targetNote.equals(noteId))
        .build();
    return query.find();
  }

  void moveNoteToFolder(NeuralineNote note, NeuralineFolder folder) {
    note.folder.target = folder; // Assign the link
    _noteBox.put(note); // Save the note
  }

  NeuralineNote createNote({
    required String title,
    required String contentJson,
    NeuralineFolder? folder,
  }) {
    final note = NeuralineNote(
      title: title,
      contentJson: contentJson,
      createdAt: DateTime.now(),
      lastModified: DateTime.now(),
      isFavorite: false,
      sentiment: null,
      vectorEmbedding: null,
      customMetadataJson: '{}',
    );
    if (folder != null) {
      note.folder.target = folder;
    }
    final id = _noteBox.put(note);
    debugPrint(
      'NoteRepository.createNote: put returned id=$id, note.id=${note.id}',
    );
    return note;
  }

  void updateNoteContent(int id, String jsonContent) {
    final note = _noteBox.get(id);
    if (note != null) {
      note.contentJson = jsonContent;
      note.lastModified = DateTime.now();
      _noteBox.put(note);
    }
  }
}
