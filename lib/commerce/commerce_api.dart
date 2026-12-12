import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../chat/chat_attachment.dart';

class CommerceException implements Exception {
  const CommerceException(
    this.statusCode,
    this.message, {
    this.errors = const {},
  });
  final int statusCode;
  final String message;
  final Map<String, List<String>> errors;
  bool get isUnauthorized => statusCode == 401;
}

abstract interface class CommerceSessionStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

class SecureCommerceSessionStore implements CommerceSessionStore {
  SecureCommerceSessionStore(String scope, {FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage(),
      _key = 'avto.session.v1.${base64Url.encode(utf8.encode(scope))}';
  final FlutterSecureStorage _storage;
  final String _key;
  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String token) => _storage.write(key: _key, value: token);
  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// Private requests are never written to the public catalog cache.
/// Mutations are never automatically retried: callers retain their request UUID.
class CommerceApi extends ChangeNotifier {
  CommerceApi({
    http.Client? client,
    String? baseUrl,
    CommerceSessionStore? sessionStore,
  }) : _client = client ?? http.Client(),
       baseUri = Uri.parse(
         '${(baseUrl ?? const String.fromEnvironment('API_BASE_URL', defaultValue: 'https://platform.buxoroavto.uz/api/v1')).replaceAll(RegExp(r'/+$'), '')}/',
       ) {
    _sessionStore =
        sessionStore ?? SecureCommerceSessionStore(baseUri.toString());
  }

  final http.Client _client;
  final Uri baseUri;
  late final CommerceSessionStore _sessionStore;
  String? _token;
  Map<String, dynamic>? _user;
  bool _disposed = false;
  int _revision = 0;
  Future<void>? _restore;
  Future<void> _storageWrites = Future.value();
  bool restoring = false;
  bool sessionPersistenceFailed = false;

  bool get isAuthenticated => _token != null && userId != null;
  int? get userId => _user?['id'] as int?;
  String? get userName => _user?['name'] as String?;
  String? get userAvatarUrl {
    final value = _user?['avatar_url'];
    if (value is! String || value.trim().isEmpty) return null;
    final uri = Uri.tryParse(value.trim());
    return uri == null ? null : baseUri.resolveUri(uri).toString();
  }

  String? get userEmail => _user?['email'] as String?;
  int get sessionRevision => _revision;

  Future<void> restoreSession() => _restore ??= _restoreSession();

  Future<void> _restoreSession() async {
    final revision = _revision;
    restoring = true;
    _emit();
    try {
      final token = await _sessionStore.read();
      if (!_current(revision) || token == null || token.isEmpty) return;
      final data = await _json('GET', 'me', token: token);
      if (!_current(revision)) return;
      _user = _validUser(data['data'] ?? data);
      _token = token;
      _revision++;
    } on CommerceException catch (error) {
      if (_current(revision) && error.isUnauthorized) {
        await _persist(null);
      }
    } catch (_) {
      // A missing/unavailable secure store leaves the visitor signed out.
    } finally {
      restoring = false;
      _emit();
    }
  }

  Future<void> login({required String email, required String password}) =>
      _authenticate('auth/login', {
        'email': email.trim(),
        'password': password,
        'device_name': 'Avto ${defaultTargetPlatform.name}',
      });

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) => _authenticate('auth/register', {
    'name': name.trim(),
    'email': email.trim(),
    'password': password,
    'password_confirmation': password,
    'device_name': 'Avto ${defaultTargetPlatform.name}',
  });

  Future<void> _authenticate(String path, Map<String, dynamic> body) async {
    final revision = ++_revision;
    _token = null;
    _user = null;
    final clearing = _persist(null);
    _emit();
    await clearing;
    _checkRevision(revision);
    final data = await _json('POST', path, body: body);
    if (!_current(revision)) {
      throw const CommerceException(409, 'Session changed');
    }
    final token = data['token'];
    if (token is! String || token.isEmpty) {
      throw const CommerceException(502, 'Invalid authentication response');
    }
    final user = _validUser(data['user']);
    _token = token;
    _user = user;
    _revision++;
    final authenticatedRevision = _revision;
    final saving = _persist(token);
    _emit();
    await saving;
    _checkRevision(authenticatedRevision);
  }

  Future<void> logout() async {
    final token = _token;
    _token = null;
    _user = null;
    _revision++;
    _restore = null;
    _emit();
    await _persist(null);
    if (token != null) {
      try {
        await _json('POST', 'auth/logout', token: token);
      } catch (_) {
        // Local sign-out completes even when the connection is unavailable.
      }
    }
  }

  /// The authenticated stream carries refresh hints only. Never put a token in a URL.
  Stream<void> chatChanges(Future<void> abort) async* {
    final request =
        http.AbortableRequest(
            'GET',
            baseUri.resolve('me/conversations/stream'),
            abortTrigger: abort,
          )
          ..followRedirects = false
          ..headers.addAll({
            'Accept': 'text/event-stream',
            'Authorization': 'Bearer ${_requireToken()}',
          });
    final response = await _client
        .send(request)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200 ||
        !(response.headers['content-type'] ?? '').startsWith(
          'text/event-stream',
        )) {
      await response.stream.listen(null).cancel();
      return;
    }
    await for (final line
        in response.stream
            .timeout(const Duration(seconds: 45))
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      if (line == 'data: ready' || line == 'data: change') yield null;
    }
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String> query = const {},
  }) => _authorized('GET', path, query: query);
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic> body = const {},
  }) => _authorized('POST', path, body: body);
  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic> body = const {},
  }) => _authorized('PATCH', path, body: body);
  Future<Map<String, dynamic>> delete(
    String path, {
    Map<String, dynamic> body = const {},
  }) => _authorized('DELETE', path, body: body);

  Future<Map<String, dynamic>> _authorized(
    String method,
    String path, {
    Map<String, String> query = const {},
    Map<String, dynamic> body = const {},
  }) async {
    final token = _requireToken();
    final revision = _revision;
    try {
      final response = await _json(
        method,
        path,
        token: token,
        query: query,
        body: body,
      );
      _checkRevision(revision);
      return response;
    } on CommerceException catch (error) {
      await _handleUnauthorized(error, revision);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> multipart(
    String path, {
    required Uint8List bytes,
    required String fileName,
    Map<String, String> fields = const {},
    String field = 'photo',
  }) async {
    final token = _requireToken();
    final revision = _revision;
    if (bytes.isEmpty || bytes.length > ChatAttachment.maxBytes) {
      throw const CommerceException(422, 'Invalid file size');
    }
    final attachment = field == 'attachment';
    if (attachment &&
        !ChatAttachment.validName(fileName, fields['type'] ?? '')) {
      throw const CommerceException(422, 'Unsupported attachment');
    }
    final extension = fileName.split('.').last.toLowerCase();
    final type = attachment
        ? 'octet-stream'
        : switch (extension) {
            'jpg' || 'jpeg' => 'jpeg',
            'png' => 'png',
            'webp' => 'webp',
            _ => throw const CommerceException(422, 'Unsupported photo format'),
          };
    final request = http.MultipartRequest('POST', _uri(path))
      ..followRedirects = false
      ..headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      })
      ..fields.addAll(fields)
      ..files.add(
        http.MultipartFile.fromBytes(
          field,
          bytes,
          filename: attachment ? fileName : 'photo.$extension',
          contentType: MediaType(attachment ? 'application' : 'image', type),
        ),
      );
    try {
      final response = await _send(request);
      _checkRevision(revision);
      return _decode(response);
    } on CommerceException catch (error) {
      await _handleUnauthorized(error, revision);
      rethrow;
    }
  }

  Future<Uint8List> getBytes(String path, {bool attachment = false}) async {
    final token = _requireToken();
    final revision = _revision;
    final request = http.Request('GET', _uri(path))
      ..followRedirects = false
      ..headers.addAll({
        'Accept': attachment
            ? 'application/octet-stream'
            : 'image/jpeg,image/png,image/webp',
        'Authorization': 'Bearer $token',
      });
    try {
      final response = await _send(request);
      _checkRevision(revision);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        _decode(response);
      }
      final type = response.headers['content-type']?.split(';').first;
      final validType = attachment
          ? type == 'application/octet-stream'
          : const {'image/jpeg', 'image/png', 'image/webp'}.contains(type);
      if (!validType || response.bodyBytes.length > ChatAttachment.maxBytes) {
        throw const CommerceException(502, 'Invalid file response');
      }
      return response.bodyBytes;
    } on CommerceException catch (error) {
      await _handleUnauthorized(error, revision);
      rethrow;
    }
  }

  Uri _uri(String path, [Map<String, String> query = const {}]) {
    final uri = baseUri.resolve(path);
    if (uri.origin != baseUri.origin ||
        !uri.path.startsWith(baseUri.path) ||
        uri.userInfo.isNotEmpty ||
        uri.fragment.isNotEmpty) {
      throw const CommerceException(400, 'Invalid API path');
    }
    return query.isEmpty ? uri : uri.replace(queryParameters: query);
  }

  Future<Map<String, dynamic>> _json(
    String method,
    String path, {
    String? token,
    Map<String, String> query = const {},
    Map<String, dynamic> body = const {},
  }) async {
    final request = http.Request(method, _uri(path, query))
      ..followRedirects = false
      ..headers.addAll({
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      });
    if (method != 'GET') {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    return _decode(await _send(request));
  }

  Future<http.Response> _send(http.BaseRequest request) async {
    if (_disposed) throw const CommerceException(409, 'Session closed');
    try {
      return await http.Response.fromStream(
        await _client.send(request).timeout(const Duration(seconds: 20)),
      ).timeout(const Duration(seconds: 30));
    } catch (error) {
      if (error is CommerceException) rethrow;
      throw const CommerceException(0, 'Connection failed');
    }
  }

  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> data = const {};
    try {
      if (response.bodyBytes.isNotEmpty) {
        data =
            jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      }
    } catch (_) {
      throw CommerceException(
        response.statusCode >= 400 ? response.statusCode : 502,
        'Invalid server response',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final rawErrors = data['errors'];
      throw CommerceException(
        response.statusCode,
        data['message'] is String
            ? data['message'] as String
            : 'Request failed',
        errors: rawErrors is Map
            ? {
                for (final entry in rawErrors.entries)
                  if (entry.key is String && entry.value is List)
                    entry.key as String: List<String>.unmodifiable(
                      (entry.value as List).whereType<String>(),
                    ),
              }
            : const {},
      );
    }
    return data;
  }

  static Map<String, dynamic> _validUser(Object? value) {
    if (value is! Map<String, dynamic> ||
        value['id'] is! int ||
        value['name'] is! String) {
      throw const CommerceException(502, 'Invalid user response');
    }
    return value;
  }

  String _requireToken() {
    if (!isAuthenticated || _disposed) {
      throw const CommerceException(401, 'Sign in required');
    }
    return _token!;
  }

  bool _current(int revision) => !_disposed && revision == _revision;
  void _checkRevision(int revision) {
    if (!_current(revision)) {
      throw const CommerceException(409, 'Session changed');
    }
  }

  Future<void> _handleUnauthorized(
    CommerceException error,
    int revision,
  ) async {
    if (error.isUnauthorized && _current(revision)) {
      _token = null;
      _user = null;
      _revision++;
      _restore = null;
      _emit();
      await _persist(null);
    }
  }

  Future<void> _persist(String? token) {
    _storageWrites = _storageWrites.then((_) async {
      try {
        if (token == null) {
          await _sessionStore.clear();
        } else {
          await _sessionStore.write(token);
        }
        sessionPersistenceFailed = false;
      } catch (_) {
        sessionPersistenceFailed = true;
      }
      _emit();
    });
    return _storageWrites;
  }

  Future<void> flush() => _storageWrites;
  void _emit() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    _client.close();
    super.dispose();
  }
}
