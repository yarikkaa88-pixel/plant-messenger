import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

/// Файл, выбранный пользователем, в виде байтов.
///
/// На вебе у выбранного файла нет пути в файловой системе, поэтому
/// `MultipartFile.fromPath` там не работает. Мобильные экраны продолжают
/// передавать `File`, а веб — этот класс.
class PickedMedia {
  const PickedMedia({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  static Future<PickedMedia?> fromXFile(XFile file) async {
    final bytes = await file.readAsBytes();
    return PickedMedia(name: file.name, bytes: bytes);
  }

  static PickedMedia? fromPlatformFile(PlatformFile file) {
    final bytes = file.bytes;
    if (bytes == null) return null;
    return PickedMedia(name: file.name, bytes: bytes);
  }
}
