import 'dart:ffi';
import 'dart:io';

/// Installs a global [HttpOverrides] that honors environment proxy variables
/// first and falls back to the active Windows system proxy (WinHTTP IE proxy
/// settings) on Windows desktop.
void installSystemProxyOverrides() {
  if (!Platform.isWindows) return;
  HttpOverrides.global = _SystemProxyHttpOverrides();
}

class _SystemProxyHttpOverrides extends HttpOverrides {
  final _WindowsProxyReader _reader = _WindowsProxyReader();

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.findProxy = (uri) {
      final fromEnv = HttpClient.findProxyFromEnvironment(uri);
      if (fromEnv != 'DIRECT') return fromEnv;
      // DIRECT can mean an explicit exclusion, even with a Windows proxy.
      final exclusions = Platform.environment['NO_PROXY'] ?? '';
      for (final raw in exclusions.split(',')) {
        final rule = raw.trim().toLowerCase();
        if (rule.isNotEmpty &&
            (uri.host.endsWith(rule) || '[${uri.host}]' == rule)) {
          return 'DIRECT';
        }
      }
      return _reader.findProxy(uri);
    };
    return client;
  }
}

final class _WinHttpCurrentUserIeProxyConfig extends Struct {
  @Int32()
  external int fAutoDetect;

  external Pointer<Uint16> lpszAutoConfigUrl;

  external Pointer<Uint16> lpszProxy;

  external Pointer<Uint16> lpszProxyBypass;
}

typedef _WinHttpGetProxyNative = Int32 Function(
  Pointer<_WinHttpCurrentUserIeProxyConfig> config,
);
typedef _WinHttpGetProxyDart = int Function(
  Pointer<_WinHttpCurrentUserIeProxyConfig> config,
);

typedef _GlobalAllocNative = Pointer<Void> Function(Uint32 flags, IntPtr bytes);
typedef _GlobalAllocDart = Pointer<Void> Function(int flags, int bytes);

typedef _GlobalFreeNative = Pointer<Void> Function(Pointer<Void> mem);
typedef _GlobalFreeDart = Pointer<Void> Function(Pointer<Void> mem);

class _WindowsProxySnapshot {
  final String? proxySpec;
  final String? bypassSpec;
  final DateTime fetchedAt;

  const _WindowsProxySnapshot({
    required this.proxySpec,
    required this.bypassSpec,
    required this.fetchedAt,
  });
}

class _WindowsProxyReader {
  static const int _gptr = 0x0040;
  static const Duration _ttl = Duration(seconds: 2);

  _WinHttpGetProxyDart? _getProxy;
  _GlobalAllocDart? _globalAlloc;
  _GlobalFreeDart? _globalFree;
  bool _initialized = false;
  bool _available = false;
  _WindowsProxySnapshot? _cache;

  void _init() {
    if (_initialized) return;
    _initialized = true;
    try {
      final winhttp = DynamicLibrary.open('winhttp.dll');
      final kernel32 = DynamicLibrary.open('kernel32.dll');
      _getProxy = winhttp
          .lookupFunction<_WinHttpGetProxyNative, _WinHttpGetProxyDart>(
            'WinHttpGetIEProxyConfigForCurrentUser',
          );
      _globalAlloc = kernel32
          .lookupFunction<_GlobalAllocNative, _GlobalAllocDart>('GlobalAlloc');
      _globalFree = kernel32.lookupFunction<_GlobalFreeNative, _GlobalFreeDart>(
        'GlobalFree',
      );
      _available = true;
    } catch (_) {
      _available = false;
    }
  }

