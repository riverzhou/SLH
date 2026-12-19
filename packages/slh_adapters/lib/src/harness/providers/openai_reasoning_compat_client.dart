import 'dart:convert';

import 'package:http/http.dart' as http;

/// Adapts the non-standard `response.reasoning_text.delta` stream events
/// emitted by some OpenAI-compatible reasoning gateways into the standard
/// Responses API `response.reasoning_summary_text.delta` shape understood by
/// the pinned upstream client.
///
/// This is only an HTTP framing compatibility shim: it leaves every other
/// event untouched, does not read hidden reasoning that the provider did not
/// send, and is not a replacement Responses client.
final class OpenAiReasoningCompatClient extends http.BaseClient {
  OpenAiReasoningCompatClient(this._inner);

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    final contentType = response.headers['content-type']?.toLowerCase() ?? '';
    if (!contentType.contains('text/event-stream')) {
      return response;
    }

    final headers = Map<String, String>.of(response.headers)
      ..remove('content-length')
      ..remove('content-encoding');
    final stream = response.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .map(_rewriteLine)
        .map((line) => utf8.encode('$line\n'));
    return http.StreamedResponse(
      stream,
      response.statusCode,
      request: response.request,
      headers: headers,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
      reasonPhrase: response.reasonPhrase,
    );
  }

  @override
  void close() => _inner.close();

  static String _rewriteLine(String line) {
    if (line.startsWith('event:')) {
      return line.substring(6).trim() == 'response.reasoning_text.delta'
          ? 'event: response.reasoning_summary_text.delta'
          : line;
    }
    if (!line.startsWith('data:')) {
      return line;
    }
    final body = line.substring(5).trimLeft();
    if (!body.contains('response.reasoning_text.delta')) {
      return line;
    }
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic> &&
          decoded['type'] == 'response.reasoning_text.delta') {
        decoded['type'] = 'response.reasoning_summary_text.delta';
        return 'data: ${jsonEncode(decoded)}';
      }
    } on FormatException {
      // Leave malformed frames for the upstream client to classify.
    }
    return line;
  }
}
