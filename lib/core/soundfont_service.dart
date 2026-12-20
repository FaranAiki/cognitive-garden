import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:dart_melty_soundfont/dart_melty_soundfont.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

class SoundFontService {
  SoundFontService._();
  static final SoundFontService instance = SoundFontService._();

  static const int _noteSampleRate = 22050;

  Synthesizer? _synthesizer;
  bool _isLoaded = false;
  Future<void>? _loadingFuture;
  final Map<String, Uint8List> _wavCache = <String, Uint8List>{};

  // Prebuilt low-latency SFX (no soundfont needed) to avoid press delay.
  late final Uint8List _clickWav = _buildClickWav();
  late final Uint8List _correctWav = _buildCorrectWav();
  late final Uint8List _incorrectWav = _buildIncorrectWav();

  final List<AudioPlayer> _sfxPlayers = <AudioPlayer>[];
  int _sfxIndex = 0;
  bool _sfxReady = false;
  Future<void>? _sfxWarmFuture;

  bool get isLoaded => _isLoaded;

  /// Pre-create low-latency players so the first SFX is instant.
  Future<void> prewarmSfx() {
    _sfxWarmFuture ??= _ensureSfxPlayers();
    return _sfxWarmFuture!;
  }

  Future<void> _ensureSfxPlayers() async {
    if (_sfxReady) return;
    for (int i = 0; i < 3; i++) {
      final p = AudioPlayer(playerId: 'sfx_$i');
      await p.setPlayerMode(PlayerMode.lowLatency);
      await p.setReleaseMode(ReleaseMode.stop);
      _sfxPlayers.add(p);
    }
    _sfxReady = true;
  }

  AudioPlayer _nextSfxPlayer() {
    if (_sfxPlayers.isEmpty) {
      // Fallback: create on demand (still playable).
      final p = AudioPlayer();
      p.setPlayerMode(PlayerMode.lowLatency);
      p.setReleaseMode(ReleaseMode.stop);
      _sfxPlayers.add(p);
      _sfxReady = true;
    }
    final p = _sfxPlayers[_sfxIndex % _sfxPlayers.length];
    _sfxIndex++;
    return p;
  }

  Future<void> init() {
    if (_isLoaded) return Future<void>.value();
    _loadingFuture ??= _doInit();
    return _loadingFuture!;
  }

  Future<void> _doInit() async {
    try {
      debugPrint('Loading SoundFont asset...');
      final data = await rootBundle.load('assets/sounds/GeneralUser GS v1.471.sf2');
      debugPrint('SoundFont asset loaded. Size: ${data.lengthInBytes} bytes. Initializing Synthesizer...');
      // Yield a frame so loading UI can paint before the heavy synchronous parse.
      await Future<void>.delayed(const Duration(milliseconds: 16));
      _synthesizer = Synthesizer.loadByteData(
        data,
        SynthesizerSettings(
          sampleRate: 22050,
          blockSize: 64,
          maximumPolyphony: 16,
          enableReverbAndChorus: false,
        ),
      );
      _isLoaded = true;
      debugPrint('SoundFont Synthesizer loaded successfully.');
    } catch (e) {
      debugPrint('Error loading SoundFont: $e');
      _loadingFuture = null; // allow retry
    }
  }

  /// Synthesizes a MIDI note and returns a WAV byte array.
  /// [midiKey] MIDI key number (e.g., 60 for C4).
  /// [instrument] MIDI program number (0 for Piano, etc.).
  /// [duration] duration of the sound in seconds.
  Uint8List generateWavBytes(int midiKey, {int instrument = 0, double duration = 1.5}) {
    if (!_isLoaded || _synthesizer == null) {
      throw StateError('SoundFontService is not loaded. Call init() first.');
    }

    final key = '$instrument|$midiKey|${duration.toStringAsFixed(3)}';
    final cached = _wavCache[key];
    if (cached != null) return cached;

    final synth = _synthesizer!;
    synth.noteOffAll(immediate: true);
    synth.selectPreset(channel: 0, preset: instrument);
    synth.noteOn(channel: 0, key: midiKey, velocity: 100);

    const sampleRate = _noteSampleRate;
    final numSamples = (sampleRate * duration).toInt();
    final buf16 = ArrayInt16.zeros(numShorts: numSamples);

    synth.renderMonoInt16(buf16);
    synth.noteOffAll(immediate: true);

    final pcmBytes = buf16.bytes.buffer.asUint8List();
    final wav = _pcmToWav(pcmBytes, sampleRate, 1, 16);
    if (_wavCache.length > 128) _wavCache.clear();
    _wavCache[key] = wav;
    return wav;
  }

  /// Returns a short positive feedback chime (prebuilt for instant playback).
  Uint8List generateCorrectChime({int instrument = 0}) => _correctWav;

  /// Returns a short negative feedback buzz (prebuilt for instant playback).
  Uint8List generateIncorrectChime({int instrument = 0}) => _incorrectWav;

  /// Plays the correct chime sound.
  Future<void> playCorrect({int instrument = 0}) async {
    try {
      await prewarmSfx();
      final p = _nextSfxPlayer();
      await p.stop();
      await p.play(BytesSource(_correctWav));
    } catch (e) {
      debugPrint('Error playing correct sound feedback: $e');
    }
  }

