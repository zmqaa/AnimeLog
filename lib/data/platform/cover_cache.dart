import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../../core/api/ai_intake.dart';
import '../../core/api/bangumi_endpoint.dart';
import '../remote/bangumi_api.dart';
import '../remote/json_http.dart';

class FileCoverCache implements CoverStore {
  static const int maxCacheBytes = 128 * 1024 * 1024;
  static const int maxImageBytes = 5 * 1024 * 1024;

  final Directory directory;
  final JsonHttp transport;
  final BangumiEndpointConfig Function()? resolveEndpoint;
  final Map<String, Future<Uint8List?>> _pending = {};
  Future<void> _maintenance = Future<void>.value();
  Future<void>? _initialCleanup;

  FileCoverCache(this.directory, this.transport, {this.resolveEndpoint});

  @override
  Future<Uint8List?> load(String url) => _pending.putIfAbsent(
    url,
    () => _load(url).whenComplete(() {
      _pending.remove(url);
    }),
  );
  Future<Uint8List?> _load(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !['https', 'http'].contains(uri.scheme) ||
        uri.host.isEmpty) {
      return null;
    }

    final file = File(
      p.join(directory.path, '${sha256.convert(utf8.encode(url))}.image'),
    );
    try {
      if (await file.exists()) {
        if (await file.length() <= maxImageBytes) {
          final data = await file.readAsBytes();
          if (_image(data)) {
            await _touch(file);
            await _ensureCacheBudget();
            return data;
          }
        }
        await file.delete();
      }
    } catch (_) {
      /* Cache read failure still permits a remote download. */
    }

    await _ensureCacheBudget();
    final endpoint = resolveEndpoint?.call() ?? const BangumiEndpointConfig();
    final candidates = endpoint.coverCandidateUris(uri);
    for (final candidate in candidates) {
      if (resolveEndpoint != null && resolveEndpoint!() != endpoint) {
        return null;
      }
      try {
        final data = await transport.bytes(
          'GET',
          candidate,
          RequestScope(budget: const Duration(seconds: 8)),
          headers: const {...BangumiApi.headers, 'Accept': 'image/*'},
          maxBytes: maxImageBytes,
          limit: const Duration(seconds: 8),
        );
        if (!_image(data)) continue;
        try {
          await _enqueueMaintenance(() async {
            await directory.create(recursive: true);
            final tmp = File('${file.path}.tmp');
            if (await tmp.exists()) await tmp.delete();
            await tmp.writeAsBytes(data, flush: true);
            if (await file.exists()) await file.delete();
            await tmp.rename(file.path);
            await _trimCache();
          });
        } catch (_) {
          /* Display downloaded bytes even when caching fails. */
        }
        return data;
      } on NetworkFailure catch (failure) {
        if (failure.stopsFallback) return null;
      } catch (_) {
        /* Try next candidate URL (e.g. direct or public image proxy). */
      }
    }
    return null;
  }

  Future<void> _ensureCacheBudget() =>
      _initialCleanup ??= _enqueueMaintenance(_trimCache);

  Future<void> _touch(File file) => _enqueueMaintenance(() async {
    try {
      if (await file.exists()) await file.setLastModified(DateTime.now());
    } catch (_) {
      /* A failed recency update does not affect displaying the cover. */
    }
  });

  Future<void> _enqueueMaintenance(Future<void> Function() action) {
    final operation = _maintenance.then((_) => action());
    _maintenance = operation.catchError((Object _) {});
    return operation;
  }

  Future<void> _trimCache() async {
    try {
      if (!await directory.exists()) return;
      final entries = <({File file, int bytes, DateTime modified})>[];
      await for (final entity in directory.list(followLinks: false)) {
        if (entity is! File) continue;
        if (entity.path.endsWith('.tmp')) {
          try {
            await entity.delete();
          } catch (_) {
            /* A stale temporary file can be removed on a later pass. */
          }
          continue;
        }
        if (!entity.path.endsWith('.image')) continue;
        try {
          entries.add((
            file: entity,
            bytes: await entity.length(),
            modified: await entity.lastModified(),
          ));
        } catch (_) {
          /* Ignore entries that disappear while the cache is being scanned. */
        }
      }

      entries.sort((a, b) => a.modified.compareTo(b.modified));
      var totalBytes = entries.fold<int>(
        0,
        (total, entry) => total + entry.bytes,
      );
      for (final entry in entries) {
        if (totalBytes <= maxCacheBytes) break;
        try {
          await entry.file.delete();
          totalBytes -= entry.bytes;
        } catch (_) {
          /* Keep scanning; later entries may still bring the cache under cap. */
        }
      }
    } catch (_) {
      /* Cache maintenance must never prevent a downloaded cover from showing. */
    }
  }

  bool _image(Uint8List bytes) =>
      bytes.length >= 12 &&
      ((bytes[0] == 0xff && bytes[1] == 0xd8) ||
          (bytes[0] == 0x89 &&
              bytes[1] == 0x50 &&
              bytes[2] == 0x4e &&
              bytes[3] == 0x47) ||
          (ascii.decode(bytes.sublist(0, 3), allowInvalid: true) == 'GIF') ||
          (ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
              ascii.decode(bytes.sublist(8, 12), allowInvalid: true) ==
                  'WEBP'));
}
