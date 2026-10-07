import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';

class AssTraIoUtil {

  static Future<String> saveFile(String filename, String fileContent) async {
    var androidInfo = await DeviceInfoPlugin().androidInfo;
    if (androidInfo.version.sdkInt <=29) {
      var storage = await Permission.storage.status;
      if (storage != PermissionStatus.granted) {
        await Permission.storage.request();
      }
    } else {
      var storage = await Permission.manageExternalStorage.status;
      if (storage != PermissionStatus.granted) {
        await Permission.manageExternalStorage.request();
      }
    }

    File file;
    try {
      String? dir = await FilePicker.getDirectoryPath();
      file = File('$dir/$filename');
      if (await file.exists()) await file.delete();
      await file.writeAsString(fileContent);
    } catch (exception) {
      return "";
    }

    return file.path;
  }

  static Future<File?> pickFile() async {
    var androidInfo = await DeviceInfoPlugin().androidInfo;
    if (androidInfo.version.sdkInt <=29) {
      var storage = await Permission.storage.status;
      if (storage != PermissionStatus.granted) {
        await Permission.storage.request();
      }
    } else {
      var storage = await Permission.manageExternalStorage.status;
      if (storage != PermissionStatus.granted) {
        await Permission.manageExternalStorage.request();
      }
    }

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