import 'dart:convert';
import 'dart:typed_data';

enum ChatFileProblem { format, size }

class ChatAttachment {
  const ChatAttachment._(
    this.type,
    this.name,
    this.size, {
    this.bytes,
    this.url,
  });

  static const maxBytes = 8 * 1024 * 1024;
  static const extensions = {
    'audio': ['mp3', 'm4a', 'aac', 'wav', 'ogg', 'opus', 'flac'],
    'video': ['mp4', 'm4v', 'mov', 'webm'],
    'file': [
      'pdf',
      'txt',
      'csv',
      'zip',
      'doc',
      'xls',
      'ppt',
      'docx',
      'xlsx',
      'pptx',
    ],
  };
  final String type, name;
  final int size;
  final Uint8List? bytes;
  final String? url;

  static bool validName(String name, String type) =>
      name.contains('.') &&
      !name.startsWith('.') &&
      name.trim() == name &&
      utf8.encode(name).length <= 220 &&
      !RegExp(r'[\x00-\x1f\x7f<>:"/\\|?*\u202a-\u202e\u2066-\u2069]')
          .hasMatch(name) &&
      (extensions[type]?.contains(name.split('.').last.toLowerCase()) ?? false);

  factory ChatAttachment.local(String type, String name, Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxBytes) throw ChatFileProblem.size;
    if (type != 'photo' && !validName(name, type)) throw ChatFileProblem.format;
    return ChatAttachment._(type, name, bytes.length, bytes: bytes);
  }

  static ChatAttachment? fromJson(String type, Object? data) {
    if (data is! Map) return null;
    final name = data['name'], size = data['bytes'], url = data['url'];
    if (name is! String ||
        !validName(name, type) ||
        size is! int ||
        size <= 0 ||
        size > maxBytes ||
        url is! String ||
        url.isEmpty) {
      return null;
    }
    return ChatAttachment._(type, name, size, url: url);
  }

  String get sizeLabel => size >= 1024 * 1024
      ? '${(size / 1024 / 1024).toStringAsFixed(1)} MB'
      : '${(size / 1024).ceil()} KB';
}
