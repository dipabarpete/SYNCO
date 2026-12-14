import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class GeminiConfigException implements Exception {
  final String message;
  const GeminiConfigException(this.message);

  @override
  String toString() => message;
}

class GeminiApiException implements Exception {
  final int statusCode;
  final String message;
  const GeminiApiException(this.statusCode, this.message);

  @override
  String toString() => message;
}

/// Direct Gemini REST client.
///
/// Reads `GEMINI_API_KEY` from `--dart-define` / `--dart-define-from-file=secrets.json`.
/// Never hardcodes, prints, or logs the API key or sensitive report content.
class GeminiService {
  static const String _envApiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const String modelName = 'gemini-3.5-flash-lite';
  static const String _baseEndpoint =
      'https://generativelanguage.googleapis.com/v1beta/models/$modelName';
  static const Duration defaultTimeout = Duration(seconds: 25);

  static final http.Client _sharedClient = http.Client();
  static final GeminiService instance = GeminiService();

  final http.Client _client;
  final String? _apiKeyOverride;
  final Map<String, String> _cache = {};
  static const int _maxCacheEntries = 50;

  GeminiService({
    http.Client? client,
    String? apiKeyOverride,
  })  : _client = client ?? _sharedClient,
        _apiKeyOverride = apiKeyOverride;

  String get _apiKey => (_apiKeyOverride ?? _envApiKey).trim();

  bool get isConfigured => _apiKey.isNotEmpty;

  String _cacheKey({
    required String prompt,
    String? systemInstruction,
    String? inlineDataBase64,
    String? responseMimeType,
    int? maxOutputTokens,
  }) {
    final dataSig = inlineDataBase64 == null
        ? ''
        : '${inlineDataBase64.length}:${inlineDataBase64.hashCode}';
    return '${systemInstruction ?? ''}|$prompt|$responseMimeType|$maxOutputTokens|$dataSig';
  }

  void _storeCache(String key, String value) {
    if (_cache.length >= _maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = value;
  }

  Map<String, dynamic> _buildPayload({
    required String prompt,
    String? systemInstruction,
    String? inlineDataBase64,
    String? mimeType,
    String? responseMimeType,
    int maxOutputTokens = 400,
    bool minimalThinking = true,
  }) {
    final parts = <Map<String, dynamic>>[
      {'text': prompt},
      if (inlineDataBase64 != null &&
          inlineDataBase64.isNotEmpty &&
          mimeType != null &&
          mimeType.isNotEmpty)
        {
          'inline_data': {
            'mime_type': mimeType,
            'data': inlineDataBase64,
          },
        },
    ];

    return <String, dynamic>{
      if (systemInstruction != null && systemInstruction.isNotEmpty)
        'system_instruction': {
          'parts': [
            {'text': systemInstruction},
          ],
        },
      'contents': [
        {
          'role': 'user',
          'parts': parts,
        },
      ],
      'generationConfig': <String, dynamic>{
        'maxOutputTokens': maxOutputTokens,
        if (minimalThinking) 'thinkingConfig': {'thinkingLevel': 'minimal'},
        if (responseMimeType != null) 'responseMimeType': responseMimeType,
      },
    };
  }

  GeminiApiException _mapHttpError(int statusCode) {
    if (statusCode == 429) {
      return const GeminiApiException(
        429,
        'Rate limit reached (429). Please wait a moment and try again.',
      );
    }
    return GeminiApiException(
      statusCode,
      'Unable to reach Gemini right now (HTTP $statusCode). Please try again.',
    );
  }

  /// Sends a non-streaming request with caching, timeout, and no retries on 429.
  Future<String> generateContent({
    required String prompt,
    String? systemInstruction,
    String? inlineDataBase64,
    String? mimeType,
    String? responseMimeType,
    int maxOutputTokens = 400,
    bool minimalThinking = true,
    Duration timeout = defaultTimeout,
  }) async {
    final key = _apiKey;
    if (key.isEmpty) {
      throw const GeminiConfigException(
        'Gemini API key is missing. Add your key to secrets.json and run with --dart-define-from-file=secrets.json.',
      );
    }

    final cKey = _cacheKey(
      prompt: prompt,
      systemInstruction: systemInstruction,
      inlineDataBase64: inlineDataBase64,
      responseMimeType: responseMimeType,
      maxOutputTokens: maxOutputTokens,
    );
    final cached = _cache[cKey];
    if (cached != null) return cached;

    final sw = kDebugMode ? (Stopwatch()..start()) : null;

    final payload = _buildPayload(
      prompt: prompt,
      systemInstruction: systemInstruction,
      inlineDataBase64: inlineDataBase64,
      mimeType: mimeType,
      responseMimeType: responseMimeType,
      maxOutputTokens: maxOutputTokens,
      minimalThinking: minimalThinking,
    );

    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$_baseEndpoint:generateContent'),
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': key,
            },
            body: jsonEncode(payload),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const GeminiApiException(
        408,
        'Gemini request timed out. Please check your connection and try again.',
      );
    }

