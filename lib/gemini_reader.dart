import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'bible.dart';
import 'online.dart';

/// The TTS response has no verse timestamps. Weight by spoken text length.
class VerseTimeline {
  VerseTimeline(List<Verse> verses)
      : weights = verses.map((v) => (v.text.trim().runes.length + 8).clamp(1, 100000).toInt()).toList();
  final List<int> weights;
  int get total => weights.fold(0, (a, b) => a + b);
  int indexAt(int position, int duration) {
    if (weights.isEmpty || duration <= 0) return 0;
    final target = position.clamp(0, duration) * total / duration;
    var end = 0;
    for (var i = 0; i < weights.length; i++) {
      end += weights[i];
      if (target < end) return i;
    }
    return weights.length - 1;
  }
  int startAt(int index, int duration) {
    if (weights.isEmpty || duration <= 0) return 0;
    return (weights.take(index.clamp(0, weights.length).toInt()).fold(0, (a, b) => a + b) * duration / total).round();
  }
}

/// Preserve verse boundaries and avoid oversized TTS requests on long chapters.
List<List<Verse>> narrationChunks(List<Verse> verses, {int limit = 6000}) {
  final result = <List<Verse>>[];
  var chunk = <Verse>[];
  var length = 0;
  for (final verse in verses) {
    if (chunk.isNotEmpty && length + verse.text.length + 1 > limit) {
      result.add(chunk); chunk = <Verse>[]; length = 0;
    }
    chunk.add(verse); length += verse.text.length + 1;
  }
  if (chunk.isNotEmpty) result.add(chunk);
  return result;
}

/// Single playback owner. Generation may finish after cancellation, but cannot
/// start a stale recording. Poll only while playback is active.
class GeminiReader extends ChangeNotifier {
  GeminiReader(this.gemini);
  final Gemini gemini;
  List<List<Verse>> _chunks = [];
  int _chunk = 0, _epoch = 0;
  Timer? _timer;
  bool _closed = false, _polling = false, _command = false;
  bool active = false, generating = false, playing = false, ready = false;
  int position = 0, duration = 0;
  String? error;
  File? file;
  VerseTimeline? _timeline;
  List<Verse> get verses => _chunks.isEmpty ? const [] : _chunks[_chunk];
  String? get currentVerse => !ready || verses.isEmpty ? null : verses[_timeline!.indexAt(position, duration)].number;
  List<Verse> get selection => _chunks.expand((chunk)=>chunk).toList();
  int get part => _chunk + 1;
  int get parts => _chunks.length;
  void _emit() { if (!_closed) notifyListeners(); }
  bool _valid(int epoch) => !_closed && epoch == _epoch;

  Future<void> start(List<Verse> selection) async {
    stop();
    if (_closed || selection.isEmpty) return;
    _chunks = narrationChunks(selection);
    _chunk = 0;
    active = true; error = null;
    await _generate(_epoch);
  }
  Future<void> _generate(int epoch) async {
    if (!_valid(epoch)) return;
    generating = true; ready = false; playing = false; file = null;
    position = 0; duration = 0; _timeline = VerseTimeline(verses); _emit();
    try {
      final clip = await gemini.audio(verses.map((v) => v.text).join('\n'));
      if (!_valid(epoch)) return;
      file = clip;
      await native.invokeMethod<void>('play', {'path': clip.path});
      if (!_valid(epoch)) return;
      generating = false; _emit();
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(milliseconds: 300), (_) => unawaited(_poll(epoch)));
      await _poll(epoch);
    } catch (e) { if (_valid(epoch)) _fail(friendly(e)); }
  }
  Future<void> _poll(int epoch) async {
    if (!_valid(epoch) || _polling || _command) return;
    _polling = true;
    try {
      final status = await native.invokeMapMethod<String, dynamic>('audioStatus');
      if (!_valid(epoch) || _command) return;
      if(status == null) { _fail('Estado da reprodução indisponível.'); return; }
      final state = status['state'];
      if (state == 'error' || state == 'idle') { _fail('Não foi possível reproduzir o áudio.'); return; }
      duration = (status['duration'] as num?)?.toInt() ?? 0;
      position = ((status['position'] as num?)?.toInt() ?? 0).clamp(0, duration).toInt();
      ready = duration > 0 && state != 'preparing';
      playing = state == 'playing';
      if (state == 'completed') {
        _timer?.cancel();
        if (_chunk + 1 < _chunks.length) {
          _chunk++; _polling = false;
          unawaited(_generate(epoch)); return;
        }
        active = false;
      }
      _emit();
    } catch (e) { if (_valid(epoch)) _fail(friendly(e)); }
    finally { _polling = false; }
  }
  void _fail(String message) {
    _timer?.cancel(); active = false; generating = false; ready = false; playing = false;
    error = message; unawaited(_stopNative()); _emit();
  }
  Future<void> _stopNative() async { try { await native.invokeMethod<void>('stop'); } catch (_) {} }
  void stop() {
    _epoch++; _timer?.cancel();
    active = false; generating = false; playing = false; ready = false;
    file = null; position = 0; duration = 0; error = null;
    unawaited(_stopNative()); _emit();
  }
  Future<void> toggle() async {
    if (!active || !ready || _command) return;
    final epoch = _epoch; _command = true;
    try { await native.invokeMethod<void>(playing ? 'pauseAudio' : 'resumeAudio'); }
    catch (e) { if (_valid(epoch)) _fail(friendly(e)); }
    finally { _command = false; }
    await _poll(epoch);
  }
  Future<void> seek(int ms) async {
    if (!active || !ready || _command) return;
    final epoch = _epoch; _command = true;
    try { await native.invokeMethod<void>('seekAudio', {'position': ms.clamp(0, duration).toInt()}); }
    catch (e) { if (_valid(epoch)) _fail(friendly(e)); }
    finally { _command = false; }
    await _poll(epoch);
  }
  Future<void> share() async {
    final clip = file; if (clip == null) return;
    final epoch = _epoch;
    try { await native.invokeMethod<void>('shareAudio', {'path': clip.path}); }
    catch (e) { if(_valid(epoch)){ error = friendly(e); _emit(); } }
  }
  @override void dispose() { _closed = true; _epoch++; _timer?.cancel(); unawaited(_stopNative()); super.dispose(); }
}
