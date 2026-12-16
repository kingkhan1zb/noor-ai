import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../core/config/env.dart';

/// Categories of voice-capture failures so the UI can localise them.
enum TranscriptionError {
  unsupported,
  notConfigured,
  permission,
  empty,
  network,
  timeout,
  failed,
}

/// A user-facing failure from voice capture or speech-to-text.
class TranscriptionException implements Exception {
  const TranscriptionException(this.message, {this.code = TranscriptionError.failed});

  final String message;
  final TranscriptionError code;

  @override
  String toString() => 'TranscriptionException: $message';
}

/// Records a short voice clip with the `record` package and transcribes it
/// with Groq's OpenAI-compatible Whisper endpoint.
///
/// The API key and model are read from [EnvConfig] at runtime; nothing is
/// logged. Web is treated as unsupported so the caller can hide the mic.
class TranscriptionClient {
  TranscriptionClient({
    AudioRecorder? recorder,
    http.Client? client,
    DateTime Function()? now,
  })  : _recorder = recorder ?? AudioRecorder(),
        _client = client ?? http.Client(),
        _now = now ?? DateTime.now;

  final AudioRecorder _recorder;
  final http.Client _client;
  final DateTime Function() _now;

  String? _path;
  bool _used = false;

  bool get isRecording => _path != null;

  /// Whether this platform can capture audio. Recording on the web is only
  /// partially supported, so the mic stays hidden there.
  bool get supported => !kIsWeb;

  bool get configured => EnvConfig.groqConfigured;

  Uri get endpoint {
    final base = EnvConfig.groqBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$base/audio/transcriptions');
  }

  /// Starts recording to a temporary m4a file.
  Future<void> start() async {
    if (!supported) {
      throw const TranscriptionException(
        'Voice input is available in the mobile apps only.',
        code: TranscriptionError.unsupported,
      );
    }
    if (!configured) {
      throw const TranscriptionException(
        'Voice input is not configured. Add a Groq API key to .env.',
        code: TranscriptionError.notConfigured,
      );
    }
    if (_path != null) return;
    _used = true;
    bool allowed;
    try {
      allowed = await _recorder.hasPermission();
    } on Object {
      throw const TranscriptionException(
        'Microphone permission was not granted.',
        code: TranscriptionError.permission,
      );
    }
    if (!allowed) {
      throw const TranscriptionException(
        'Microphone permission was not granted.',
        code: TranscriptionError.permission,
      );
    }
    try {
      final directory = await getTemporaryDirectory();
      final path = '${directory.path}/noor_voice_${_now().millisecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: path,
      );
      _path = path;
    } on Object catch (error) {
      _path = null;
      throw TranscriptionException('Could not start recording: $error');
    }
  }

  /// Stops recording, uploads the clip and returns the transcript.
  ///
  /// [language] is an optional ISO code (`ar` for Arabic). [prompt] is an
  /// optional hint (for example the verse being recited) that steers Whisper's
  /// spelling and vocabulary without being returned itself.
  Future<String> stopAndTranscribe({String? language, String? prompt}) async {
    final path = _path;
    if (path == null) {
      throw const TranscriptionException(
        'No recording was captured.',
        code: TranscriptionError.empty,
      );
    }
    String? recordedPath;
    try {
      recordedPath = await _recorder.stop();
    } on Object catch (error) {
      throw TranscriptionException('Could not stop recording: $error');
    } finally {
      _path = null;
    }
    if (!configured) {
      throw const TranscriptionException(
        'Voice input is not configured. Add a Groq API key to .env.',
        code: TranscriptionError.notConfigured,
      );
    }
    final file = await http.MultipartFile.fromPath(
      'file',
      recordedPath ?? path,
      filename: 'noor_voice.m4a',
    );
    final request = http.MultipartRequest('POST', endpoint)
      ..headers['Authorization'] = 'Bearer ${EnvConfig.groqApiKey}'
      ..fields['model'] = EnvConfig.groqModel;
    if (language != null && language.trim().isNotEmpty) {
      request.fields['language'] = language.trim();
    }
    if (prompt != null && prompt.trim().isNotEmpty) {
      request.fields['prompt'] = prompt.trim();
    }
    request.files.add(file);

    http.Response response;
    try {
      final streamed = await _client.send(request).timeout(const Duration(seconds: 30));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const TranscriptionException(
        'Transcription timed out. Check your connection and try again.',
        code: TranscriptionError.timeout,
      );
    } on http.ClientException {
      throw const TranscriptionException(
        'Transcription failed. Check your connection and try again.',
        code: TranscriptionError.network,
      );
    } on Object catch (error) {
      throw TranscriptionException('Transcription failed: $error');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw TranscriptionException('Transcription failed (${response.statusCode}).');
    }
    try {
      final decoded = jsonDecode(response.body);
      final text = decoded is Map<String, dynamic> ? decoded['text'] as String? : null;
      if (text == null || text.trim().isEmpty) {
        throw const TranscriptionException(
          'Nothing was heard. Try again.',
          code: TranscriptionError.empty,
        );
      }
      return text.trim();
    } on FormatException {
      throw const TranscriptionException('Transcription returned an invalid response.');
    }
  }

  /// Stops and discards an in-progress recording.
  Future<void> cancel() async {
    if (_path == null) return;
    _path = null;
    try {
      await _recorder.stop();
    } on Object {
      // Nothing to clean up if the platform already stopped the recorder.
    }
  }

  Future<void> dispose() async {
    // The recorder only touches the platform plugin after the first use, so an
    // untouched client can be disposed in widget tests without one.
    if (!_used) return;
    await _recorder.dispose();
  }
}
