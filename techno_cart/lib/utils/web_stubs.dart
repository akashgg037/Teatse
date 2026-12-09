// A stub file to replace dart:html on non-web platforms.
// This allows the app to compile on Android/iOS without crashing.
// On mobile, all these functions are no-ops.

class _StyleStub {
  String display = '';
}

class AnchorElement {
  String href = '';
  String download = '';
  String target = '';
  String rel = '';
  final _StyleStub style = _StyleStub();

  AnchorElement({this.href = ''});

  void setAttribute(String name, String value) {}
  void click() {}
  void remove() {}
}

class Blob {
  Blob(List<dynamic> blobParts, [String? type]);
}

class Url {
  static String createObjectUrlFromBlob(Blob blob) => '';
  static void revokeObjectUrl(String url) {}
}

class _EventSubscription {
  void listen(Function(dynamic) callback) {}
}

class FileUploadInputElement {
  String accept = '';
  bool multiple = false;
  dynamic files;
  _EventSubscription get onChange => _EventSubscription();
  void click() {}
}

class FileReader {
  dynamic result;
  _EventSubscription get onLoadEnd => _EventSubscription();
  _EventSubscription get onLoad => _EventSubscription();
  void readAsArrayBuffer(dynamic file) {}
  void readAsDataUrl(dynamic file) {}
  void readAsText(dynamic file) {}
}

final window = _Window();

class _Window {
  void open(String url, String name, [String? features]) {
    // No-op on mobile
  }
}

final document = _Document();

class _Document {
  final body = _Body();
}

class _Body {
  void append(dynamic e) {}
}
