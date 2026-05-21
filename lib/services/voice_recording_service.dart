import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';

enum RecordingState {
  idle,
  recording,
  processing,
  cancelled,
  error,
}

class RecordingResult {
  final Uint8List? audioData;
  final String? wavBase64;
  final String? error;

  const RecordingResult({
    this.audioData,
    this.wavBase64,
    this.error,
  });
}

class VoiceRecordingService {
  static const int sampleRate = 16000;
  static const int sampleBits = 16;
  static const int channelCount = 1;

  Process? _process;
  Uint8List? _lastRecordedData;

  final _recordingStateController = StreamController<RecordingState>.broadcast();
  final _recordingAmplitudeController = StreamController<double>.broadcast();

  Stream<RecordingState> get recordingStateStream => _recordingStateController.stream;
  Stream<double> get recordingAmplitudeStream => _recordingAmplitudeController.stream;

  Future<bool> hasRecordPermission() async {
    // On Android, check via permission_handler
    // On iOS, microphone permission is handled via Info.plist
    // Default to true for now; real implementation would check platform-specific permissions
    return true;
  }

  Future<Uint8List?> startRecording() async {
    try {
      _recordingStateController.add(RecordingState.recording);

      // Use arecord on Linux, sox on macOS, or platform channels for Android/iOS
      // This is a cross-platform approach using sox/ffmpeg if available
      _process = await Process.start(
        'sox',
        [
          '-d',           // use default audio device
          '-r', '$sampleRate',
          '-t', 'raw',
          '-e', 'signed-integer',
          '-b', '$sampleBits',
          '-c', '$channelCount',
          '-',           // output to stdout
        ],
        mode: ProcessStartMode.normal,
      );

      final audioData = <int>[];

      await for (final chunk in _process!.stdout) {
        audioData.addAll(chunk);
        // Update amplitude (simple approach)
        if (chunk.isNotEmpty) {
          final maxAmp = chunk
              .map((b) => (b > 127 ? b - 256 : b).abs())
              .fold<int>(0, (a, b) => a > b ? a : b);
          _recordingAmplitudeController.add(maxAmp / 128.0);
        }
      }

      await _process!.exitCode;
      final data = Uint8List.fromList(audioData);
      _lastRecordedData = data;
      return data;
    } catch (e) {
      _recordingStateController.add(RecordingState.error);
      return null;
    }
  }

  void stopRecording() {
    _recordingStateController.add(RecordingState.idle);
    _process?.kill();
    _process = null;
  }

  void cancelRecording() {
    _recordingStateController.add(RecordingState.cancelled);
    _process?.kill();
    _process = null;
  }

  void setProcessing() {
    _recordingStateController.add(RecordingState.processing);
  }

  void setIdle() {
    _recordingStateController.add(RecordingState.idle);
    _recordingAmplitudeController.add(0.0);
  }

  String? pcmToWavBase64(Uint8List pcmData) {
    try {
      final wavData = _pcmToWav(pcmData);
      return base64Encode(wavData);
    } catch (e) {
      return null;
    }
  }

  Uint8List _pcmToWav(Uint8List pcmData) {
    final byteRate = sampleRate * channelCount * (sampleBits ~/ 8);
    final dataSize = pcmData.length;
    final fileSize = 44 + dataSize;

    final header = ByteData(44);
    int offset = 0;

    // RIFF chunk descriptor
    header.setUint8(offset++, 0x52); // R
    header.setUint8(offset++, 0x49); // I
    header.setUint8(offset++, 0x46); // F
    header.setUint8(offset++, 0x46); // F
    header.setUint32(offset, fileSize, Endian.little);
    offset += 4;
    header.setUint8(offset++, 0x57); // W
    header.setUint8(offset++, 0x41); // A
    header.setUint8(offset++, 0x56); // V
    header.setUint8(offset++, 0x45); // E

    // fmt sub-chunk
    header.setUint8(offset++, 0x66); // f
    header.setUint8(offset++, 0x6D); // m
    header.setUint8(offset++, 0x74); // t
    header.setUint8(offset++, 0x20); // space
    header.setUint32(offset, 16, Endian.little); // Subchunk1Size
    offset += 4;
    header.setUint16(offset, 1, Endian.little); // AudioFormat (PCM)
    offset += 2;
    header.setUint16(offset, channelCount, Endian.little);
    offset += 2;
    header.setUint32(offset, sampleRate, Endian.little);
    offset += 4;
    header.setUint32(offset, byteRate, Endian.little);
    offset += 4;
    header.setUint16(offset, channelCount * (sampleBits ~/ 8), Endian.little); // BlockAlign
    offset += 2;
    header.setUint16(offset, sampleBits, Endian.little);
    offset += 2;

    // data sub-chunk
    header.setUint8(offset++, 0x64); // d
    header.setUint8(offset++, 0x61); // a
    header.setUint8(offset++, 0x74); // t
    header.setUint8(offset++, 0x61); // a
    header.setUint32(offset, dataSize, Endian.little);

    return Uint8List.fromList([...header.buffer.asUint8List(), ...pcmData]);
  }

  void close() {
    _process?.kill();
    _recordingStateController.close();
    _recordingAmplitudeController.close();
  }
}
