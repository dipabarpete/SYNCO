import 'dart:async';
import 'dart:io' show Platform;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Must be replaced by real BLE (`BleWatchConnection`) before production release.
const bool kSimulateWatchConnection = true;

enum KyraDisconnectReason {
  user,
  bluetoothOff,
}

enum KyraWatchStage {
  disconnected,
  connecting,
  connected,
  failed,
  disconnecting,
}

/// Live data status while Kyra is connected.
enum KyraWatchDataStatus {
  waiting,
  offline,
  live,
}

enum BluetoothGateStatus {
  ready,
  off,
  permissionDenied,
  unavailable,
}

/// Live reading from Firestore `kyra_watch/live`.
/// Never logged to console.
class KyraWatchReading {
  final int activeSeconds;
  final int? bpm;
  final bool bpmValid;
  final String? hrSource;
  final bool isSleeping;
  final String? motion;
  final int sleepHours;
  final int sleepMinutes;
  final int? spo2;
  final bool spo2Valid;
  final int steps;
  final bool hasSteps;
  final int uptimeMs;

  const KyraWatchReading({
    required this.activeSeconds,
    required this.bpm,
    required this.bpmValid,
    required this.hrSource,
    this.isSleeping = false,
    required this.motion,
    this.sleepHours = 0,
    this.sleepMinutes = 0,
    required this.spo2,
    required this.spo2Valid,
    this.steps = 0,
    this.hasSteps = true,
    required this.uptimeMs,
  });

  bool get hasValidVitals => bpmValid || spo2Valid;

  static int? _parseNonNegativeInt(dynamic v) {
    if (v is! num || !v.isFinite || v < 0) return null;
    return v.toInt();
  }

  static KyraWatchReading? fromMap(Map<String, dynamic>? data) {
    if (data == null) return null;
    final uptime = _parseNonNegativeInt(data['uptimeMs']);
    if (uptime == null) return null;

    final parsedSteps = _parseNonNegativeInt(data['steps']);
    final parsedSleepHours = _parseNonNegativeInt(data['sleepHours']) ?? 0;
    final parsedSleepMinutes = _parseNonNegativeInt(data['sleepMinutes']) ?? 0;

    return KyraWatchReading(
      activeSeconds: _parseNonNegativeInt(data['activeSeconds']) ?? 0,
      bpm: _parseNonNegativeInt(data['bpm']),
      bpmValid: data['bpmValid'] == true,
      hrSource: data['hrSource']?.toString(),
      isSleeping: data['isSleeping'] == true,
      motion: data['motion']?.toString(),
      sleepHours: parsedSleepHours,
      sleepMinutes: parsedSleepMinutes,
      spo2: _parseNonNegativeInt(data['spo2']),
      spo2Valid: data['spo2Valid'] == true,
      steps: parsedSteps ?? 0,
      hasSteps: parsedSteps != null,
      uptimeMs: uptime,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is KyraWatchReading &&
        other.activeSeconds == activeSeconds &&
        other.bpm == bpm &&
        other.bpmValid == bpmValid &&
        other.hrSource == hrSource &&
        other.isSleeping == isSleeping &&
        other.motion == motion &&
        other.sleepHours == sleepHours &&
        other.sleepMinutes == sleepMinutes &&
        other.spo2 == spo2 &&
        other.spo2Valid == spo2Valid &&
        other.steps == steps &&
        other.hasSteps == hasSteps &&
        other.uptimeMs == uptimeMs;
  }

  @override
  int get hashCode => Object.hash(
        activeSeconds,
        bpm,
        bpmValid,
        hrSource,
        isSleeping,
        motion,
        sleepHours,
        sleepMinutes,
        spo2,
        spo2Valid,
        steps,
        hasSteps,
        uptimeMs,
      );
}

class WatchConnectionSnapshot {
  final KyraWatchStage stage;
  final KyraWatchDataStatus dataStatus;
  final KyraWatchReading? reading;
  final String? errorMessage;
  final bool hasFirestoreError;
  final KyraDisconnectReason? disconnectReason;

  const WatchConnectionSnapshot({
    this.stage = KyraWatchStage.disconnected,
    this.dataStatus = KyraWatchDataStatus.waiting,
    this.reading,
    this.errorMessage,
    this.hasFirestoreError = false,
    this.disconnectReason,
  });

