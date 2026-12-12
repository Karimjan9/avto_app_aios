import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:avto_market/commerce/commerce_api.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemorySessionStore implements CommerceSessionStore {
  _MemorySessionStore([this.token]);
  String? token;
  final writes = <String?>[];
  int reads = 0;
  Completer<String?>? pendingRead;

  @override
  Future<String?> read() async {
    reads++;
    return pendingRead == null ? token : pendingRead!.future;
  }

  @override
  Future<void> write(String value) async {
    writes.add(value);
    token = value;
  }

  @override
  Future<void> clear() async {
    writes.add(null);
    token = null;
  }
}

const _baseUrl = 'https://market.test/api/v1';
const _requestId = '7cf3e7f8-bc8e-4f0e-9c34-0b4ed705ced9';

Map<String, dynamic> _user([int id = 1]) => {
  'id': id,
  'name': 'Buyer $id',
  'email': 'buyer$id@example.test',
};

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

http.Response _loginResponse([int id = 1]) =>
    _json({'token': 'session-$id', 'user': _user(id)});

Matcher _fails(int status) => throwsA(
  isA<CommerceException>().having(
    (error) => error.statusCode,
    'status',
    status,
  ),
);

CommerceApi _api(
  _MemorySessionStore store,
  Future<http.Response> Function(http.Request) handler,
) {
  final api = CommerceApi(
    baseUrl: _baseUrl,
    sessionStore: store,
    client: MockClient(handler),
  );
  addTearDown(api.dispose);
  return api;
}

Future<void> _login(CommerceApi api, [int id = 1]) =>
    api.login(email: 'buyer$id@example.test', password: 'private-password');

