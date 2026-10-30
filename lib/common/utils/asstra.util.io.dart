import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Export and import go through the system file dialogs, which hand out access to the chosen file only:
/// no storage permission is needed (and none is requested).
class AssTraIoUtil {

  /// Lets the user choose where to save the file, returns where it was saved, "" if the user cancelled or saving failed.
  static Future<String> saveFile(String filename, String fileContent) async {
    try {
      Uri? saved = await FilePicker.saveFile(fileName: filename,
                                             bytes: Uint8List.fromList(utf8.encode(fileContent)),
                                             mimeType: 'text/plain');
      return saved?.toString() ?? "";
    } catch (exception) {
      return "";
    }
  }

  static Future<File?> pickFile() async {
    // the picker copies the chosen file into the app cache and may reuse a stale copy of the same name
    await FilePicker.clearTemporaryFiles();
    PlatformFile? picked = await FilePicker.pickFile(type: FileType.any, dialogTitle: 'Pick import file');
    String? path = picked?.path;
    if (path != null) return File(path);
    return null;
  }

  static Future<void> clearPickedFiles(File pickedFile) async {
    try {
      if (await pickedFile.exists()) await pickedFile.delete();
      await FilePicker.clearTemporaryFiles();
    } catch (exception) {
      // cleanup is best effort only
    }
  }

}