    if (response.statusCode != 200) {
      throw _mapHttpError(response.statusCode);
    }

    final text = _extractTextFromJson(response.body);
    if (text != null && text.isNotEmpty) {
      _storeCache(cKey, text);
      if (sw != null) {
        sw.stop();
        debugPrint('[GeminiService] generateContent total=${sw.elapsedMilliseconds}ms');
      }
      return text;
    }

    throw const GeminiApiException(
      500,
      'Gemini returned an empty response. Please try again.',
    );
  }

  /// Streams text chunks via SSE (`:streamGenerateContent?alt=sse`) as they arrive.
  Stream<String> streamContent({
    required String prompt,
    String? systemInstruction,
    String? inlineDataBase64,
    String? mimeType,
    int maxOutputTokens = 350,
    bool minimalThinking = true,
    Duration timeout = defaultTimeout,
  }) async* {
    final key = _apiKey;
    if (key.isEmpty) {
      throw const GeminiConfigException(
        'Gemini API key is missing. Add your key to secrets.json and run with --dart-define-from-file=secrets.json.',
      );
    }

    final cKey = _cacheKey(
      prompt: prompt,
      systemInstruction: systemInstruction,
      inlineDataBase64: inlineDataBase64,
      maxOutputTokens: maxOutputTokens,
    );
    final cached = _cache[cKey];
    if (cached != null) {
      yield cached;
      return;
    }

    final sw = kDebugMode ? (Stopwatch()..start()) : null;
    int? firstChunkMs;

    final request = http.Request(
      'POST',
      Uri.parse('$_baseEndpoint:streamGenerateContent?alt=sse'),
    )
      ..headers['Content-Type'] = 'application/json'
      ..headers['x-goog-api-key'] = key
      ..body = jsonEncode(
        _buildPayload(
          prompt: prompt,
          systemInstruction: systemInstruction,
          inlineDataBase64: inlineDataBase64,
          mimeType: mimeType,
          maxOutputTokens: maxOutputTokens,
          minimalThinking: minimalThinking,
        ),
      );

    final http.StreamedResponse streamed;
    try {
      streamed = await _client.send(request).timeout(timeout);
    } on TimeoutException {
      throw const GeminiApiException(
        408,
        'Gemini request timed out. Please check your connection and try again.',
      );
    }

    if (streamed.statusCode != 200) {
      throw _mapHttpError(streamed.statusCode);
    }

    final buffer = StringBuffer();
    final lines = streamed.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(timeout);

    try {
      await for (final line in lines) {
        if (!line.startsWith('data:')) continue;
        final jsonStr = line.substring(5).trim();
        if (jsonStr.isEmpty || jsonStr == '[DONE]') continue;
        final chunk = _extractTextFromJson(jsonStr);
        if (chunk != null && chunk.isNotEmpty) {
          if (sw != null && firstChunkMs == null) {
            firstChunkMs = sw.elapsedMilliseconds;
          }
          buffer.write(chunk);
          yield chunk;
        }
      }
    } on TimeoutException {
      throw const GeminiApiException(
        408,
        'Gemini stream timed out. Please try again.',
      );
    }

    final fullText = buffer.toString().trim();
    if (fullText.isEmpty) {
      throw const GeminiApiException(
        500,
        'Gemini returned an empty response. Please try again.',
      );
    }

    _storeCache(cKey, fullText);
    if (sw != null) {
      sw.stop();
      debugPrint(
        '[GeminiService] streamContent firstChunk=${firstChunkMs ?? -1}ms total=${sw.elapsedMilliseconds}ms',
      );
    }
  }

  String? _extractTextFromJson(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) return null;
      final candidates = decoded['candidates'];
      if (candidates is! List || candidates.isEmpty) return null;
      final first = candidates.first;
      if (first is! Map) return null;
      final content = first['content'];
      if (content is! Map) return null;
      final parts = content['parts'];
      if (parts is! List || parts.isEmpty) return null;
      final buf = StringBuffer();
      for (final p in parts) {
        if (p is Map && p['text'] is String) {
          buf.write(p['text'] as String);
        }
      }
      return buf.toString();
    } catch (_) {
      return null;
    }
  }
}
