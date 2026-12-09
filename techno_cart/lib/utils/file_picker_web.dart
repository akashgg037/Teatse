import 'dart:async';
import 'dart:html' as html;

Future<String?> pickFileName() async {
  final completer = Completer<String?>();
  final uploadInput = html.FileUploadInputElement();
  uploadInput.accept = '.pdf,.png,.jpg,.jpeg';
  uploadInput.click();
  
  uploadInput.onChange.listen((e) {
    final files = uploadInput.files;
    if (files != null && files.isNotEmpty) {
      completer.complete(files.first.name);
    } else {
      completer.complete(null);
    }
  });
  

  
  return completer.future;
}

Future<Map<String, String>?> pickFileData() async {
  final completer = Completer<Map<String, String>?>();
  final uploadInput = html.FileUploadInputElement();
  uploadInput.accept = '.pdf,.png,.jpg,.jpeg';
  uploadInput.click();
  
  uploadInput.onChange.listen((e) {
    final files = uploadInput.files;
    if (files != null && files.isNotEmpty) {
      final file = files.first;
      final reader = html.FileReader();
      reader.readAsDataUrl(file);
      reader.onLoadEnd.listen((loadEndEvent) {
        final String base64 = reader.result as String;
        completer.complete({
          'name': file.name,
          'base64': base64,
        });
      });
    } else {
      completer.complete(null);
    }
  });
  

  
  return completer.future;
}

Future<Map<String, dynamic>?> pickFileBytes() async {
  final completer = Completer<Map<String, dynamic>?>();
  final uploadInput = html.FileUploadInputElement();
  uploadInput.accept = '.pdf,.png,.jpg,.jpeg';
  uploadInput.click();

  uploadInput.onChange.listen((e) {
    final files = uploadInput.files;
    if (files != null && files.isNotEmpty) {
      final file = files.first;
      final reader = html.FileReader();
      reader.readAsArrayBuffer(file);
      reader.onLoadEnd.listen((loadEndEvent) {
        completer.complete({
          'name': file.name,
          'bytes': reader.result as List<int>,
        });
      });
    } else {
      completer.complete(null);
    }
  });

  return completer.future;
}

Future<Map<String, String>?> pickImageFileData() async {
  final completer = Completer<Map<String, String>?>();
  final uploadInput = html.FileUploadInputElement();
  uploadInput.accept = 'image/png,image/jpeg,image/webp,image/jpg,.png,.jpg,.jpeg,.webp';
  uploadInput.click();

  uploadInput.onChange.listen((e) {
    final files = uploadInput.files;
    if (files != null && files.isNotEmpty) {
      final file = files.first;
      final reader = html.FileReader();
      reader.readAsDataUrl(file);
      reader.onLoadEnd.listen((loadEndEvent) {
        final String base64 = reader.result as String;
        completer.complete({
          'name': file.name,
          'base64': base64,
        });
      });
    } else {
      completer.complete(null);
    }
  });

  return completer.future;
}

Future<Map<String, dynamic>?> pickExcelFileBytes() async {
  final completer = Completer<Map<String, dynamic>?>();
  final uploadInput = html.FileUploadInputElement();
  uploadInput.accept = '.xls,.xlsx,application/vnd.ms-excel,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
  uploadInput.click();

  uploadInput.onChange.listen((e) {
    final files = uploadInput.files;
    if (files != null && files.isNotEmpty) {
      final file = files.first;
      final reader = html.FileReader();
      reader.readAsArrayBuffer(file);
      reader.onLoadEnd.listen((loadEndEvent) {
        completer.complete({
          'name': file.name,
          'bytes': reader.result as List<int>,
        });
      });
    } else {
      completer.complete(null);
    }
  });

  return completer.future;
}