  WatchConnectionSnapshot copyWith({
    KyraWatchStage? stage,
    KyraWatchDataStatus? dataStatus,
    KyraWatchReading? reading,
    bool clearReading = false,
    String? errorMessage,
    bool clearError = false,
    bool? hasFirestoreError,
    KyraDisconnectReason? disconnectReason,
    bool clearDisconnectReason = false,
  }) {
    return WatchConnectionSnapshot(
      stage: stage ?? this.stage,
      dataStatus: dataStatus ?? this.dataStatus,
      reading: clearReading ? null : (reading ?? this.reading),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      hasFirestoreError: hasFirestoreError ?? this.hasFirestoreError,
      disconnectReason: clearDisconnectReason
          ? null
          : (disconnectReason ?? this.disconnectReason),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WatchConnectionSnapshot &&
        other.stage == stage &&
        other.dataStatus == dataStatus &&
        other.reading == reading &&
        other.errorMessage == errorMessage &&
        other.hasFirestoreError == hasFirestoreError &&
        other.disconnectReason == disconnectReason;
  }

  @override
  int get hashCode => Object.hash(
        stage,
        dataStatus,
        reading,
        errorMessage,
        hasFirestoreError,
        disconnectReason,
      );
}

/// Evaluates `waiting` / `offline` / `live` with a ~3s debounce
/// so transient fluctuations do not flicker the 4-card merge animation.
class WatchDataStatusEvaluator {
  final Duration waitingWindow;
  final Duration offlineAfter;
  final Duration debounceDuration;

  DateTime? _connectedAt;
  int? _lastUptimeMs;
  DateTime? _lastUptimeChangeAt;

  KyraWatchDataStatus _committed = KyraWatchDataStatus.waiting;
  KyraWatchDataStatus? _pending;
  DateTime? _pendingSince;

  WatchDataStatusEvaluator({
    this.waitingWindow = const Duration(seconds: 5),
    this.offlineAfter = const Duration(seconds: 10),
    this.debounceDuration = const Duration(seconds: 3),
  });

  KyraWatchDataStatus get current => _committed;

  void reset(DateTime now) {
    _connectedAt = now;
    _lastUptimeMs = null;
    _lastUptimeChangeAt = null;
    _committed = KyraWatchDataStatus.waiting;
    _pending = null;
    _pendingSince = null;
  }

  KyraWatchDataStatus evaluate({
    required KyraWatchReading? reading,
    required bool hasFirestoreError,
    required DateTime now,
  }) {
    final raw = _computeRaw(
      reading: reading,
      hasFirestoreError: hasFirestoreError,
      now: now,
    );

    // Waiting transitions immediately once data arrives or waiting window ends.
    if (_committed == KyraWatchDataStatus.waiting &&
        raw != KyraWatchDataStatus.waiting) {
      if (raw == KyraWatchDataStatus.live) {
        _committed = KyraWatchDataStatus.live;
        _pending = null;
        _pendingSince = null;
        return _committed;
      }
    }

    if (raw == _committed) {
      _pending = null;
      _pendingSince = null;
      return _committed;
    }

    if (_pending != raw) {
      _pending = raw;
      _pendingSince = now;
      return _committed;
    }

    if (_pendingSince != null &&
        now.difference(_pendingSince!) >= debounceDuration) {
      _committed = raw;
      _pending = null;
      _pendingSince = null;
    }
    return _committed;
  }

  KyraWatchDataStatus _computeRaw({
    required KyraWatchReading? reading,
    required bool hasFirestoreError,
    required DateTime now,
  }) {
    if (hasFirestoreError) {
      return KyraWatchDataStatus.offline;
    }

    final connectedAt = _connectedAt ?? now;
    if (reading == null) {
      if (now.difference(connectedAt) < waitingWindow) {
        return KyraWatchDataStatus.waiting;
      }
      return KyraWatchDataStatus.offline;
    }

    if (_lastUptimeMs == null || _lastUptimeMs != reading.uptimeMs) {
      _lastUptimeMs = reading.uptimeMs;
      _lastUptimeChangeAt = now;
    }

    final lastChange = _lastUptimeChangeAt ?? now;
    if (now.difference(lastChange) > offlineAfter) {
      return KyraWatchDataStatus.offline;
    }

    return KyraWatchDataStatus.live;
  }
}

/// Abstract watch connection interface.
/// Implement `BleWatchConnection` here when real BLE GATT UUIDs are finalized.
abstract class WatchConnection {
  Stream<WatchConnectionSnapshot> get stateStream;
  WatchConnectionSnapshot get currentSnapshot;

  Future<bool> connect();
  Future<void> disconnect({
    KyraDisconnectReason reason = KyraDisconnectReason.user,
  });
  Future<void> retryListener();
  void dispose();
}

/// Prototype watch connection that reads `kyra_watch/live` from Firestore
/// ONLY while explicitly connected by the user.
class SimulatedWatchConnection implements WatchConnection {
  final FirebaseFirestore _firestore;
  final DateTime Function() _now;

