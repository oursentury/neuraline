import 'package:objectbox/objectbox.dart';
import 'note.dart';

@Entity()
class NoteReference {
  @Id()
  int id = 0;

  /// The note containing the reference (Note A)
  final sourceNote = ToOne<NeuralineNote>();

  /// The note being pointed to (Note B)
  final targetNote = ToOne<NeuralineNote>();

  /// The specific text the user highlighted.
  /// If empty, it's a "simple link" rather than a "contextual reference".
  String? referencedText;

  /// The AppFlowy node ID or internal path to the specific block.
  String? selectionPath;

  @Property(type: PropertyType.date)
  DateTime createdAt;

  NoteReference({
    this.referencedText,
    this.selectionPath,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
}
