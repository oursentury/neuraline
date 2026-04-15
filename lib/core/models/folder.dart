import 'package:objectbox/objectbox.dart';
import 'note.dart';

@Entity()
class NeuralineFolder {
  @Id()
  int id = 0;

  @Index()
  String name;

  /// Optional: Use for spatial grouping later
  String? colorHex;

  /// Backlink: This tells ObjectBox to find all notes
  /// where the 'folder' property points to THIS folder.
  @Backlink('folder')
  final notes = ToMany<NeuralineNote>();

  NeuralineFolder({required this.name, this.colorHex});
}
