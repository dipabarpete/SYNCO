import 'dart:convert';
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
  String toString() => 'Gemini API error ($statusCode): $message';
}

/// Direct Gemini REST client for testing.
///
/// Reads `GEMINI_API_KEY` from `--dart-define` / `--dart-define-from-file=secrets.json`.
/// Never hardcodes, prints, or logs the API key or sensitive report content.
class GeminiService {
  static const String _envApiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const String modelName = 'gemini-3.8-flash';
  static const String _endpoint =
      'https://generativelanguage.googleapis.com/v1beta/models/$modelName:generateContent';

  final http.Client _client;
  final String? _apiKeyOverride;

  GeminiService({
    http.Client? client,
    String? apiKeyOverride,
  })  : _client = client ?? http.Client(),
        _apiKeyOverride = apiKeyOverride;

  String get _apiKey => (_apiKeyOverride ?? _envApiKey).trim();

  bool get isConfigured => _apiKey.isNotEmpty;

  /// Sends a text or multimodal prompt to Gemini `gemini-3.8-flash`.
  Future<String> generateContent({
    required String prompt,
    String? systemInstruction,
    String? inlineDataBase64,
    String? mimeType,
    String? responseMimeType,
  }) async {
    final key = _apiKey;
    if (key.isEmpty) {
      throw const GeminiConfigException(
        'Gemini API key is missing. Add your key to secrets.json and run with --dart-define-from-file=secrets.json.',
      );
    }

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

    final payload = <String, dynamic>{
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
      if (responseMimeType != null)
        'generationConfig': {
          'responseMimeType': responseMimeType,
        },
    };

    final response = await _client.post(
      Uri.parse(_endpoint),
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': key,
      },
      body: jsonEncode(payload),
    );

    if (response.statusCode != 200) {
      throw GeminiApiException(
        response.statusCode,
        'Unable to reach Gemini right now. Please try again.',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = decoded['candidates'];
    if (candidates is List && candidates.isNotEmpty) {
      final first = candidates.first;
      if (first is Map) {
        final content = first['content'];
        if (content is Map) {
          final respParts = content['parts'];
          if (respParts is List && respParts.isNotEmpty) {
            final text = respParts.first['text'];
            if (text is String && text.trim().isNotEmpty) {
              return text.trim();
            }
          }
        }
      }
    }

    throw const GeminiApiException(
      500,
      'Gemini returned an empty response. Please try again.',
    );
  }
}
