import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hersync/features/home/services/kyra_watch_service.dart';
import 'package:hersync/features/home/widgets/health_status_row.dart';
import 'package:hersync/features/home/widgets/kyra_bluetooth_modal.dart';

class _FakeWatchConnection implements WatchConnection {
  final StreamController<WatchConnectionSnapshot> _ctrl =
      StreamController<WatchConnectionSnapshot>.broadcast();
  WatchConnectionSnapshot _snapshot = const WatchConnectionSnapshot();

  @override
  WatchConnectionSnapshot get currentSnapshot => _snapshot;

  @override
  Stream<WatchConnectionSnapshot> get stateStream => _ctrl.stream;

  void emit(WatchConnectionSnapshot next) {
    _snapshot = next;
    _ctrl.add(next);
  }

  @override
  Future<bool> connect() async {
    emit(
      const WatchConnectionSnapshot(
        stage: KyraWatchStage.connected,
        dataStatus: KyraWatchDataStatus.live,
        reading: KyraWatchReading(
          activeSeconds: 120,
          bpm: 76,
          bpmValid: true,
          hrSource: 'ppg',
          motion: 'Resting',
          spo2: 98,
          spo2Valid: true,
          uptimeMs: 4200,
        ),
      ),
    );
    return true;
  }

  @override
  Future<void> disconnect({
    KyraDisconnectReason reason = KyraDisconnectReason.user,
  }) async {
    emit(
      WatchConnectionSnapshot(
        stage: KyraWatchStage.disconnected,
        disconnectReason: reason,
      ),
    );
  }

  @override
  Future<void> retryListener() => connect();

  @override
  void dispose() {
    _ctrl.close();
  }
}

class _FakeBluetoothBridge extends BluetoothAdapterBridge {
  final StreamController<BluetoothAdapterState> ctrl =
      StreamController<BluetoothAdapterState>.broadcast();
  BluetoothGateStatus gateResult = BluetoothGateStatus.ready;

  @override
  Stream<BluetoothAdapterState> get adapterStateStream => ctrl.stream;

  @override
  Future<BluetoothGateStatus> checkGate({bool requestEnable = false}) async {
    return gateResult;
  }

  void dispose() {
    ctrl.close();
  }
}

void main() {
  test('Controller always starts Disconnected and BT ON never auto-connects',
      () async {
    final conn = _FakeWatchConnection();
    final bt = _FakeBluetoothBridge();
    final controller = KyraWatchController(connection: conn, bluetooth: bt);

    expect(controller.state.stage, KyraWatchStage.disconnected);

    bt.ctrl.add(BluetoothAdapterState.on);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller.state.stage, KyraWatchStage.disconnected);

    controller.dispose();
    bt.dispose();
  });

  test('Bluetooth turned off mid-session triggers bluetoothOff disconnect',
      () async {
    final conn = _FakeWatchConnection();
    final bt = _FakeBluetoothBridge();
    final controller = KyraWatchController(connection: conn, bluetooth: bt);

    expect(await controller.connectWatch(), isTrue);
    expect(controller.state.stage, KyraWatchStage.connected);

    bt.ctrl.add(BluetoothAdapterState.off);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(controller.state.stage, KyraWatchStage.disconnected);
    expect(
      controller.state.disconnectReason,
      KyraDisconnectReason.bluetoothOff,
    );

    controller.dispose();
    bt.dispose();
  });

  test('WatchDataStatusEvaluator handles waiting -> live -> offline -> live',
      () {
    final eval = WatchDataStatusEvaluator();
    final t0 = DateTime(2026, 12, 16, 10, 0, 0);
    eval.reset(t0);
    expect(eval.current, KyraWatchDataStatus.waiting);

    const liveReading = KyraWatchReading(
      activeSeconds: 10,
      bpm: 74,
      bpmValid: true,
      hrSource: 'ppg',
      motion: 'Resting',
      spo2: 98,
      spo2Valid: true,
      uptimeMs: 1000,
    );

    expect(
      eval.evaluate(
        reading: liveReading,
        hasFirestoreError: false,
        now: t0.add(const Duration(seconds: 1)),
      ),
      KyraWatchDataStatus.live,
    );

    // Same uptimeMs for >10s -> offline after 3s debounce
    expect(
      eval.evaluate(
        reading: liveReading,
        hasFirestoreError: false,
        now: t0.add(const Duration(seconds: 12)),
      ),
      KyraWatchDataStatus.live,
    );
    expect(
      eval.evaluate(
        reading: liveReading,
        hasFirestoreError: false,
        now: t0.add(const Duration(seconds: 16)),
      ),
      KyraWatchDataStatus.offline,
    );

    // Resumes live when uptimeMs updates with valid vitals (after 3s debounce)
    const resumed = KyraWatchReading(
      activeSeconds: 20,
      bpm: 75,
      bpmValid: true,
      hrSource: 'ppg',
      motion: 'Resting',
      spo2: 99,
      spo2Valid: true,
      uptimeMs: 5000,
    );
    eval.evaluate(
      reading: resumed,
      hasFirestoreError: false,
      now: t0.add(const Duration(seconds: 17)),
    );
    expect(
      eval.evaluate(
        reading: resumed,
        hasFirestoreError: false,
        now: t0.add(const Duration(seconds: 21)),
      ),
      KyraWatchDataStatus.live,
    );
  });

  testWidgets('Bluetooth gate sheet shows Close and does not auto-connect',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () {
                KyraBluetoothGateSheet.show(
                  ctx,
                  initialStatus: BluetoothGateStatus.off,
                  onTurnOnPressed: () async => BluetoothGateStatus.ready,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Bluetooth is off. Turn on Bluetooth on your phone to connect Kyra.',
      ),
      findsOneWidget,
    );
    expect(find.text('Close'), findsOneWidget);

    await tester.tap(find.text('Turn on Bluetooth'));
    await tester.pumpAndSettle();
    expect(find.text('Bluetooth is ready'), findsOneWidget);
  });

  testWidgets('HealthStatusRow merges 4 cards when offline or notWorn',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: HealthStatusRow(
                watchState: WatchConnectionSnapshot(
                  stage: KyraWatchStage.connected,
                  dataStatus: KyraWatchDataStatus.notWorn,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 950));

    expect(
      find.text("Kyra is on, but can't read your pulse"),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp('Please turn on your smart band or wear it properly'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('HealthStatusRow shows live readings on the 4 cards when live',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: HealthStatusRow(
                watchState: WatchConnectionSnapshot(
                  stage: KyraWatchStage.connected,
                  dataStatus: KyraWatchDataStatus.live,
                  reading: KyraWatchReading(
                    activeSeconds: 45,
                    bpm: 74,
                    bpmValid: true,
                    hrSource: 'ppg',
                    motion: 'Resting',
                    spo2: 99,
                    spo2Valid: true,
                    uptimeMs: 9000,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('74'), findsOneWidget);
    expect(find.text('BPM'), findsOneWidget);
    expect(find.text('Resting'), findsOneWidget);
    expect(find.text('99'), findsOneWidget);
    expect(find.text('%'), findsOneWidget);
    expect(find.text('Not tracked by watch'), findsNWidgets(2));
  });
}