  /// Plays the incorrect buzz sound.
  Future<void> playIncorrect({int instrument = 0}) async {
    try {
      await prewarmSfx();
      final p = _nextSfxPlayer();
      await p.stop();
      await p.play(BytesSource(_incorrectWav));
    } catch (e) {
      debugPrint('Error playing incorrect sound feedback: $e');
    }
  }

  /// Plays a short button click tick sound.
  Future<void> playClick({int instrument = 0}) async {
    try {
      await prewarmSfx();
      final p = _nextSfxPlayer();
      await p.stop();
      await p.play(BytesSource(_clickWav));
    } catch (e) {
      debugPrint('Error playing click sound feedback: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Procedural SFX (fast, no SoundFont dependency)
  // ---------------------------------------------------------------------------

  Uint8List _buildClickWav() {
    const sr = 22050;
    const dur = 0.035;
    final n = (sr * dur).toInt();
    final samples = List<double>.filled(n, 0);
    for (int i = 0; i < n; i++) {
      final t = i / sr;
      final env = math.exp(-t * 180);
      samples[i] = math.sin(2 * math.pi * 1200 * t) * 0.30 * env;
    }
    return _buildPcmWav(samples, sr);
  }

  Uint8List _buildCorrectWav() {
    const sr = 22050;
    const dur = 0.22;
    final n = (sr * dur).toInt();
    final samples = List<double>.filled(n, 0);
    for (int i = 0; i < n; i++) {
      final t = i / sr;
      final env = math.min(1.0, t / 0.008) * math.exp(-t * 9);
      final a = math.sin(2 * math.pi * 880 * t); // A5
      final b = math.sin(2 * math.pi * 1320 * t); // E6
      final mix = t < 0.07 ? a : (a * 0.35 + b * 0.65);
      samples[i] = mix * 0.26 * env;
    }
    return _buildPcmWav(samples, sr);
  }

  Uint8List _buildIncorrectWav() {
    const sr = 22050;
    const dur = 0.20;
    final n = (sr * dur).toInt();
    final samples = List<double>.filled(n, 0);
    for (int i = 0; i < n; i++) {
      final t = i / sr;
      final env = math.min(1.0, t / 0.008) * math.exp(-t * 10);
      final a = math.sin(2 * math.pi * 220 * t);
      final b = math.sin(2 * math.pi * 233.08 * t); // dissonant
      samples[i] = (a + b) * 0.16 * env;
    }
    return _buildPcmWav(samples, sr);
  }

  Uint8List _buildPcmWav(List<double> samples, int sampleRate) {
    final pcm = Uint8List(samples.length * 2);
    final bd = ByteData.view(pcm.buffer);
    for (int i = 0; i < samples.length; i++) {
      final v = (samples[i].clamp(-1.0, 1.0) * 32767).round();
      bd.setInt16(i * 2, v, Endian.little);
    }
    return _pcmToWav(pcm, sampleRate, 1, 16);
  }

  Uint8List _pcmToWav(Uint8List pcmBytes, int sampleRate, int numChannels, int bitsPerSample) {
    final header = Uint8List(44);
    final fileLength = pcmBytes.length + 36;
    final byteRate = sampleRate * numChannels * (bitsPerSample ~/ 8);
    final blockAlign = numChannels * (bitsPerSample ~/ 8);

    final bd = ByteData.view(header.buffer);

    // "RIFF"
    bd.setUint8(0, 0x52); // R
    bd.setUint8(1, 0x49); // I
    bd.setUint8(2, 0x46); // F
    bd.setUint8(3, 0x46); // F

    // File size - 8
    bd.setUint32(4, fileLength, Endian.little);

    // "WAVE"
    bd.setUint8(8, 0x57); // W
    bd.setUint8(9, 0x41); // A
    bd.setUint8(10, 0x56); // V
    bd.setUint8(11, 0x45); // E

    // "fmt "
    bd.setUint8(12, 0x66); // f
    bd.setUint8(13, 0x6D); // m
    bd.setUint8(14, 0x74); // t
    bd.setUint8(15, 0x20); //

    // Subchunk1Size (16 for PCM)
    bd.setUint32(16, 16, Endian.little);

    // AudioFormat (1 for PCM)
    bd.setUint16(20, 1, Endian.little);

    // NumChannels
    bd.setUint16(22, numChannels, Endian.little);

    // SampleRate
    bd.setUint32(24, sampleRate, Endian.little);

    // ByteRate
    bd.setUint32(28, byteRate, Endian.little);

    // BlockAlign
    bd.setUint16(32, blockAlign, Endian.little);

    // BitsPerSample
    bd.setUint16(34, bitsPerSample, Endian.little);

    // "data"
    bd.setUint8(36, 0x64); // d
    bd.setUint8(37, 0x61); // a
    bd.setUint8(38, 0x74); // t
    bd.setUint8(39, 0x61); // a

    // Subchunk2Size (data size)
    bd.setUint32(40, pcmBytes.length, Endian.little);

    final wavBytes = Uint8List(44 + pcmBytes.length);
    wavBytes.setRange(0, 44, header);
    wavBytes.setRange(44, wavBytes.length, pcmBytes);
    return wavBytes;
  }
}
