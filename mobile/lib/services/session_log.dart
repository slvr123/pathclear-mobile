import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../model/segmentation.dart';

enum TestSource {
  glasses,
  glassesPreview,
  simulation,
  sample,
  photo,
  phoneCamera,
  distanceCheck,
}

class TestSession {
  TestSession(this.source, this.started);
  final TestSource source;
  final DateTime started;
  DateTime? ended;
  int alerts = 0, interruptions = 0, frames = 0, totalMs = 0, dropped = 0;
  final rows = <List<String>>[];
  String get mean => frames == 0 ? '' : (totalMs / frames).toStringAsFixed(1);
  void record(DateTime at, String event, [String detail = '', String ms = '']) {
    if (rows.length == 200) {
      rows.removeAt(0);
      dropped++;
    }
    rows.add([at.toUtc().toIso8601String(), event, detail, ms]);
  }

  Map<String, dynamic> toJson() => {
    'source': source.name,
    'started': started.toUtc().toIso8601String(),
    'ended': ended?.toUtc().toIso8601String(),
    'alerts': alerts,
    'interruptions': interruptions,
    'frames': frames,
    'ms': totalMs,
    'dropped': dropped,
    'rows': rows,
  };
  factory TestSession.fromJson(Map<String, dynamic> map) {
    final session = TestSession(
      TestSource.values.byName(map['source']),
      DateTime.parse(map['started']),
    );
    session.ended = DateTime.parse(map['ended']);
    session.alerts = map['alerts'];
    session.interruptions = map['interruptions'];
    session.frames = map['frames'];
    session.totalMs = map['ms'];
    session.dropped = map['dropped'];
    for (final row in map['rows'] as List) {
      session.rows.add(List<String>.from(row as List));
    }
    return session;
  }
}

/// Stores measurements and class names only. No images, network names or device IDs.
class SessionLog extends ChangeNotifier {
  SessionLog({this.storage, DateTime Function()? clock})
    : clock = clock ?? DateTime.now;
  static const _key = 'pathclear.sessions.v1';
  final SharedPreferencesAsync? storage;
  final DateTime Function() clock;
  final history = <TestSession>[];
  TestSession? current;
  bool storageError = false, _disposed = false;
  Future<void> _writes = Future.value();
  Future<void> get flushed => _writes;

  Future<void> load() async {
    try {
      final raw = await storage?.getString(_key);
      if (raw == null || _disposed) return;
      final list = (jsonDecode(raw) as List)
          .take(20)
          .map((v) => TestSession.fromJson(v))
          .toList();
      history
        ..clear()
        ..addAll(list);
    } catch (_) {
      storageError = true;
    }
  }

  void begin(TestSource source) {
    finish();
    current = TestSession(source, clock());
  }

  void alert(String type) {
    final run = current;
    if (run == null) return;
    run.alerts++;
    run.record(
      clock(),
      run.source == TestSource.simulation ? 'example' : 'alert_command',
      type,
    );
  }

  void connection(bool connected) {
    final run = current;
    if (run == null ||
        (run.source != TestSource.glasses &&
            run.source != TestSource.glassesPreview)) {
      return;
    }
    if (!connected) run.interruptions++;
    run.record(clock(), connected ? 'bluetooth_restored' : 'bluetooth_lost');
  }

  void frame(Analysis analysis) {
    final run = current;
    if (run == null) return;
    run.frames++;
    run.totalMs += analysis.inferenceMs;
    run.record(
      clock(),
      'prediction',
      analysis.leadingClasses.map((i) => classNames[i]).join(' | '),
      analysis.inferenceMs.toString(),
    );
  }

  void finish() {
    final run = current;
    current = null;
    if (run == null || run.rows.isEmpty && run.source != TestSource.glasses) {
      return;
    }
    run.ended = clock();
    history.insert(0, run);
    if (history.length > 20) history.removeLast();
    _save();
  }

  Future<void> clear() {
    history.clear();
    return _save();
  }

  Future<void> _save() {
    if (!_disposed) notifyListeners();
    // Serialize quick stop / clear sequences so an old save cannot restore deleted rows.
    return _writes = _writes.then((_) async {
      try {
        await storage?.setString(_key, jsonEncode(history));
        storageError = false;
      } catch (_) {
        storageError = true;
      }
      if (!_disposed) notifyListeners();
    });
  }

  String get csv {
    final lines = <List<String>>[
      [
        'source',
        'start_utc',
        'end_utc',
        'alerts_or_examples',
        'bluetooth_losses',
        'frames',
        'mean_inference_ms',
        'omitted_rows',
        'time_utc',
        'event',
        'detail',
        'inference_ms',
      ],
      for (final run in history)
        for (final row
            in run.rows.isEmpty
                ? [
                    ['', 'session', '', ''],
                  ]
                : run.rows)
          [
            run.source.name,
            run.started.toUtc().toIso8601String(),
            run.ended!.toUtc().toIso8601String(),
            '${run.alerts}',
            '${run.interruptions}',
            '${run.frames}',
            run.mean,
            '${run.dropped}',
            ...row,
          ],
    ];
    String quote(String s) => '"${s.replaceAll('"', '""')}"';
    return lines.map((line) => line.map(quote).join(',')).join('\r\n');
  }

  Future<bool> export() async =>
      await const MethodChannel(
        'pathclear/tools',
      ).invokeMethod<bool>('saveCsv', csv) ??
      false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