  final StreamController<WatchConnectionSnapshot> _controller =
      StreamController<WatchConnectionSnapshot>.broadcast();
  final WatchDataStatusEvaluator _evaluator = WatchDataStatusEvaluator();

  WatchConnectionSnapshot _snapshot = const WatchConnectionSnapshot();
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _docSub;
  Timer? _tickTimer;
  KyraWatchReading? _latestReading;
  bool _hasFirestoreError = false;
  bool _disposed = false;

  SimulatedWatchConnection({
    FirebaseFirestore? firestore,
    DateTime Function()? now,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _now = now ?? DateTime.now;

  @override
  Stream<WatchConnectionSnapshot> get stateStream => _controller.stream;

  @override
  WatchConnectionSnapshot get currentSnapshot => _snapshot;

  void _emit(WatchConnectionSnapshot next) {
    if (_disposed || next == _snapshot) return;
    _snapshot = next;
    _controller.add(next);
  }

  @override
  Future<bool> connect() async {
    if (_disposed) return false;
    if (kDebugMode) {
      debugPrint(
        'Kyra Watch: simulated connection started (kSimulateWatchConnection=$kSimulateWatchConnection)',
      );
    }

    await _cleanupListeners();
    _latestReading = null;
    _hasFirestoreError = false;
    _evaluator.reset(_now());

    _emit(
      const WatchConnectionSnapshot(
        stage: KyraWatchStage.connected,
        dataStatus: KyraWatchDataStatus.waiting,
      ),
    );

    _startListener();
    return true;
  }

  void _startListener() {
    _docSub = _firestore
        .collection('kyra_watch')
        .doc('live')
        .snapshots()
        .listen(
      (doc) {
        if (_disposed || _snapshot.stage != KyraWatchStage.connected) return;
        _hasFirestoreError = false;
        _latestReading = KyraWatchReading.fromMap(doc.data());
        _recomputeAndEmit();
      },
      onError: (_) {
        if (_disposed || _snapshot.stage != KyraWatchStage.connected) return;
        _hasFirestoreError = true;
        _latestReading = null;
        _recomputeAndEmit();
      },
    );

    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed || _snapshot.stage != KyraWatchStage.connected) return;
      _recomputeAndEmit();
    });
  }

  void _recomputeAndEmit() {
    final nextStatus = _evaluator.evaluate(
      reading: _latestReading,
      hasFirestoreError: _hasFirestoreError,
      now: _now(),
    );
    _emit(
      _snapshot.copyWith(
        stage: KyraWatchStage.connected,
        dataStatus: nextStatus,
        reading: _latestReading,
        clearReading: _latestReading == null,
        hasFirestoreError: _hasFirestoreError,
        clearError: !_hasFirestoreError,
      ),
    );
  }

  @override
  Future<void> retryListener() async {
    if (_disposed || _snapshot.stage != KyraWatchStage.connected) return;
    await _cleanupListeners();
    _hasFirestoreError = false;
    _latestReading = null;
    _evaluator.reset(_now());
    _emit(
      const WatchConnectionSnapshot(
        stage: KyraWatchStage.connected,
        dataStatus: KyraWatchDataStatus.waiting,
      ),
    );
    _startListener();
  }

  @override
  Future<void> disconnect({
    KyraDisconnectReason reason = KyraDisconnectReason.user,
  }) async {
    if (_disposed) return;
    await _cleanupListeners();
    _latestReading = null;
    _hasFirestoreError = false;
    _emit(
      WatchConnectionSnapshot(
        stage: KyraWatchStage.disconnected,
        dataStatus: KyraWatchDataStatus.waiting,
        disconnectReason: reason,
      ),
    );
  }

  Future<void> _cleanupListeners() async {
    _tickTimer?.cancel();
    _tickTimer = null;
    await _docSub?.cancel();
    _docSub = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _cleanupListeners();
    _controller.close();
  }
}

/// Placeholder for the real BLE implementation to replace [SimulatedWatchConnection].
/// TODO: Implement `BleWatchConnection implements WatchConnection` once GATT UUIDs are ready.
WatchConnection createWatchConnection() {
  if (kSimulateWatchConnection) {
    return SimulatedWatchConnection();
  }
  return SimulatedWatchConnection();
}

/// Thin wrapper over FlutterBluePlus with full try/catch safety.
class BluetoothAdapterBridge {
  const BluetoothAdapterBridge();

