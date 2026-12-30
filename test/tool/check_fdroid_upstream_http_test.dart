// Deadline behavior of the HTTP fetcher behind the F-Droid upstream checker.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_fdroid_upstream.dart';
import '../../tool/fdroid_upstream.dart';

enum _StallMode { headers, body }

class _StalledHttpClient implements HttpClient {
  _StalledHttpClient(this.mode);

  final _StallMode mode;
  _FakeHttpClientRequest? lastRequest;

  @override
  Duration? connectionTimeout;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    final request = _FakeHttpClientRequest(mode);
    lastRequest = request;
    return request;
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  _FakeHttpClientRequest(this.mode);

  final _StallMode mode;
  bool aborted = false;

  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  Future<HttpClientResponse> close() => switch (mode) {
    _StallMode.headers => Completer<HttpClientResponse>().future,
    _StallMode.body => Future.value(_FakeHttpClientResponse()),
  };

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {
    aborted = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  final _controller = StreamController<List<int>>();

  @override
  int get statusCode => HttpStatus.ok;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _controller.stream.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _expectDeadlineFailure(_StallMode mode) async {
  final client = _StalledHttpClient(mode);
  final fetcher = HttpUpstreamFetcher(
    client: client,
    requestDeadline: const Duration(milliseconds: 100),
  );
  try {
    await expectLater(
      fetcher.fetchText(Uri.parse('https://example.invalid/stall')),
      throwsA(
        isA<UpstreamFetchException>().having(
          (error) => error.message,
          'message',
          contains('timed out'),
        ),
      ),
    );
  } finally {
    fetcher.close();
  }
  expect(client.lastRequest?.aborted, isTrue);
}

void main() {
  group('HttpUpstreamFetcher deadlines', () {
    test(
      'aborts and fails when response headers miss the deadline',
      () => _expectDeadlineFailure(_StallMode.headers),
    );

    test(
      'aborts and fails when the response body misses the deadline',
      () => _expectDeadlineFailure(_StallMode.body),
    );
  });
}
