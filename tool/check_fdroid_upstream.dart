// F-Droid upstream-drift checker CLI:
// `dart run tool/check_fdroid_upstream.dart [--refresh-pin] [<pin-file>]`.
// Exits 0 aligned, 2 drift, 1 fetch/parse; --refresh-pin writes the reviewed
// upstream SHA/files/recipe only when no mechanical mismatch exists and the
// recipe carries every required top-level fact.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'fdroid_repo_facts.dart';
import 'fdroid_upstream.dart';

class HttpUpstreamFetcher implements UpstreamFetcher {
  HttpUpstreamFetcher({
    HttpClient? client,
    this.connectionTimeout = const Duration(seconds: 20),
    this.requestDeadline = const Duration(seconds: 30),
  }) : _client = client ?? HttpClient() {
    _client.connectionTimeout = connectionTimeout;
  }

  final Duration connectionTimeout;
  final Duration requestDeadline;
  final HttpClient _client;

  Future<T> _beforeDeadline<T>(Stopwatch stopwatch, Future<T> future) {
    final remaining = requestDeadline - stopwatch.elapsed;
    if (remaining <= Duration.zero) {
      return Future<T>.error(
        TimeoutException('request deadline exceeded', requestDeadline),
      );
    }
    return future.timeout(remaining);
  }

  @override
  Future<String> fetchText(Uri uri) async {
    final stopwatch = Stopwatch()..start();
    HttpClientRequest? request;
    try {
      final opened = await _beforeDeadline(stopwatch, _client.getUrl(uri));
      request = opened;
      opened.headers.set(
        HttpHeaders.acceptHeader,
        'application/json, text/plain, */*',
      );
      opened.headers.set(
        HttpHeaders.userAgentHeader,
        'cycle-app-fdroid-upstream-check',
      );
      final response = await _beforeDeadline(stopwatch, opened.close());
      if (response.statusCode != HttpStatus.ok) {
        await _beforeDeadline(stopwatch, response.drain<void>());
        throw UpstreamFetchException(uri, 'HTTP ${response.statusCode}');
      }
      return await _beforeDeadline(stopwatch, utf8.decodeStream(response));
    } on TimeoutException {
      request?.abort();
      throw UpstreamFetchException(
        uri,
        'timed out after ${requestDeadline.inMilliseconds}ms',
      );
    } on UpstreamFetchException {
      rethrow;
    } on Exception catch (error) {
      throw UpstreamFetchException(uri, error.toString());
    }
  }

  void close() => _client.close(force: true);
}

String? readRepoFileFromCwd(String path) {
  final file = File(path);
  return file.existsSync() ? file.readAsStringSync() : null;
}

Future<int> runCheck({
  required UpstreamFetcher fetcher,
  required String pinJson,
  RepoFileReader? readRepoFile,
  void Function(String pinJson)? writePin,
  bool refreshPin = false,
  StringSink? out,
  StringSink? err,
}) async {
  final output = out ?? stdout;
  final errors = err ?? stderr;
  try {
    final pin = UpstreamPin.parse(pinJson);
    final upstream = await fetchUpstream(fetcher);
    final watchedFiles = await fetchWatchedFiles(
      fetcher: fetcher,
      pin: pin,
      upstream: upstream,
    );
    final repoFacts = extractRepoFacts(readRepoFile ?? readRepoFileFromCwd);
    final report = compareToPin(
      pin,
      upstream,
      repoFacts: repoFacts,
      watchedFiles: watchedFiles,
    );
    if (refreshPin) {
      int refuseRefresh(String reason) {
        output
          ..write(renderDriftReport(report))
          ..writeln(reason);
        return 2;
      }

      if (report.hasMechanicalMismatch) {
        return refuseRefresh(
          'Refusing to refresh the pin: resolve the mechanical '
          'mismatch(es) first.',
        );
      }
      final missingFacts = missingPinnedRecipeFacts(upstream.recipe);
      if (missingFacts.isNotEmpty) {
        return refuseRefresh(
          'Refusing to refresh the pin: upstream recipe is missing '
          '${missingFacts.join(', ')}; every pin requires all top-level '
          'recipe facts.',
        );
      }
      final writer = writePin;
      if (writer == null) {
        errors.writeln('error: --refresh-pin requires a pin writer');
        return 1;
      }
      final refreshed = refreshedPin(pin, upstream);
      final changes = describePinChanges(pin, refreshed);
      writer(encodeUpstreamPin(refreshed));
      output.writeln('F-Droid upstream pin refreshed:');
      if (changes.isEmpty) {
        output.writeln('- no changes (upstream already matched the pin)');
      } else {
        for (final change in changes) {
          output.writeln('- $change');
        }
      }
      if (report.reviewNotes.isNotEmpty) {
        output
          ..writeln()
          ..writeln('Upstream review notes (informational, not drift):');
        for (final note in report.reviewNotes) {
          output.writeln('- ${note.rendered}');
        }
      }
      return 0;
    }
    if (!report.hasDrift) {
      output.write(renderAlignedReport(pin, report: report));
      return 0;
    }
    output.write(renderDriftReport(report));
    return 2;
  } on FormatException catch (error) {
    errors.writeln('error: ${error.message}');
    return 1;
  } on UpstreamFetchException catch (error) {
    errors.writeln('error: $error');
    return 1;
  } on IOException catch (error) {
    errors.writeln('error: $error');
    return 1;
  }
}

Future<void> main(List<String> arguments) async {
  final refreshPin = arguments.contains('--refresh-pin');
  final positional = arguments
      .where((argument) => argument != '--refresh-pin')
      .toList();
  if (positional.length > 1 ||
      positional.any((argument) => argument.startsWith('-'))) {
    stderr.writeln(
      'usage: dart run tool/check_fdroid_upstream.dart '
      '[--refresh-pin] [<pin-file>]',
    );
    exitCode = 1;
    return;
  }
  final pinPath = positional.isEmpty
      ? fdroidUpstreamPinPath
      : positional.single;
  final String pinJson;
  try {
    pinJson = File(pinPath).readAsStringSync();
  } on IOException catch (error) {
    stderr.writeln('error: cannot read pin file $pinPath: $error');
    exitCode = 1;
    return;
  }
  final fetcher = HttpUpstreamFetcher();
  try {
    exitCode = await runCheck(
      fetcher: fetcher,
      pinJson: pinJson,
      refreshPin: refreshPin,
      writePin: refreshPin
          ? (json) {
              File(pinPath).writeAsStringSync(json);
            }
          : null,
    );
  } finally {
    fetcher.close();
  }
}
