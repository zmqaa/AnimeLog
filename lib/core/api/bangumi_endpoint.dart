class BangumiEndpointConfig {
  static const String officialApiOrigin = 'https://api.bgm.tv';
  static const Set<String> _officialImageHosts = {
    'lain.bgm.tv',
    'lain.bangumi.tv',
    'lain.chii.in',
  };
  static const Set<String> _officialRootHosts = {
    'bgm.tv',
    'bangumi.tv',
    'chii.in',
    'api.bgm.tv',
    'api.bangumi.tv',
    'api.chii.in',
  };

  final String mirror;
  final bool coverProxyFallback;

  const BangumiEndpointConfig({
    this.mirror = '',
    this.coverProxyFallback = false,
  });

  String get normalizedMirror => mirror.trim();

  bool get hasCustomMirror => normalizedMirror.isNotEmpty;

  BangumiEndpointConfig copyWith({String? mirror, bool? coverProxyFallback}) =>
      BangumiEndpointConfig(
        mirror: mirror ?? this.mirror,
        coverProxyFallback: coverProxyFallback ?? this.coverProxyFallback,
      );

  /// Validates [mirror] and returns the resolved API base URI.
  /// Throws [FormatException] when [mirror] is non-empty and invalid.
  Uri validateAndResolveApiBase() {
    final raw = normalizedMirror;
    if (raw.isEmpty) return Uri.parse(officialApiOrigin);
    if (RegExp(r'\s').hasMatch(raw)) {
      throw const FormatException('镜像地址不能包含空格');
    }

    final withScheme = raw.contains('://') ? raw : 'https://$raw';
    final parsed = Uri.tryParse(withScheme);
    if (parsed == null ||
        !['https', 'http'].contains(parsed.scheme) ||
        parsed.host.isEmpty ||
        parsed.hasQuery ||
        parsed.hasFragment ||
        parsed.userInfo.isNotEmpty) {
      throw const FormatException('请输入有效的域名或完整 HTTP(S) 地址，例如 example.org');
    }

    final host = parsed.host.toLowerCase();
    final isLocalhost = host == 'localhost';
    final isIp = _isIpLiteral(host);
    if (!isLocalhost && !isIp && !host.contains('.')) {
      throw const FormatException('请输入有效的域名或完整 HTTP(S) 地址，例如 example.org');
    }

    final cleanPath = _trimTrailingSlashes(parsed.path);
    if (cleanPath.isEmpty && !isLocalhost && !isIp) {
      if (_officialRootHosts.contains(host)) {
        return Uri.parse(officialApiOrigin);
      }
      final apiHost = host.startsWith('api.') ? host : 'api.$host';
      return parsed.replace(host: apiHost, path: '');
    }

    return parsed.replace(host: host, path: cleanPath);
  }

  /// Safe resolved API base URI; falls back to official origin if invalid.
  Uri get apiBaseUri {
    try {
      return validateAndResolveApiBase();
    } on FormatException {
      return Uri.parse(officialApiOrigin);
    }
  }

  /// Resolved image host (e.g. `lain.example.org`) when a root or `api.` mirror
  /// domain is configured; returns null for official or custom path proxies.
  String? get mirrorImageHost {
    final raw = normalizedMirror;
    if (raw.isEmpty) return null;
    try {
      final api = validateAndResolveApiBase();
      if (api.path.isNotEmpty) return null;
      final host = api.host.toLowerCase();
      if (_officialRootHosts.contains(host)) return null;
      if (host.startsWith('api.') && host.length > 4) {
        return 'lain.${host.substring(4)}';
      }
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Builds an API endpoint URI under [apiBaseUri], preserving any custom path
  /// prefix on [apiBaseUri].
  Uri apiUri(String path, {Map<String, String>? queryParameters}) {
    return join(apiBaseUri, path.split('/'), queryParameters: queryParameters);
  }

  static Uri join(
    Uri base,
    List<String> segments, {
    Map<String, String>? queryParameters,
  }) {
    final prefix = base.pathSegments.where((segment) => segment.isNotEmpty);
    return base.replace(
      pathSegments: [...prefix, ...segments.where((s) => s.isNotEmpty)],
      queryParameters: queryParameters == null || queryParameters.isEmpty
          ? null
          : queryParameters,
    );
  }

  /// Normalizes a cover URL returned by a mirror (e.g. Mirrox rewriting
  /// `lain.bgm.tv` to `lain.<mirror>`) or legacy HTTP endpoint back to
  /// canonical `https://lain.bgm.tv` so local database records and JSON
  /// backups remain mirror-independent.
  String? canonicalCoverUrl(String? value) {
    if (value == null) return null;
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.host.isEmpty ||
        !['https', 'http'].contains(uri.scheme)) {
      return null;
    }
    final host = uri.host.toLowerCase();
    final imageHost = mirrorImageHost;
    if ((imageHost != null && host == imageHost) ||
        (_officialImageHosts.contains(host) && uri.scheme == 'http')) {
      return uri
          .replace(scheme: 'https', host: 'lain.bgm.tv', port: 443)
          .toString();
    }
    return value;
  }

  /// Ordered candidate URIs to try when downloading a cover image.
  List<Uri> coverCandidateUris(Uri original) {
    final candidates = <Uri>[];
    final host = original.host.toLowerCase();
    final imageHost = mirrorImageHost;
    final isBangumiImage =
        _officialImageHosts.contains(host) ||
        (imageHost != null && host == imageHost);

    if (imageHost != null &&
        isBangumiImage &&
        original.userInfo.isEmpty &&
        !original.hasQuery &&
        !original.hasFragment) {
      final api = apiBaseUri;
      final mirrored = original.replace(
        scheme: api.scheme,
        host: imageHost,
        port: api.port,
      );
      candidates.add(mirrored);
    }

    if (!candidates.any((u) => u.toString() == original.toString())) {
      candidates.add(original);
    }

    // Never disclose credentials, signed URLs or non-Bangumi hosts to wsrv.
    if (coverProxyFallback &&
        _officialImageHosts.contains(host) &&
        original.scheme == 'https' &&
        !original.hasPort &&
        original.userInfo.isEmpty &&
        !original.hasQuery &&
        !original.hasFragment &&
        original.path.startsWith('/pic/cover/')) {
      candidates.add(
        Uri.https('wsrv.nl', '/', {
          'url': '$host${original.path}',
          'output': 'webp',
        }),
      );
    }
    return candidates;
  }

  @override
  bool operator ==(Object other) =>
      other is BangumiEndpointConfig &&
      other.normalizedMirror == normalizedMirror &&
      other.coverProxyFallback == coverProxyFallback;

  @override
  int get hashCode => Object.hash(normalizedMirror, coverProxyFallback);
}

String _trimTrailingSlashes(String path) =>
    path.replaceFirst(RegExp(r'/+$'), '');

bool _isIpLiteral(String host) =>
    RegExp(r'^\d{1,3}(?:\.\d{1,3}){3}$').hasMatch(host) || host.contains(':');