  _WindowsProxySnapshot _read() {
    final now = DateTime.now();
    final cached = _cache;
    if (cached != null && now.difference(cached.fetchedAt) < _ttl) {
      return cached;
    }
    _init();
    if (!_available) {
      return _cache = _WindowsProxySnapshot(
        proxySpec: null,
        bypassSpec: null,
        fetchedAt: now,
      );
    }

    final mem = _globalAlloc!(
      _gptr,
      sizeOf<_WinHttpCurrentUserIeProxyConfig>(),
    );
    if (mem == nullptr) {
      return _cache = _WindowsProxySnapshot(
        proxySpec: null,
        bypassSpec: null,
        fetchedAt: now,
      );
    }

    final config = mem.cast<_WinHttpCurrentUserIeProxyConfig>();
    try {
      final ok = _getProxy!(config) != 0;
      final proxy = ok ? _readUtf16(config.ref.lpszProxy) : null;
      final bypass = ok ? _readUtf16(config.ref.lpszProxyBypass) : null;
      return _cache = _WindowsProxySnapshot(
        proxySpec: proxy,
        bypassSpec: bypass,
        fetchedAt: now,
      );
    } catch (_) {
      return _cache = _WindowsProxySnapshot(
        proxySpec: null,
        bypassSpec: null,
        fetchedAt: now,
      );
    } finally {
      if (config.ref.lpszAutoConfigUrl != nullptr) {
        _globalFree!(config.ref.lpszAutoConfigUrl.cast<Void>());
      }
      if (config.ref.lpszProxy != nullptr) {
        _globalFree!(config.ref.lpszProxy.cast<Void>());
      }
      if (config.ref.lpszProxyBypass != nullptr) {
        _globalFree!(config.ref.lpszProxyBypass.cast<Void>());
      }
      _globalFree!(mem);
    }
  }

  String findProxy(Uri uri) {
    final snapshot = _read();
    final rawProxy = snapshot.proxySpec?.trim();
    if (rawProxy == null || rawProxy.isEmpty) return 'DIRECT';
    if (_isBypassed(uri.host, snapshot.bypassSpec)) return 'DIRECT';

    final hostPort = _selectProxyHostPort(rawProxy, uri.scheme.toLowerCase());
    if (hostPort == null || hostPort.isEmpty) return 'DIRECT';
    return 'PROXY $hostPort; DIRECT';
  }
}

String? _readUtf16(Pointer<Uint16> ptr) {
  if (ptr == nullptr) return null;
  var length = 0;
  while (ptr[length] != 0) {
    length++;
  }
  if (length == 0) return null;
  return String.fromCharCodes(ptr.asTypedList(length));
}

String? _selectProxyHostPort(String rawProxy, String scheme) {
  String? fallback;
  String? httpProxy;
  String? httpsProxy;

  for (final entry in rawProxy.split(';')) {
    final item = entry.trim();
    if (item.isEmpty) continue;
    final eq = item.indexOf('=');
    if (eq > 0) {
      final key = item.substring(0, eq).trim().toLowerCase();
      final value = _stripProxyScheme(item.substring(eq + 1).trim());
      if (value.isEmpty) continue;
      if (key == 'https') {
        httpsProxy = value;
      } else if (key == 'http') {
        httpProxy = value;
      }
    } else {
      final value = _stripProxyScheme(item);
      if (value.isNotEmpty) fallback ??= value;
    }
  }

  if (scheme == 'https') {
    return httpsProxy ?? httpProxy ?? fallback;
  }
  return httpProxy ?? fallback ?? httpsProxy;
}

String _stripProxyScheme(String value) {
  final stripped = value.replaceFirst(
    RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://'),
    '',
  );
  final slash = stripped.indexOf('/');
  return (slash >= 0 ? stripped.substring(0, slash) : stripped).trim();
}

bool _isBypassed(String host, String? bypassSpec) {
  final lowerHost = host.toLowerCase();
  if (lowerHost.isEmpty ||
      lowerHost == 'localhost' ||
      lowerHost == '127.0.0.1' ||
      lowerHost == '::1') {
    return true;
  }
  if (bypassSpec == null || bypassSpec.trim().isEmpty) return false;
  for (final rawRule in bypassSpec.split(';')) {
    final rule = rawRule.trim().toLowerCase();
    if (rule.isEmpty) continue;
    if (rule == '<local>') {
      if (!lowerHost.contains('.')) return true;
      continue;
    }
    final pattern = RegExp(
      '^${RegExp.escape(rule).replaceAll(r'\*', '.*')}\$',
      caseSensitive: false,
    );
    if (pattern.hasMatch(lowerHost)) return true;
  }
  return false;
}
