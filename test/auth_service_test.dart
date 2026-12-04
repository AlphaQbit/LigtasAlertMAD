import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ligtasalert/services/auth_service.dart';
import 'package:ligtasalert/services/token_store.dart';

/// A TokenStore that throws on read to simulate storage failures.
class ThrowingTokenStore implements TokenStore {
  @override
  Future<String?> read() async => throw Exception('Storage read failed');

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> clear() async {}

  @override
  Future<bool> readSignOutPending() async =>
      throw Exception('Storage read failed');

  @override
  Future<void> writeSignOutPending(bool pending) async =>
      throw Exception('Storage write failed');
}

/// A TokenStore whose writes fail, so a failed persist can be observed.
class FailingWriteStore implements TokenStore {
  String? value;
  bool signOutPending = false;
  int writeCalls = 0;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String token) async {
    writeCalls++;
    throw Exception('Storage write failed');
  }

  @override
  Future<void> clear() async => value = null;

  @override
  Future<bool> readSignOutPending() async => signOutPending;

  @override
  Future<void> writeSignOutPending(bool pending) async =>
      signOutPending = pending;
}

/// A TokenStore whose writes finish late, so an early return can be observed.
class SlowWriteStore implements TokenStore {
  String? value;
  bool writeCompleted = false;
  bool signOutPending = false;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String token) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    value = token;
    writeCompleted = true;
  }

  @override
  Future<void> clear() async => value = null;

  @override
  Future<bool> readSignOutPending() async => signOutPending;

  @override
  Future<void> writeSignOutPending(bool pending) async =>
      signOutPending = pending;
}

/// A TokenStore whose removal fails, so cleanup errors can be observed.
class FailingClearStore implements TokenStore {
  String? value;
  bool signOutPending = false;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String token) async => value = token;

  @override
  Future<void> clear() async => throw Exception('Storage clear failed');

  @override
  Future<bool> readSignOutPending() async => signOutPending;

  @override
  Future<void> writeSignOutPending(bool pending) async =>
      signOutPending = pending;
}

/// A store on which neither the token removal nor the sign-out marker can be
/// written: the worst case the app can face.
class UnblockableStore implements TokenStore {
  String? value;
  bool signOutPending = false;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String token) async => value = token;

  @override
  Future<void> clear() async => throw Exception('Storage clear failed');

  @override
  Future<bool> readSignOutPending() async => signOutPending;

  @override
  Future<void> writeSignOutPending(bool pending) async {
    if (pending) throw Exception('Storage write failed');
    signOutPending = false;
  }
}

/// A store whose token removal works but whose marker cannot be written.
class MarkerWriteFailingStore implements TokenStore {
  String? value;
  bool signOutPending = false;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String token) async => value = token;

  @override
  Future<void> clear() async => value = null;

  @override
  Future<bool> readSignOutPending() async => signOutPending;

  @override
  Future<void> writeSignOutPending(bool pending) async =>
      throw Exception('Storage write failed');
}

/// A store whose token removal works but whose marker cannot be cleared.
class StickyMarkerStore implements TokenStore {
  String? value;
  bool signOutPending = false;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String token) async => value = token;

  @override
  Future<void> clear() async => value = null;

  @override
  Future<bool> readSignOutPending() async => signOutPending;

  @override
  Future<void> writeSignOutPending(bool pending) async {
    if (!pending) throw Exception('Storage write failed');
    signOutPending = true;
  }
}

/// Builds an AuthService wired to a fake backend and a token store.
({AuthService auth, TokenStore store, List<String> calls}) build({
  required Future<http.Response> Function(http.Request request) handler,
  TokenStore? store,
}) {
  final calls = <String>[];
  final client = MockClient((request) async {
    calls.add('${request.method} ${request.url.path}');
    return handler(request);
  });

  // One store instance shared by the service and the assertions. Building two
  // would make every stored-token read come back null.
  final resolvedStore = store ?? MemoryTokenStore();

  return (
    auth: AuthService(
      baseUrl: 'http://localhost:8000',
      client: client,
      store: resolvedStore,
      // Never really wait in tests.
      pollInterval: Duration.zero,
      maxPolls: 3,
    ),
    store: resolvedStore,
    calls: calls,
  );
}