  Stream<BluetoothAdapterState> get adapterStateStream {
    if (kIsWeb) {
      return const Stream<BluetoothAdapterState>.empty();
    }
    try {
      return FlutterBluePlus.adapterState;
    } catch (_) {
      return const Stream<BluetoothAdapterState>.empty();
    }
  }

  Future<BluetoothGateStatus> checkGate({bool requestEnable = false}) async {
    if (kIsWeb) return BluetoothGateStatus.unavailable;
    try {
      final supported = await FlutterBluePlus.isSupported;
      if (!supported) return BluetoothGateStatus.unavailable;

      if (requestEnable && Platform.isAndroid) {
        try {
          await FlutterBluePlus.turnOn();
        } catch (_) {
          // User declined or permission denied; fall through to state check.
        }
      }

      final state = await FlutterBluePlus.adapterState.first.timeout(
        const Duration(seconds: 3),
        onTimeout: () => BluetoothAdapterState.unknown,
      );

      if (state == BluetoothAdapterState.unauthorized) {
        return BluetoothGateStatus.permissionDenied;
      }
      if (state == BluetoothAdapterState.on) {
        return BluetoothGateStatus.ready;
      }
      if (state == BluetoothAdapterState.unavailable) {
        return BluetoothGateStatus.unavailable;
      }
      return BluetoothGateStatus.off;
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('permission') || msg.contains('denied')) {
        return BluetoothGateStatus.permissionDenied;
      }
      if (msg.contains('unsupported') || msg.contains('unavailable')) {
        return BluetoothGateStatus.unavailable;
      }
      return BluetoothGateStatus.off;
    }
  }
}

final kyraWatchControllerProvider =
    StateNotifierProvider<KyraWatchController, WatchConnectionSnapshot>((ref) {
  final controller = KyraWatchController(
    connection: createWatchConnection(),
    bluetooth: const BluetoothAdapterBridge(),
  );
  ref.onDispose(controller.dispose);
  return controller;
});

class KyraWatchController extends StateNotifier<WatchConnectionSnapshot> {
  final WatchConnection _connection;
  final BluetoothAdapterBridge _bluetooth;
  StreamSubscription<WatchConnectionSnapshot>? _connSub;
  StreamSubscription<BluetoothAdapterState>? _btSub;

  KyraWatchController({
    required WatchConnection connection,
    required BluetoothAdapterBridge bluetooth,
  })  : _connection = connection,
        _bluetooth = bluetooth,
        super(const WatchConnectionSnapshot(stage: KyraWatchStage.disconnected)) {
    _connSub = _connection.stateStream.listen((next) {
      if (!mounted) return;
      state = next;
    });
    _btSub = _bluetooth.adapterStateStream.listen((btState) {
      if (!mounted) return;
      // Never auto-connect when Bluetooth turns ON.
      // Only disconnect if Bluetooth turns OFF while connected.
      if (state.stage == KyraWatchStage.connected &&
          (btState == BluetoothAdapterState.off ||
              btState == BluetoothAdapterState.turningOff)) {
        disconnect(reason: KyraDisconnectReason.bluetoothOff);
      }
    });
  }

  Future<BluetoothGateStatus> checkBluetoothGate({
    bool requestEnable = false,
  }) {
    return _bluetooth.checkGate(requestEnable: requestEnable);
  }

  Stream<BluetoothAdapterState> get bluetoothStateStream =>
      _bluetooth.adapterStateStream;

  void setConnectionFailed(String reason) {
    state = WatchConnectionSnapshot(
      stage: KyraWatchStage.failed,
      dataStatus: KyraWatchDataStatus.waiting,
      errorMessage: reason,
    );
  }

  void setConnecting() {
    state = state.copyWith(
      stage: KyraWatchStage.connecting,
      clearError: true,
    );
  }

  void cancelConnecting() {
    if (state.stage == KyraWatchStage.connecting) {
      state = const WatchConnectionSnapshot(stage: KyraWatchStage.disconnected);
    }
  }

  Future<bool> connectWatch() async {
    return _connection.connect();
  }

  Future<void> retryListener() async {
    await _connection.retryListener();
  }

  Future<void> disconnect({
    KyraDisconnectReason reason = KyraDisconnectReason.user,
  }) async {
    await _connection.disconnect(reason: reason);
  }

  void setStageDisconnecting() {
    state = state.copyWith(stage: KyraWatchStage.disconnecting);
  }

  @override
  void dispose() {
    _connSub?.cancel();
    _btSub?.cancel();
    _connection.dispose();
    super.dispose();
  }
}
