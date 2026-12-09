import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

Future<String?> pickFileName() async {
  try {
    final files = await FilePickerPlatform.instance.pickFiles(
      type: FileType.any,
    );
    if (files != null && files.isNotEmpty) {
      return files.first.name;
    }
  } catch (e) {
    print('Error in mobile pickFileName: $e');
  }
  return null;
}

Future<Map<String, String>?> pickFileData() async {
  try {
    final files = await FilePickerPlatform.instance.pickFiles(
      type: FileType.any,
    );
    if (files != null && files.isNotEmpty) {
      final file = files.first;
      if (file.path != null) {
        final bytes = await File(file.path!).readAsBytes();
        final ext = file.name.split('.').last.toLowerCase();
        final mime = (ext == 'pdf') ? 'application/pdf' : 'image/$ext';
        final base64 = 'data:$mime;base64,${base64Encode(bytes)}';
        return {
          'name': file.name,
          'base64': base64,
        };
      }
    }
  } catch (e) {
    print('Error in mobile pickFileData: $e');
  }
  return null;
}

Future<Map<String, dynamic>?> pickFileBytes() async {
  print('📸 [FILE_PICKER_STUB] pickFileBytes called on mobile platform');
  // 1. Try ImagePicker gallery first (smooth and reliable on modern Android & iOS)
  try {
    final picker = ImagePicker();
    final photo = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (photo != null) {
      print('📸 [FILE_PICKER_STUB] Selected image: ${photo.name}');
      final bytes = await photo.readAsBytes();
      return {
        'name': photo.name,
        'bytes': bytes.toList(),
      };
    }
  } catch (e) {
    print('⚠️ [FILE_PICKER_STUB] ImagePicker gallery error: $e, falling back to FilePicker...');
  }

  // 2. Fallback to FilePicker
  try {
    final files = await FilePickerPlatform.instance.pickFiles(
      type: FileType.any,
    );
    if (files != null && files.isNotEmpty) {
      final file = files.first;
      if (file.path != null) {
        print('📸 [FILE_PICKER_STUB] Selected file: ${file.name}');
        final bytes = await File(file.path!).readAsBytes();
        return {
          'name': file.name,
          'bytes': bytes.toList(),
        };
      }
    }
  } catch (e) {
    print('❌ [FILE_PICKER_STUB] FilePicker error: $e');
  }

  return null;
}

Future<Map<String, String>?> pickImageFileData() async {
  try {
    final picker = ImagePicker();
    final photo = await picker.pickImage(source: ImageSource.gallery, imageQuality: 90);
    if (photo != null) {
      final bytes = await photo.readAsBytes();
      final ext = photo.name.split('.').last.toLowerCase();
      final mime = 'image/$ext';
      final base64 = 'data:$mime;base64,${base64Encode(bytes)}';
      return {
        'name': photo.name,
        'base64': base64,
      };
    }
  } catch (e) {
    print('Error in mobile pickImageFileData: $e');
  }
  return null;
}

Future<Map<String, dynamic>?> pickExcelFileBytes() async {
  try {
    final files = await FilePickerPlatform.instance.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xls', 'xlsx'],
    );
    if (files != null && files.isNotEmpty) {
      final file = files.first;
      if (file.path != null) {
        final bytes = await File(file.path!).readAsBytes();
        return {
          'name': file.name,
          'bytes': bytes.toList(),
        };
      }
    }
  } catch (e) {
    print('Error in pickExcelFileBytes: $e');
  }
  return null;
}