void main() {
  test(
    'restores a stored token only after authenticated account validation',
    () async {
      final store = _MemorySessionStore('stored-session');
      final requests = <http.Request>[];
      final api = _api(store, (request) async {
        requests.add(request);
        expect(request.url.toString(), '$_baseUrl/me');
        expect(request.headers['authorization'], 'Bearer stored-session');
        return _json({'data': _user(8)});
      });

      expect(api.isAuthenticated, false);
      await Future.wait([api.restoreSession(), api.restoreSession()]);
      expect(api.userId, 8);
      expect(api.userName, 'Buyer 8');
      expect(api.userEmail, 'buyer8@example.test');
      expect(api.isAuthenticated, true);
      expect(api.restoring, false);
      expect(store.reads, 1);
      expect(requests, hasLength(1));
    },
  );

  test('expired restored token is removed and does not authenticate', () async {
    final store = _MemorySessionStore('expired-session');
    final api = _api(
      store,
      (_) async => _json({'message': 'Unauthenticated'}, 401),
    );
    await api.restoreSession();
    expect(api.isAuthenticated, false);
    expect(api.userId, isNull);
    expect(store.token, isNull);
    await expectLater(api.get('me/orders'), _fails(401));
  });

  test(
    'login persists a validated session and private requests use its token',
    () async {
      final store = _MemorySessionStore();
      final requests = <http.Request>[];
      final api = _api(store, (request) async {
        requests.add(request);
        if (request.url.path.endsWith('/auth/login')) {
          expect(request.headers.containsKey('authorization'), false);
          expect(jsonDecode(request.body), {
            'email': 'buyer1@example.test',
            'password': 'private-password',
            'device_name': 'Avto ${defaultTargetPlatform.name}',
          });
          return _loginResponse();
        }
        expect(request.headers['authorization'], 'Bearer session-1');
        return _json({'data': []});
      });

      await api.login(
        email: '  buyer1@example.test  ',
        password: 'private-password',
      );
      await api.get('me/orders', query: {'page': '2'});
      expect(store.token, 'session-1');
      expect(api.userId, 1);
      expect(requests.last.url.queryParameters['page'], '2');
    },
  );

  test(
    'failed replacement login clears the previous persisted account',
    () async {
      final store = _MemorySessionStore('prior-session');
      final api = _api(store, (request) async {
        if (request.url.path.endsWith('/me')) return _json({'data': _user(1)});
        return _json({
          'message': 'Credentials are invalid',
          'errors': {
            'email': ['Credentials are invalid'],
          },
        }, 422);
      });
      await api.restoreSession();
      expect(api.isAuthenticated, true);
      await expectLater(_login(api, 2), _fails(422));
      await api.flush();
      expect(api.isAuthenticated, false);
      expect(api.userId, isNull);
      expect(store.token, isNull);
    },
  );

  test(
    'a login listener can sign out without persisting a signed-out token',
    () async {
      final store = _MemorySessionStore();
      final requests = <http.Request>[];
      final api = _api(store, (request) async {
        requests.add(request);
        return request.url.path.endsWith('/auth/login')
            ? _loginResponse()
            : _json({'message': 'Signed out'});
      });
      Future<void>? logout;
      api.addListener(() {
        if (api.isAuthenticated && logout == null) logout = api.logout();
      });

      await expectLater(_login(api), _fails(409));
      await logout;
      await api.flush();
      expect(api.isAuthenticated, false);
      expect(store.token, isNull);
      expect(store.writes.last, isNull);
      final revocations = requests.where(
        (request) => request.url.path.endsWith('/auth/logout'),
      );
      expect(revocations, hasLength(1));
      expect(revocations.single.headers['authorization'], 'Bearer session-1');
    },
  );

  test(
    'a delayed session restore cannot replace a newly signed-in account',
    () async {
      final store = _MemorySessionStore()..pendingRead = Completer<String?>();
      final requests = <http.Request>[];
      final api = _api(store, (request) async {
        requests.add(request);
        return _loginResponse(2);
      });
      final restoring = api.restoreSession();
      await _login(api, 2);
      store.pendingRead!.complete('old-session');
      await restoring;
      expect(api.userId, 2);
      expect(store.token, 'session-2');
      expect(requests, hasLength(1));
      expect(requests.single.url.path, endsWith('/auth/login'));
    },
  );

  test(
    'a superseded login response cannot overwrite the newer account',
    () async {
      final store = _MemorySessionStore();
      final firstStarted = Completer<void>();
      final firstResponse = Completer<http.Response>();
      final api = _api(store, (request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['email'] == 'buyer1@example.test') {
          firstStarted.complete();
          return firstResponse.future;
        }
        return _loginResponse(2);
      });
      final firstLogin = _login(api);
      final oldExpectation = expectLater(firstLogin, _fails(409));
      await firstStarted.future;
      await _login(api, 2);
      firstResponse.complete(_loginResponse());
      await oldExpectation;
      expect(api.userId, 2);
      expect(store.token, 'session-2');
    },
  );

  for (final staleStatus in [200, 401]) {
    test(
      'stale $staleStatus private response cannot affect another account',
      () async {
        final store = _MemorySessionStore();
        final started = Completer<void>();
        final response = Completer<http.Response>();
        final api = _api(store, (request) async {
          if (request.url.path.endsWith('/auth/login')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            return _loginResponse(
              body['email'] == 'buyer2@example.test' ? 2 : 1,
            );
          }
          expect(request.headers['authorization'], 'Bearer session-1');
          started.complete();
          return response.future;
        });
        await _login(api);
        final request = api.get('me/conversations');
        final expectation = expectLater(
          request,
          _fails(staleStatus == 200 ? 409 : 401),
        );
        await started.future;
        await _login(api, 2);
        response.complete(
          _json({
            'data': ['private old account data'],
          }, staleStatus),
        );
        await expectation;
        expect(api.userId, 2);
        expect(api.isAuthenticated, true);
        expect(store.token, 'session-2');
      },
    );
  }

  test(
    'current unauthorized response clears session and blocks further requests',
    () async {
      final store = _MemorySessionStore();
      var count = 0;
      final api = _api(store, (request) async {
        count++;
        if (request.url.path.endsWith('/auth/login')) return _loginResponse();
        return _json({'message': 'Expired'}, 401);
      });
      await _login(api);
      await expectLater(api.get('me/orders'), _fails(401));
      expect(api.isAuthenticated, false);
      expect(store.token, isNull);
      await expectLater(
        api.post('me/conversations', body: {'listing_id': 1}),
        _fails(401),
      );
      expect(count, 2);
    },
  );

  test(
    'private photo URLs cannot send tokens to another origin or API path',
    () async {
      final store = _MemorySessionStore();
      var count = 0;
      final api = _api(store, (_) async {
        count++;
        return _loginResponse();
      });
      await _login(api);
      for (final path in [
        'https://other.test/api/v1/photo',
        '//other.test/api/v1/photo',
        'http://market.test/api/v1/photo',
        '/outside-api/photo',
        '../../photo',
        'https://name@market.test/api/v1/photo',
        'me/photo#fragment',
      ]) {
        await expectLater(api.getBytes(path), _fails(400), reason: path);
      }
      expect(count, 1);
    },
  );

  test(
    'private photos use bearer authorization and reject redirects or nonimages',
    () async {
      final store = _MemorySessionStore();
      final api = _api(store, (request) async {
        if (request.url.path.endsWith('/auth/login')) return _loginResponse();
        expect(request.headers['authorization'], 'Bearer session-1');
        if (request.url.path.endsWith('/redirect')) {
          return http.Response(
            '',
            302,
            headers: {'location': 'https://other.test/photo'},
          );
        }
        if (request.url.path.endsWith('/html')) {
          return http.Response(
            'not an image',
            200,
            headers: {'content-type': 'text/html'},
          );
        }
        return http.Response.bytes(
          [1, 2, 3],
          200,
          headers: {'content-type': 'image/png'},
        );
      });
      await _login(api);
      expect(
        await api.getBytes('/api/v1/me/conversations/1/messages/2/photo'),
        [1, 2, 3],
      );
      await expectLater(api.getBytes('me/redirect'), _fails(302));
      await expectLater(api.getBytes('me/html'), _fails(502));
    },
  );

  test('multipart carries the retry UUID and private photo without original filename', () async {
    final store = _MemorySessionStore();
    http.Request? upload;
    final api = _api(store, (request) async {
      if (request.url.path.endsWith('/auth/login')) return _loginResponse();
      upload = request;
      return _json({
        'data': {'id': 19},
      }, 201);
    });
    await _login(api);
    final result = await api.multipart(
      'me/conversations/1/messages',
      bytes: Uint8List.fromList([1, 2, 3]),
      fileName: 'private-original-name.PNG',
      fields: {'type': 'photo', 'client_request_id': _requestId},
    );
    expect(result['data'], {'id': 19});
    expect(upload!.method, 'POST');
    expect(upload!.headers['authorization'], 'Bearer session-1');
    expect(
      upload!.headers['content-type'],
      startsWith('multipart/form-data; boundary='),
    );
    final body = utf8.decode(upload!.bodyBytes, allowMalformed: true);
    expect(body, contains('name="client_request_id"'));
    expect(body, contains(_requestId));
    expect(body, contains('filename="photo.png"'));
    expect(body, contains('content-type: image/png'));
    expect(body, isNot(contains('private-original-name')));
  });

  test(
    'invalid photo uploads are rejected before reaching the network',
    () async {
      final store = _MemorySessionStore();
      var count = 0;
      final api = _api(store, (_) async {
        count++;
        return _loginResponse();
      });
      await _login(api);
      for (final input in [
        (bytes: Uint8List(0), name: 'empty.jpg'),
        (bytes: Uint8List(8 * 1024 * 1024 + 1), name: 'large.jpg'),
        (bytes: Uint8List.fromList([1]), name: 'unsupported.gif'),
      ]) {
        await expectLater(
          api.multipart(
            'me/conversations/1/messages',
            bytes: input.bytes,
            fileName: input.name,
          ),
          _fails(422),
        );
      }
      expect(count, 1);
    },
  );

  test(
    'uncertain message and order failures are never automatically retried',
    () async {
      final store = _MemorySessionStore();
      final failedRequests = <http.Request>[];
      final api = _api(store, (request) async {
        if (request.url.path.endsWith('/auth/login')) return _loginResponse();
        failedRequests.add(request);
        throw http.ClientException('Connection closed after upload');
      });
      await _login(api);
      await expectLater(
        api.post('me/orders', body: {'client_request_id': _requestId}),
        _fails(0),
      );
      expect(failedRequests, hasLength(1));
      await expectLater(
        api.multipart(
          'me/conversations/1/messages',
          bytes: Uint8List.fromList([1]),
          fileName: 'part.jpg',
          fields: {'type': 'photo', 'client_request_id': _requestId},
        ),
        _fails(0),
      );
      expect(failedRequests, hasLength(2));
      expect(api.isAuthenticated, true);
      expect(store.token, 'session-1');
    },
  );
}
