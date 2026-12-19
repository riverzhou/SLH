String requireModel(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(value, 'model', 'Model must not be empty.');
  }
  return trimmed;
}

/// Validate a secret without ever placing its value in an exception.
String requireSecret(String value, String name) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError('$name must not be empty.');
  }
  return trimmed;
}

/// Validate an API root (the path `/responses` or `/v1/messages` is appended by
/// the provider client). HTTPS is required except for plain HTTP on loopback,
/// or an explicitly opted-in private-network Strata address (for example a LAN
/// host such as 192.168.10.20).
String requireApiRoot(
  String value, {
  required String name,
  bool allowPrivateHttp = false,
}) {
  final trimmed = value.trim();
  final uri = Uri.tryParse(trimmed);
  if (uri == null || uri.host.isEmpty) {
    throw ArgumentError.value(value, name, 'Must be a valid absolute URL.');
  }
  final isHttps = uri.scheme == 'https';
  final isLoopbackHttp =
      uri.scheme == 'http' &&
      (uri.host == 'localhost' || uri.host == '127.0.0.1' || uri.host == '::1');
  final isPrivateHttp =
      uri.scheme == 'http' &&
      allowPrivateHttp &&
      isPrivateNetworkHost(uri.host);
  if (!isHttps && !isLoopbackHttp && !isPrivateHttp) {
    throw ArgumentError.value(
      value,
      name,
      'Remote endpoints must use HTTPS; plain HTTP is allowed only on loopback '
      'or an explicitly opted-in private-network Strata address.',
    );
  }
  if (uri.hasQuery || uri.hasFragment || uri.userInfo.isNotEmpty) {
    throw ArgumentError.value(
      value,
      name,
      'Must be an API root without query, fragment, or credentials.',
    );
  }
  return trimmed.replaceFirst(RegExp(r'/+$'), '');
}

/// RFC1918 IPv4 / IPv6 ULA + link-local literals for a trusted LAN Strata
/// server. Hostnames are intentionally not resolved here; an operator must use
/// an IP literal with the explicit opt-in.
bool isPrivateNetworkHost(String host) {
  final parts = host.split('.');
  if (parts.length == 4) {
    final octets = <int>[];
    for (final part in parts) {
      final value = int.tryParse(part);
      if (value == null || value < 0 || value > 255) return false;
      octets.add(value);
    }
    final a = octets[0];
    final b = octets[1];
    return a == 10 ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168) ||
        (a == 169 && b == 254);
  }
  final lower = host.toLowerCase();
  return lower.startsWith('fc') ||
      lower.startsWith('fd') ||
      lower.startsWith('fe80:');
}