Future<http.Response> json(Map<String, dynamic> body, [int status = 200]) async =>
    http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );

/// A 200 response with a JSON body, for cases that need the response itself
/// rather than a future of one.
http.Response okJson(Map<String, dynamic> body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json'},
    );

void main() {
  group('token persistence', () {
    test('login stores the token for the next launch', () async {
      final built = build(
        handler: (_) => json({
          'token': '1|abc',
          'user': {'id': 1, 'name': 'Kyla', 'email': 'kyla@example.com'},
        }),
      );

      await built.auth.login('kyla@example.com', 'secret123');

      expect(await built.store.read(), '1|abc');
    });

    test('register and Microsoft sign-in store the token too', () async {
      final register = build(
        handler: (_) => json({
          'token': '1|reg',
          'user': {'id': 2, 'name': 'Kyla', 'email': 'k@example.com'},
        }),
      );
      await register.auth.register('Kyla', 'k@example.com', 'secret123');
      expect(await register.store.read(), '1|reg');

      final microsoft = build(
        handler: (request) {
          if (request.url.path.endsWith('/start')) {
            return json({'url': 'https://login.example', 'state': 's1'});
          }
          return json({
            'token': '1|ms',
            'user': {'id': 3, 'name': 'Kyla', 'email': 'm@example.com'},
          });
        },
      );
      final start = await microsoft.auth.microsoftStart();
      await microsoft.auth.microsoftFinish(start.state);
      expect(await microsoft.store.read(), '1|ms');
    });

    test('a stored token is verified against the backend on startup', () async {
      final store = MemoryTokenStore('1|saved');
      final built = build(
        store: store,
        handler: (_) => json({
          'user': {'id': 1, 'name': 'Kyla', 'email': 'kyla@example.com'},
        }),
      );

      final user = await built.auth.restoreSession();

      expect(user?.email, 'kyla@example.com');
      expect(built.auth.isSignedIn, isTrue);
      expect(built.calls, contains('GET /api/auth/me'));
    });

    test('a revoked token drops back to signed out and is cleared', () async {
      final store = MemoryTokenStore('1|stale');
      final built = build(
        store: store,
        handler: (_) => json({'message': 'Unauthenticated.'}, 401),
      );

      final user = await built.auth.restoreSession();

      expect(user, isNull);
      expect(built.auth.isSignedIn, isFalse);
      expect(await store.read(), isNull);
    });

    test('no stored token means nothing to restore', () async {
      final built = build(
        handler: (_) => json({'message': 'should not be called'}),
      );

      expect(await built.auth.restoreSession(), isNull);
      expect(built.auth.isSignedIn, isFalse);
      expect(built.calls, isEmpty);
    });

    test('restoreSession handles storage read failure', () async {
      final built = build(
        store: ThrowingTokenStore(),
        handler: (_) => json({'message': 'should not be called'}),
      );

      expect(await built.auth.restoreSession(), isNull);
      expect(built.auth.isSignedIn, isFalse);
    });

    test('restoreSession handles valid stored token', () async {
      final store = MemoryTokenStore('1|valid');
      final built = build(
        store: store,
        handler: (_) => json({
          'user': {'id': 1, 'name': 'Kyla', 'email': 'kyla@example.com'},
        }),
      );

      final user = await built.auth.restoreSession();

      expect(user, isNotNull);
      expect(user!.email, 'kyla@example.com');
      expect(built.auth.isSignedIn, isTrue);
    });

    test('restoreSession handles revoked token (401)', () async {
      final store = MemoryTokenStore('1|revoked');
      final built = build(
        store: store,
        handler: (_) => json({'message': 'Unauthorized.'}, 401),
      );

      final user = await built.auth.restoreSession();

      expect(user, isNull);
      expect(built.auth.isSignedIn, isFalse);
      expect(await built.store.read(), isNull);
    });

    test('restoreSession preserves the token on network failure', () async {
      final store = MemoryTokenStore('1|network');
      final built = build(
        store: store,
        handler: (_) => throw http.ClientException('Network unreachable'),
      );

      final user = await built.auth.restoreSession();

      expect(user, isNull);
      expect(built.auth.isSignedIn, isFalse);
      expect(await built.store.read(), '1|network');
    });

    test('restoreSession handles malformed JSON response', () async {
      final store = MemoryTokenStore('1|malformed');
      final built = build(
        store: store,
        handler: (_) async => http.Response('not json', 200),
      );

      final user = await built.auth.restoreSession();

      expect(user, isNull);
      expect(built.auth.isSignedIn, isFalse);
      expect(await built.store.read(), '1|malformed');
    });

    for (final status in [401, 403]) {
      test('restoreSession clears a confirmed $status token', () async {
        final store = MemoryTokenStore('1|invalid');
        final built = build(
          store: store,
          handler: (_) => json({'message': 'Denied'}, status),
        );
        expect(await built.auth.restoreSession(), isNull);
        expect(built.auth.token, isNull);
        expect(await store.read(), isNull);
      });
    }

    for (final (label, error) in [
      ('timeout', TimeoutException('timed out')),
      ('unexpected transport error', Exception('transport failed')),
      ('internal error', StateError('internal failure')),
    ]) {
      test('restoreSession preserves credentials after $label', () async {
        final store = MemoryTokenStore('1|saved');
        final built = build(store: store, handler: (_) async => throw error);
        expect(await built.auth.restoreSession(), isNull);
        expect(built.auth.isSignedIn, isFalse);
        expect(built.auth.token, isNull);
        expect(await store.read(), '1|saved');
      });
    }

    test('a preserved token can be verified on a later restore', () async {
      final store = MemoryTokenStore('1|saved');
      var offline = true;
      final built = build(store: store, handler: (_) {
        if (offline) throw http.ClientException('offline');
        return json({
          'user': {'id': 1, 'name': 'Kyla', 'email': 'kyla@example.com'},
        });
      });
      expect(await built.auth.restoreSession(), isNull);
      offline = false;
      expect((await built.auth.restoreSession())?.id, 1);
      expect(built.auth.token, '1|saved');
    });

    test('a server error is not proof of an invalid token', () async {
      final store = MemoryTokenStore('1|saved');
      final built = build(
        store: store,
        handler: (_) => json({'message': 'Unavailable'}, 503),
      );
      expect(await built.auth.restoreSession(), isNull);
      expect(built.auth.isSignedIn, isFalse);
      expect(await store.read(), '1|saved');
    });

    test('logout clears the stored token', () async {
      final store = MemoryTokenStore('1|abc');
      final built = build(
        store: store,
        handler: (_) => json({'message': 'Signed out.'}),
      );

      await built.auth.logout();

      expect(await store.read(), isNull);
      expect(built.auth.isSignedIn, isFalse);
    });

    test('logout clears local state even when server returns 401', () async {
      final store = MemoryTokenStore('1|abc');
      final built = build(
        store: store,
        handler: (_) => json({'message': 'Unauthorized.'}, 401),
      );

      await built.auth.logout();

      expect(await store.read(), isNull);
      expect(built.auth.isSignedIn, isFalse);
    });

    test('logout clears local state even when server returns 404', () async {
      final store = MemoryTokenStore('1|abc');
      final built = build(
        store: store,
        handler: (_) => json({'message': 'Not found.'}, 404),
      );

      await built.auth.logout();

      expect(await store.read(), isNull);
      expect(built.auth.isSignedIn, isFalse);
    });

    test('logout clears local state even when server returns 500', () async {
      final store = MemoryTokenStore('1|abc');
      final built = build(
        store: store,
        handler: (_) => json({'message': 'Server error.'}, 500),
      );

      await built.auth.logout();

      expect(await store.read(), isNull);
      expect(built.auth.isSignedIn, isFalse);
    });

    test('logout clears local state on network error', () async {
      final store = MemoryTokenStore('1|abc');
      final built = build(
        store: store,
        handler: (_) => throw http.ClientException('Network error'),
      );

      await built.auth.logout();

      expect(await store.read(), isNull);
      expect(built.auth.isSignedIn, isFalse);
    });

    test('logout clears local state on timeout', () async {
      final store = MemoryTokenStore('1|abc');
      final built = build(
        store: store,
        handler: (_) async {
          await Future.delayed(const Duration(hours: 1));
          return json({'message': 'OK'});
        },
      );

      await built.auth.logout();

      expect(await store.read(), isNull);
      expect(built.auth.isSignedIn, isFalse);
    });
  });

  group('malformed successful responses', () {
    for (final (label, response) in [
      ('missing token', okJson({'user': {'id': 1, 'name': 'K', 'email': 'k@x.com'}})),
      ('empty token', okJson({'token': '', 'user': {'id': 1, 'name': 'K', 'email': 'k@x.com'}})),
      ('missing user', okJson({'token': '1|abc'})),
      ('user is not an object', okJson({'token': '1|abc', 'user': 'Kyla'})),
      ('user id is missing', okJson({'token': '1|abc', 'user': {'name': 'K', 'email': 'k@x.com'}})),
      ('user id is not a number', okJson({'token': '1|abc', 'user': {'id': 'one', 'name': 'K', 'email': 'k@x.com'}})),
      ('response is a JSON array', http.Response('[1,2]', 200)),
      ('response is not JSON', http.Response('not json', 200)),
      ('response is empty', http.Response('', 200)),
    ]) {
      test('login rejects a response with $label', () async {
        final built = build(handler: (_) async => response);

        await expectLater(
          built.auth.login('kyla@example.com', 'secret123'),
          throwsA(isA<AuthException>()),
        );
      });

      test('a response with $label does not authenticate the service', () async {
        final built = build(handler: (_) async => response);

        await expectLater(
          built.auth.login('kyla@example.com', 'secret123'),
          throwsA(isA<AuthException>()),
        );
        expect(built.auth.isSignedIn, isFalse);
        expect(built.auth.token, isNull);
        expect(await built.store.read(), isNull);
      });
    }

    test('a malformed response never leaks the raw body', () async {
      final built = build(
        handler: (_) async => http.Response(
            '{"token":"1|secret","user":{"id":"one"}}', 200),
      );

      await expectLater(
        built.auth.login('kyla@example.com', 'secret123'),
        throwsA(isA<AuthException>().having(
          (e) => e.message,
          'message',
          allOf(
            isNot(contains('secret')),
            isNot(contains('kyla@example.com')),
            isNot(contains('one')),
          ),
        )),
      );
    });

    test('a valid response still authenticates', () async {
      final built = build(
        handler: (_) async => json({
          'token': '1|abc',
          'user': {'id': 1, 'name': 'Kyla', 'email': 'kyla@example.com'},
        }),
      );

      final result = await built.auth.login('kyla@example.com', 'secret123');

      expect(result.token, '1|abc');
      expect(result.user.email, 'kyla@example.com');
      expect(built.auth.isSignedIn, isTrue);
    });
  });

  group('timeouts', () {
    test('a login timeout becomes an AuthException', () async {
      final built = build(handler: (_) async {
        await Future<void>.delayed(const Duration(minutes: 5));
        return json({'message': 'never reached'});
      });

      await expectLater(
        built.auth.login('kyla@example.com', 'secret123'),
        throwsA(isA<AuthException>().having(
          (e) => e.message,
          'message',
          contains('time'),
        )),
      );
      expect(built.auth.isSignedIn, isFalse);
    });

    test('a registration timeout becomes an AuthException', () async {
      final built = build(handler: (_) async {
        await Future<void>.delayed(const Duration(minutes: 5));
        return json({'message': 'never reached'});
      });

      await expectLater(
        built.auth.register('Kyla', 'kyla@example.com', 'secret123'),
        throwsA(isA<AuthException>().having(
          (e) => e.message,
          'message',
          contains('time'),
        )),
      );
      expect(built.auth.isSignedIn, isFalse);
    });

    test('a microsoft start timeout becomes an AuthException', () async {
      final built = build(handler: (_) async {
        await Future<void>.delayed(const Duration(minutes: 5));
        return json({'message': 'never reached'});
      });

      await expectLater(
        built.auth.microsoftStart(),
        throwsA(isA<AuthException>()),
      );
    });

    test('a microsoft finish timeout becomes an AuthException', () async {
      final built = build(handler: (_) async {
        await Future<void>.delayed(const Duration(minutes: 5));
        return json({'message': 'never reached'});
      });

      await expectLater(
        built.auth.microsoftFinish('state123'),
        throwsA(isA<AuthException>().having(
          (e) => e.message,
          'message',
          contains('time'),
        )),
      );
      expect(built.auth.isSignedIn, isFalse);
    });

    test('a network failure still becomes a connection AuthException', () async {
      final built = build(
          handler: (_) => throw http.ClientException('Network unreachable'));

      await expectLater(
        built.auth.login('kyla@example.com', 'secret123'),
        throwsA(isA<AuthException>().having(
          (e) => e.message,
          'message',
          contains('Cannot reach'),
        )),
      );
    });
  });

  group('token persistence failures', () {
    test('a failed token write fails the sign-in', () async {
      final store = FailingWriteStore();
      final built = build(
        store: store,
        handler: (_) async => json({
          'token': '1|abc',
          'user': {'id': 1, 'name': 'Kyla', 'email': 'kyla@example.com'},
        }),
      );

      await expectLater(
        built.auth.login('kyla@example.com', 'secret123'),
        throwsA(isA<AuthException>()),
      );
      expect(store.writeCalls, 1);
      expect(built.auth.isSignedIn, isFalse,
          reason: 'a failed persist must not leave the service signed in');
      expect(built.auth.token, isNull);
    });

    test('a failed token write does not leak the token in the message', () async {
      final built = build(
        store: FailingWriteStore(),
        handler: (_) async => json({
          'token': '1|supersecret',
          'user': {'id': 1, 'name': 'Kyla', 'email': 'kyla@example.com'},
        }),
      );

      await expectLater(
        built.auth.login('kyla@example.com', 'secret123'),
        throwsA(isA<AuthException>().having(
          (e) => e.message,
          'message',
          isNot(contains('supersecret')),
        )),
      );
    });

    test('login does not return before the token write completes', () async {
      final store = SlowWriteStore();
      final built = build(
        store: store,
        handler: (_) async => json({
          'token': '1|abc',
          'user': {'id': 1, 'name': 'Kyla', 'email': 'kyla@example.com'},
        }),
      );

      await built.auth.login('kyla@example.com', 'secret123');

      expect(store.writeCompleted, isTrue,
          reason: 'sign-in must not be reported before the token is stored');
      expect(await store.read(), '1|abc');
    });
  });

  group('token cleanup failures', () {
    test('logout still revokes the token on the server when clearing fails',
        () async {
      final store = FailingClearStore();
      var revocationCalls = 0;
      final built = build(
        store: store,
        handler: (request) async {
          if (request.url.path.endsWith('/logout')) revocationCalls++;
          return json({
            'token': '1|abc',
            'user': {'id': 1, 'name': 'Kyla', 'email': 'kyla@example.com'},
          });
        },
      );
      await built.auth.login('kyla@example.com', 'secret123');

      await expectLater(
        built.auth.logout(),
        throwsA(isA<AuthException>()),
        reason: 'a credential that is still on the device must not be '
            'reported as a clean sign-out',
      );
      expect(revocationCalls, 1,
          reason: 'the server-side revocation must still be attempted');
      expect(built.auth.isSignedIn, isFalse);
    });

    test('a failed token removal during logout is reported without leaking the token',
        () async {
      final store = FailingClearStore()..value = '1|abc';
      final built = build(
        store: store,
        handler: (_) async => json({'message': 'Signed out.'}),
      );

      await expectLater(
        built.auth.logout(),
        throwsA(isA<AuthException>().having(
          (e) => e.message,
          'message',
          allOf(isNot(contains('1|abc')), contains('could not remove')),
        )),
      );
      expect(built.auth.isSignedIn, isFalse);
    });

    test('a failed token removal during restore returns no session', () async {
      final store = FailingClearStore()..value = '1|stored';
      final built = build(
        store: store,
        handler: (_) async => json({'message': 'Unauthorized.'}),
      );

      final user = await built.auth.restoreSession();

      expect(user, isNull);
      expect(built.auth.isSignedIn, isFalse);
    });

    test('a failed token removal during restore does not escape', () async {
      final store = FailingClearStore()..value = '1|stored';
      final built = build(
        store: store,
        handler: (_) async => json({'message': 'Unauthorized.'}),
      );

      await expectLater(
        built.auth.restoreSession(),
        completes,
        reason: 'a storage failure must not escape as a raw exception');
    });
  });

  group('sign-out intent', () {
    Future<http.Response> okAuth(http.Request request) async {
      if (request.url.path.endsWith('/logout')) {
        return json({'message': 'Signed out.'});
      }
      return json({
        'token': '1|abc',
        'user': {'id': 1, 'name': 'Kyla', 'email': 'kyla@example.com'},
      });
    }

    test('a successful sign-out removes the token and the marker', () async {
      final store = MemoryTokenStore();
      final built = build(store: store, handler: okAuth);

      await built.auth.login('kyla@example.com', 'secret123');
      await built.auth.logout();

      expect(await store.read(), isNull);
      expect(store.signOutPending, isFalse);
      expect(built.auth.isSignedIn, isFalse);
    });

    test('a failed removal keeps the marker that blocks the next restore',
        () async {
      final store = FailingClearStore();
      final built = build(store: store, handler: okAuth);

      await built.auth.login('kyla@example.com', 'secret123');
      await expectLater(
        built.auth.logout(),
        throwsA(isA<AuthException>().having(
          (e) => e.message,
          'message',
          contains('not be restored'),
        )),
      );

      expect(store.signOutPending, isTrue,
          reason: 'the sign-out intent must survive a failed removal');
      expect(await store.read(), '1|abc',
          reason: 'the token could not be removed');
    });

    test('local removal and server revocation can both fail', () async {
      final store = FailingClearStore();
      var revocations = 0;
      final built = build(store: store, handler: (request) async {
        if (request.url.path.endsWith('/logout')) {
          revocations++;
          throw http.ClientException('Server unreachable');
        }
        return okAuth(request);
      });

      await built.auth.login('kyla@example.com', 'secret123');
      await expectLater(built.auth.logout(), throwsA(isA<AuthException>()));

      expect(revocations, 1,
          reason: 'the server-side revocation must still be attempted');
      expect(store.signOutPending, isTrue);
      expect(await store.read(), '1|abc');
    });

    test('the warning is honest when the removal and the marker both fail',
        () async {
      final store = UnblockableStore();
      final built = build(store: store, handler: okAuth);

      await built.auth.login('kyla@example.com', 'secret123');
      await expectLater(
        built.auth.logout(),
        throwsA(isA<AuthException>().having(
          (e) => e.message,
          'message',
          allOf(contains('may sign you back in'), isNot(contains('1|abc'))),
        )),
      );

      expect(store.signOutPending, isFalse,
          reason: 'the marker could not be written, so nothing may claim it');
      expect(built.auth.isSignedIn, isFalse);
    });

    test('a pending marker blocks restore before /auth/me is called', () async {
      final store = MemoryTokenStore('1|sticky')..signOutPending = true;
      final built = build(store: store, handler: okAuth);

      final user = await built.auth.restoreSession();

      expect(user, isNull);
      expect(built.auth.isSignedIn, isFalse);
      expect(built.calls.where((call) => call.contains('/auth/me')), isEmpty,
          reason: 'a token pending sign-out must never be sent');
    });

    test('a pending marker blocks restore even when the server would accept it',
        () async {
      final store = MemoryTokenStore('1|valid')..signOutPending = true;
      final built = build(
        store: store,
        handler: (_) async => json({
          'user': {'id': 1, 'name': 'Kyla', 'email': 'kyla@example.com'},
        }),
      );

      expect(await built.auth.restoreSession(), isNull);
      expect(built.calls.where((call) => call.contains('/auth/me')), isEmpty);
    });

    test('a later launch finishes the pending cleanup and heals', () async {
      final store = MemoryTokenStore('1|sticky')..signOutPending = true;
      final built = build(
        store: store,
        handler: (_) async => json({
          'user': {'id': 1, 'name': 'Kyla', 'email': 'kyla@example.com'},
        }),
      );

      expect(await built.auth.restoreSession(), isNull);
      expect(await store.read(), isNull, reason: 'cleanup is retried');
      expect(store.signOutPending, isFalse,
          reason: 'the marker clears only after the token was removed');

      await store.write('1|fresh');
      final user = await built.auth.restoreSession();

      expect(user?.email, 'kyla@example.com');
      expect(built.auth.isSignedIn, isTrue);
    });

    test('a failed marker write does not fail a sign-out that removed the token',
        () async {
      final store = MarkerWriteFailingStore()..value = '1|abc';
      final built = build(store: store, handler: okAuth);

      await built.auth.restoreSession();
      await built.auth.logout();

      expect(await store.read(), isNull);
      expect(built.auth.isSignedIn, isFalse);
    });

    test('a marker cleanup failure does not fail a sign-out that removed the token',
        () async {
      final store = StickyMarkerStore()..value = '1|abc';
      final built = build(store: store, handler: okAuth);

      await built.auth.restoreSession();
      await built.auth.logout();

      expect(await store.read(), isNull);
      expect(built.auth.isSignedIn, isFalse);
    });

    test('a successful sign-in clears a stale marker', () async {
      final store = MemoryTokenStore()..signOutPending = true;
      final built = build(store: store, handler: okAuth);

      await built.auth.login('kyla@example.com', 'secret123');

      expect(store.signOutPending, isFalse,
          reason: 'a fresh sign-in must be restorable on the next launch');
      expect(await store.read(), '1|abc');
      expect(built.auth.isSignedIn, isTrue);
    });
  });

  group('microsoft polling ceiling', () {
    test('keeps polling past the old 2-minute limit', () async {
      var finishCalls = 0;

      // Pending for longer than the old 120-poll ceiling, then success.
      final service = AuthService(
        baseUrl: 'http://localhost:8000',
        client: MockClient((request) async {
          if (request.url.path.endsWith('/start')) {
            return json({'url': 'https://login.example', 'state': 's1'});
          }
          finishCalls++;
          if (finishCalls <= 120) {
            return json({'pending': true}, 404);
          }
          return json({
            'token': '1|late',
            'user': {'id': 4, 'name': 'Kyla', 'email': 'late@example.com'},
          });
        }),
        store: MemoryTokenStore(),
        pollInterval: Duration.zero,
        maxPolls: 200,
      );

      final start = await service.microsoftStart();
      final result = await service.microsoftFinish(start.state);

      expect(finishCalls, greaterThan(120));
      expect(result.token, '1|late');
    });

    test('gives up with a readable message once the ceiling is hit', () async {
      final built = build(
        handler: (request) {
          if (request.url.path.endsWith('/start')) {
            return json({'url': 'https://login.example', 'state': 's1'});
          }
          return json({'pending': true}, 404);
        },
      );

      final start = await built.auth.microsoftStart();

      await expectLater(
        built.auth.microsoftFinish(start.state),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            contains('timed out'),
          ),
        ),
      );
    });
  });
}
