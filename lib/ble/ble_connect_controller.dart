import 'dart:async';

import 'package:flutter/foundation.dart';

import 'ble_device_store.dart';
import 'ble_export.dart';
import 'ble_gateway.dart';
import 'ble_models.dart';
import 'icomon_parser.dart';
import 'lefu_parser.dart';
import 'scale_packet.dart';
import 'timemore_parser.dart';

/// High-level phase of the Phase 3 BLE connection flow.
enum BleConnectPhase {
  idle,
  requestingPermission,
  permissionDenied,
  bluetoothOff,
  unsupported,
  scanning,
  scanFinished,
  connecting,
  connected,

  /// The link dropped and the controller is waiting for / running the next
  /// automatic reconnect attempt.
  reconnecting,

  /// The link dropped and automatic reconnect is disabled
  /// ([reconnectDelays] is empty); manual retry is still available.
  linkLost,
  failed,
}

/// Delays before each automatic reconnect attempt. After the last delay is
/// reached the controller keeps retrying every last delay (8 s by default)
/// until the user explicitly cancels (or calls [connectDevice] again). Only
/// an empty list disables automatic reconnect and ends in
/// [BleConnectPhase.linkLost].
const List<Duration> kBleDefaultReconnectDelays = <Duration>[
  Duration(seconds: 1),
  Duration(seconds: 2),
  Duration(seconds: 4),
  Duration(seconds: 8),
];

/// EMA smoothing factor applied to every new instantaneous flow estimate.
const double kBleFlowEmaAlpha = 0.4;

/// Minimum time between the two weight anchors used for a flow estimate.
const Duration kBleFlowMinInterval = Duration(milliseconds: 250);

/// A gap longer than this between packets resets the smoothed flow to 0 and
/// re-anchors at the new reading (so stale weight differences never become a
/// flow spike).
const Duration kBleFlowGapReset = Duration(seconds: 5);

/// Sampling interval of real chart samples recorded from decoded readings.
const Duration kBleRealSampleInterval = Duration(milliseconds: 250);

/// Drives the Phase 3 BLE flow: request permissions, scan/list devices,
/// connect, show services/characteristics, subscribe to notifications and log
/// every raw packet, then export the log.
///
/// Rules for the scale (`MY_SCALE` drops fixed 2026-12-24):
///  * notifications are subscribed **only** on `FFB0/FFB2`;
///  * the firmware-update service `F000FFC0` is never read, written or
///    subscribed to;
///  * other characteristics are **not** read automatically (there are no
///    automatic reads at all);
///  * every link loss is logged with its time and reason, then the controller
///    reconnects automatically using [reconnectDelays], retrying every last
///    delay until the user cancels;
///  * there is no write API on [BleGateway], so no write command is ever sent.
///
/// While connected, accepted `FFB0/FFB2` notifications are still logged raw
/// and verbatim (including invalid frames), and are additionally decoded with
/// the confirmed MY_SCALE `FFB2` format ([decodeScaleFfb2]): latest reading,
/// EMA-smoothed flow, elapsed time since the first valid reading and real
/// chart samples. Anything else (all-zero frames, wrong header/length/checksum)
/// is dropped from decoding and never turned into a weight.
class BleConnectController extends ChangeNotifier {
  BleConnectController({
    required this.gateway,
    required this.exportStore,
    this.scanDuration = const Duration(seconds: 15),
    this.maxPackets = 5000,
    this.reconnectDelays = kBleDefaultReconnectDelays,
    this.packetNotifyInterval = const Duration(milliseconds: 250),
    this.autoScanWindow = const Duration(seconds: 10),
    this.autoScanCooldown = const Duration(seconds: 7),
    BleRememberedDeviceStore? rememberedDeviceStore,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _deviceStore =
           rememberedDeviceStore ?? const SharedPreferencesBleDeviceStore() {
    _scanSub = gateway.scanResults.listen(_onScanResult);
    _availabilitySub = gateway.availabilityChanges.listen(_onAvailabilityChanged);
    _packetSub = gateway.packets.listen(_onPacket);
  }

  final BleGateway gateway;
  final BleExportStore exportStore;
  final Duration scanDuration;
  final int maxPackets;

  /// Length of one auto-search scan window (remembered device reconnect).
  final Duration autoScanWindow;

  /// Pause between auto-search scan windows (keeps Android within its scan
  /// rate limits: one start/stop cycle per window + cooldown).
  final Duration autoScanCooldown;

  final BleRememberedDeviceStore _deviceStore;

  /// Delay before each automatic reconnect attempt (1st, 2nd, …). After the
  /// last entry the same last delay is reused for every further attempt. An
  /// empty list disables automatic reconnect.
  final List<Duration> reconnectDelays;

  /// Minimum interval between packet-log UI notifications ([packetLogListenable])
  /// — at most 4 per second by default. Decoded values still notify
  /// [notifyListeners] on every packet (never throttled).
  final Duration packetNotifyInterval;

  /// Injectable clock for readings, flow, elapsed time and reconnect logs.
  final DateTime Function() _clock;

  late final StreamSubscription<BleDeviceInfo> _scanSub;
  late final StreamSubscription<BleAvailability> _availabilitySub;
  late final StreamSubscription<BleRawPacket> _packetSub;
  StreamSubscription<BleConnectionEvent>? _connectionSub;
  Timer? _scanTimer;
  Timer? _reconnectTimer;
  Timer? _packetNotifyTimer;
  Timer? _autoSearchTimer;

  bool _disposed = false;
  int _connectToken = 0;
  int _reconnectAttempt = 0;
  DateTime? _lastPacketNotifyAt;

  // Separate notifiers so the raw packet log stays throttled at 4/s while the
  // Brew screen receives every decoded value and the connect page does not
  // rebuild per packet.
  final _PingNotifier _statusNotifier = _PingNotifier();
  final _PingNotifier _packetLogNotifier = _PingNotifier();

  // Remembered device / periodic auto-search (Round A item 5).
  BleDeviceInfo? _rememberedDevice;
  bool _rememberedLoaded = false;
  Future<void>? _rememberedLoadFuture;
  int _rememberedGeneration = 0;
  bool _autoSearchWanted = false;
  bool _autoSearchOwnedScan = false;
  bool _appInBackground = false;

  BleConnectPhase _phase = BleConnectPhase.idle;
  String _statusText = '';
  String? _connectionError;

  final Map<String, BleDeviceInfo> _devices = <String, BleDeviceInfo>{};
  BleDeviceInfo? _selectedDevice;
  List<BleServiceInfo> _services = const <BleServiceInfo>[];
  final Map<String, BleCharacteristicProbe> _probes =
      <String, BleCharacteristicProbe>{};
  final List<BleRawPacket> _packets = <BleRawPacket>[];
  final List<BleLinkLogEntry> _linkLog = <BleLinkLogEntry>[];
  int _droppedPackets = 0;

  // Decoded real-scale state (cleared on link loss / reconnect / new session).
  ScaleProtocol _protocol = ScaleProtocol.icomon;
  ScaleFfb2Reading? _reading;
  int _lastUnit = 0;
  double? _flowGramsPerSecond;
  DateTime? _firstReadingAt;
  DateTime? _flowAnchorAt;
  double? _flowAnchorGrams;
  final List<ScaleSample> _realSamples = <ScaleSample>[];
  int _validPackets = 0;
  int _invalidPackets = 0;

  // Lightweight arrival-interval diagnostics for the developer log.
  static const int _maxRecentPacketTimes = 20;
  DateTime? _lastValidPacketAt;
  int? _lastPacketIntervalMs;
  int? _maxPacketIntervalMs;
  final List<DateTime> _recentPacketTimes = <DateTime>[];

  bool _exporting = false;
  String? _exportMessage;
  String? _lastExportPath;

  BleConnectPhase get phase => _phase;
  String get statusText => _statusText;
  String? get connectionError => _connectionError;
  List<BleDeviceInfo> get devices =>
      List<BleDeviceInfo>.unmodifiable(_devices.values);
  BleDeviceInfo? get selectedDevice => _selectedDevice;
  List<BleServiceInfo> get services => _services;
  Map<String, BleCharacteristicProbe> get probes =>
      Map<String, BleCharacteristicProbe>.unmodifiable(_probes);
  List<BleRawPacket> get packets =>
      List<BleRawPacket>.unmodifiable(_packets);

  /// Timestamped connect / link-loss / automatic-reconnect log for the
  /// current session (oldest first).
  List<BleLinkLogEntry> get linkLog =>
      List<BleLinkLogEntry>.unmodifiable(_linkLog);
  int get droppedPackets => _droppedPackets;
  bool get exporting => _exporting;
  String? get exportMessage => _exportMessage;
  String? get lastExportPath => _lastExportPath;

  bool get isScanning => _phase == BleConnectPhase.scanning;
  bool get isConnected => _phase == BleConnectPhase.connected;
  bool get isReconnecting => _phase == BleConnectPhase.reconnecting;

  /// Non-packet state changes (phase, probes, link log, export, …). The
  /// connect page listens to this instead of the per-packet value stream.
  Listenable get statusListenable => _statusNotifier;

  /// Throttled raw packet-log updates (at most [packetNotifyInterval]).
  Listenable get packetLogListenable => _packetLogNotifier;

  /// Last device that connected successfully (still remembered).
  BleDeviceInfo? get rememberedDevice => _rememberedDevice;

  /// True while periodic auto-search for the remembered device is enabled.
  bool get autoSearchActive => _autoSearchWanted;

  /// Number of backoff steps in [reconnectDelays]. Once all steps are used the
  /// controller keeps retrying at the last delay until cancelled; 0 means
  /// automatic reconnect is disabled.
  int get maxReconnectAttempts => reconnectDelays.length;

  /// Delay used between automatic reconnect attempts after the backoff list is
  /// exhausted (the last entry), or null when reconnect is disabled.
  Duration? get reconnectRetryDelay =>
      reconnectDelays.isEmpty ? null : reconnectDelays.last;

  /// Detected Bluetooth protocol of the currently connected scale.
  ScaleProtocol get protocol => _protocol;

  /// Last unit code reported by the scale (0 = g, 1 = ml, 2 = lb, 3 = oz, …).
  int get lastUnit => _lastUnit;

  /// Latest valid decoded reading, or null before the first valid frame /
  /// after a link loss, reconnect, disconnect or new connection.
  ScaleFfb2Reading? get reading => _reading;

  /// Latest decoded weight in grams, or null when no valid reading exists.
  double? get weightGrams => _reading?.grams;

  /// Whether the latest valid reading was marked stable (byte 2 == 1).
  bool? get readingStable => _reading?.stable;

  /// EMA-smoothed flow in grams per second. Null until a flow estimate exists
  /// (needs two valid readings at least [kBleFlowMinInterval] apart); resets
  /// to 0.0 after a packet gap longer than [kBleFlowGapReset] and is never
  /// negative.
  double? get flowGramsPerSecond => _flowGramsPerSecond;

  /// Time since the first valid reading of this session, or null when no
  /// valid reading exists.
  Duration? get elapsed {
    final DateTime? first = _firstReadingAt;
    if (first == null) {
      return null;
    }
    final Duration diff = _clock().difference(first);
    return diff.isNegative ? Duration.zero : diff;
  }

  /// Real chart samples recorded from decoded readings (chronological order).
  /// Cleared on link loss, reconnect, new connection and disconnect; they are
  /// completely separate from Demo Mode history.
  List<ScaleSample> get realSamples =>
      List<ScaleSample>.unmodifiable(_realSamples);

  /// Number of accepted `FFB2` frames that decoded as valid in this session.
  int get validPackets => _validPackets;

  /// Number of accepted `FFB2` frames that failed decoding (bad length,
  /// header or checksum) in this session.
  int get invalidPackets => _invalidPackets;

  /// Interval in milliseconds between the two most recent valid `FFB2` frames.
  int? get lastPacketIntervalMs => _lastPacketIntervalMs;

  /// Largest interval in milliseconds observed between consecutive valid
  /// `FFB2` frames in the current session.
  int? get maxPacketIntervalMs => _maxPacketIntervalMs;

  /// Estimated valid `FFB2` notification rate (packets/sec) over the most
  /// recent window, or null until at least two valid frames arrived.
  double? get packetsPerSecond {
    if (_recentPacketTimes.length < 2) {
      return null;
    }
    final int spanUs = _recentPacketTimes.last
        .difference(_recentPacketTimes.first)
        .inMicroseconds;
    if (spanUs <= 0) {
      return null;
    }
    return (_recentPacketTimes.length - 1) *
        Duration.microsecondsPerSecond /
        spanUs;
  }

  int get subscribedCharacteristicCount =>
      _probes.values.where((BleCharacteristicProbe p) => p.subscribed).length;

  int get characteristicCount {
    int count = 0;
    for (final BleServiceInfo service in _services) {
      count += service.characteristics.length;
    }
    return count;
  }

  /// Resets every decoded real-scale value so a new connection session never
  /// inherits a previous reading, flow, elapsed time or chart history.
  void _resetRealScaleState() {
    _cancelPacketNotify();
    _protocol = ScaleProtocol.icomon;
    _reading = null;
    _lastUnit = 0;
    _flowGramsPerSecond = null;
    _firstReadingAt = null;
    _flowAnchorAt = null;
    _flowAnchorGrams = null;
    _realSamples.clear();
    _validPackets = 0;
    _invalidPackets = 0;
    _lastValidPacketAt = null;
    _lastPacketIntervalMs = null;
    _maxPacketIntervalMs = null;
    _recentPacketTimes.clear();
  }

  /// Decodes one accepted scale notification using the detected protocol
  /// parser (aligned with Crema). Invalid frames are counted and ignored.
  void _applyScalePacket(BleRawPacket packet) {
    final ParsedScaleReading? parsed = switch (_protocol) {
      ScaleProtocol.lefu =>
        LefuParser.parse(packet.bytes) ?? IcomonParser.parse(packet.bytes),
      ScaleProtocol.timemore => TimemoreParser.parse(packet.bytes),
      ScaleProtocol.icomon =>
        IcomonParser.parse(packet.bytes) ??
            (shortBleUuid(packet.characteristicUuid) !=
                    kBleScaleNotifyShortUuid
                ? LefuParser.parse(packet.bytes)
                : null),
    };
    if (parsed == null) {
      _invalidPackets++;
      return;
    }
    _validPackets++;
    _lastUnit = parsed.unit;
    if (parsed.unitChanged) {
      return;
    }
    final ScaleFfb2Reading decoded = ScaleFfb2Reading(
      milligrams: parsed.milligrams,
      grams: parsed.grams,
      stable: parsed.stable,
    );
    _reading = decoded;
    final DateTime now = _clock();
    final DateTime? prevPacketAt = _lastValidPacketAt;
    if (prevPacketAt != null) {
      final int dtMs = now.difference(prevPacketAt).inMilliseconds;
      final int clampedMs = dtMs < 0 ? 0 : dtMs;
      _lastPacketIntervalMs = clampedMs;
      final int? prevMax = _maxPacketIntervalMs;
      if (prevMax == null || clampedMs > prevMax) {
        _maxPacketIntervalMs = clampedMs;
      }
    }
    _lastValidPacketAt = now;
    _recentPacketTimes.add(now);
    if (_recentPacketTimes.length > _maxRecentPacketTimes) {
      _recentPacketTimes.removeAt(0);
    }
    _firstReadingAt ??= now;
    final double grams = decoded.grams;
    final DateTime? anchorAt = _flowAnchorAt;
    final double? anchorGrams = _flowAnchorGrams;
    if (anchorAt == null || anchorGrams == null) {
      _flowAnchorAt = now;
      _flowAnchorGrams = grams;
    } else {
      final Duration dt = now.difference(anchorAt);
      if (dt > kBleFlowGapReset) {
        // A long gap: drop the stale flow and re-anchor at this reading.
        _flowGramsPerSecond = 0.0;
        _flowAnchorAt = now;
        _flowAnchorGrams = grams;
      } else if (dt >= kBleFlowMinInterval) {
        final double seconds = dt.inMicroseconds / Duration.microsecondsPerSecond;
        final double delta = grams - anchorGrams;
        final double instant = seconds > 0 && delta > 0 ? delta / seconds : 0.0;
        final double? previous = _flowGramsPerSecond;
        _flowGramsPerSecond = previous == null
            ? instant
            : kBleFlowEmaAlpha * instant +
                  (1.0 - kBleFlowEmaAlpha) * previous;
        _flowAnchorAt = now;
        _flowAnchorGrams = grams;
      }
    }
    _recordRealSample(now);
  }

  void _recordRealSample(DateTime now) {
    final DateTime? first = _firstReadingAt;
    final ScaleFfb2Reading? reading = _reading;
    if (first == null || reading == null) {
      return;
    }
    Duration elapsed = now.difference(first);
    if (elapsed.isNegative) {
      elapsed = Duration.zero;
    }
    final double flow = _flowGramsPerSecond ?? 0.0;
    if (_realSamples.isEmpty) {
      _realSamples.add(
        ScaleSample(
          elapsed: elapsed,
          grams: reading.grams,
          flowGramsPerSecond: flow,
        ),
      );
      return;
    }
    final ScaleSample last = _realSamples.last;
    if (elapsed - last.elapsed >= kBleRealSampleInterval) {
      _realSamples.add(
        ScaleSample(
          elapsed: elapsed,
          grams: reading.grams,
          flowGramsPerSecond: flow,
        ),
      );
    }
  }

  /// State/value change: notifies controller listeners immediately and also
  /// wakes the connect page's non-packet sections.
  void _notify() {
    if (_disposed) {
      return;
    }
    _statusNotifier.ping();
    notifyListeners();
  }

  /// Decoded-value change: notified on every accepted packet, never throttled
  /// (Round A item 1). Only UI that shows live values listens to this stream.
  void _notifyValues() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Raw packet-log notification: at most one per [packetNotifyInterval] with a
  /// trailing timer so the newest log state is always delivered. This throttle
  /// applies only to the packet log list.
  void _notifyPacketLog() {
    if (_disposed) {
      return;
    }
    final Duration interval = packetNotifyInterval;
    if (interval <= Duration.zero) {
      _lastPacketNotifyAt = _clock();
      _packetLogNotifier.ping();
      return;
    }
    final DateTime now = _clock();
    final DateTime? last = _lastPacketNotifyAt;
    if (last == null || now.difference(last) >= interval) {
      _packetNotifyTimer?.cancel();
      _packetNotifyTimer = null;
      _lastPacketNotifyAt = now;
      _packetLogNotifier.ping();
      return;
    }
    if (_packetNotifyTimer != null) {
      return;
    }
    final Duration remaining = interval - now.difference(last);
    _packetNotifyTimer = Timer(
      remaining <= Duration.zero ? Duration.zero : remaining,
      () {
        _packetNotifyTimer = null;
        if (_disposed) {
          return;
        }
        _lastPacketNotifyAt = _clock();
        _packetLogNotifier.ping();
      },
    );
  }

  /// Cancels a pending throttled packet notification and starts a fresh
  /// throttle window for the next packet.
  void _cancelPacketNotify() {
    _packetNotifyTimer?.cancel();
    _packetNotifyTimer = null;
    _lastPacketNotifyAt = null;
  }

  bool _active(int token) => !_disposed && token == _connectToken;

  /// Entry point: check / request permissions, then start scanning if the
  /// adapter is on.
  Future<void> start() async {
    if (_disposed ||
        _phase == BleConnectPhase.requestingPermission ||
        _phase == BleConnectPhase.connecting ||
        _phase == BleConnectPhase.connected ||
        _phase == BleConnectPhase.reconnecting) {
      return;
    }
    // A manual start takes over from periodic auto-search.
    _cancelAutoSearch();
    _appInBackground = false;
    _autoSearchWanted = false;
    _autoSearchOwnedScan = false;
    _phase = BleConnectPhase.requestingPermission;
    _connectionError = null;
    _statusText = 'กำลังขอสิทธิ์ Bluetooth…';
    _notify();
    try {
      bool granted = await gateway.hasPermissions();
      if (_disposed) {
        return;
      }
      if (!granted) {
        granted = await gateway.requestPermissions();
        if (_disposed) {
          return;
        }
      }
      if (!granted) {
        _phase = BleConnectPhase.permissionDenied;
        _statusText =
            'ยังไม่ได้รับสิทธิ์ Bluetooth — ต้องอนุญาตเพื่อค้นหาและเชื่อมต่อตาชั่ง';
        _notify();
        return;
      }
      await _beginScan();
    } catch (error) {
      if (_disposed) {
        return;
      }
      _phase = BleConnectPhase.failed;
      _statusText = 'เริ่ม Bluetooth ไม่สำเร็จ: ${describeBleError(error)}';
      _notify();
    }
  }

  /// Explicitly asks for permissions again (after a denial).
  Future<void> retryPermission() async {
    if (_disposed || _phase == BleConnectPhase.connecting) {
      return;
    }
    _phase = BleConnectPhase.requestingPermission;
    _connectionError = null;
    _statusText = 'กำลังขอสิทธิ์ Bluetooth…';
    _notify();
    try {
      final bool granted = await gateway.requestPermissions();
      if (_disposed) {
        return;
      }
      if (!granted) {
        _phase = BleConnectPhase.permissionDenied;
        _statusText =
            'ยังไม่ได้รับสิทธิ์ Bluetooth — อนุญาตในการตั้งค่าแอพแล้วลองอีกครั้ง';
        _notify();
        return;
      }
      await _beginScan();
    } catch (error) {
      if (_disposed) {
        return;
      }
      _phase = BleConnectPhase.failed;
      _statusText = 'ขอสิทธิ์ Bluetooth ไม่สำเร็จ: ${describeBleError(error)}';
      _notify();
    }
  }

  /// Retry action for Bluetooth-off / failed states.
  Future<void> retry() async {
    if (_phase == BleConnectPhase.permissionDenied) {
      await retryPermission();
      return;
    }
    await start();
  }

  /// Starts a fresh scan (re-checking permissions if needed).
  Future<void> rescan() async {
    if (_disposed ||
        _phase == BleConnectPhase.connecting ||
        _phase == BleConnectPhase.connected ||
        _phase == BleConnectPhase.reconnecting) {
      return;
    }
    // A manual rescan takes over from periodic auto-search.
    _cancelAutoSearch();
    _appInBackground = false;
    _autoSearchWanted = false;
    _autoSearchOwnedScan = false;
    try {
      bool granted = await gateway.hasPermissions();
      if (_disposed) {
        return;
      }
      if (!granted) {
        granted = await gateway.requestPermissions();
        if (_disposed) {
          return;
        }
      }
      if (!granted) {
        _phase = BleConnectPhase.permissionDenied;
        _statusText =
            'ยังไม่ได้รับสิทธิ์ Bluetooth — ต้องอนุญาตเพื่อค้นหาและเชื่อมต่อตาชั่ง';
        _notify();
        return;
      }
      await _beginScan();
    } catch (error) {
      if (_disposed) {
        return;
      }
      _phase = BleConnectPhase.failed;
      _statusText = 'สแกนไม่สำเร็จ: ${describeBleError(error)}';
      _notify();
    }
  }

  Future<void> _beginScan() async {
    // A manual scan always takes over from periodic auto-search.
    _cancelAutoSearch();
    _autoSearchWanted = false;
    _autoSearchOwnedScan = false;
    final BleAvailability availability = await gateway.checkAvailability();
    if (_disposed) {
      return;
    }
    if (availability != BleAvailability.poweredOn) {
      _handleUnavailable(availability);
      return;
    }
    _devices.clear();
    _connectionError = null;
    _phase = BleConnectPhase.scanning;
    _statusText = 'กำลังค้นหาอุปกรณ์ Bluetooth LE…';
    _notify();
    await gateway.startScan();
    if (_disposed) {
      return;
    }
    _scanTimer?.cancel();
    _scanTimer = Timer(scanDuration, () => unawaited(_finishScan()));
  }

  /// Stops an in-progress scan early (keeps the devices found so far).
  Future<void> stopScanNow() => _finishScan();

  Future<void> _finishScan() async {
    _scanTimer?.cancel();
    _scanTimer = null;
    _cancelAutoSearch();
    if (_autoSearchOwnedScan) {
      // The user stopped an auto-search scan explicitly.
      _autoSearchWanted = false;
      _autoSearchOwnedScan = false;
    }
    try {
      await gateway.stopScan();
    } catch (_) {
      // A failed stop must not block showing the results already found.
    }
    if (_disposed || _phase != BleConnectPhase.scanning) {
      return;
    }
    _phase = BleConnectPhase.scanFinished;
    _statusText = _devices.isEmpty
        ? 'ไม่พบอุปกรณ์ Bluetooth LE — ตรวจว่าตาชั่งเปิดอยู่และอยู่ใกล้โทรศัพท์'
        : 'พบ ${_devices.length} อุปกรณ์ · แตะอุปกรณ์เพื่อเชื่อมต่อ';
    _notify();
  }

  void _onScanResult(BleDeviceInfo device) {
    if (_disposed || _phase != BleConnectPhase.scanning) {
      return;
    }
    _devices[device.id] = device;
    final BleDeviceInfo? remembered = _rememberedDevice;
    if (_autoSearchWanted &&
        _autoSearchOwnedScan &&
        remembered != null &&
        device.id == remembered.id) {
      // Found the remembered scale: stop scanning and connect automatically
      // without opening the connect page.
      _scanTimer?.cancel();
      _scanTimer = null;
      _autoSearchTimer?.cancel();
      _autoSearchTimer = null;
      _autoSearchOwnedScan = false;
      unawaited(connectDevice(device, fromAutoSearch: true));
      return;
    }
    _statusText = _autoSearchOwnedScan
        ? 'กำลังค้นหาตาชั่งที่จำไว้…'
        : 'กำลังค้นหา… พบ ${_devices.length} อุปกรณ์';
    _notify();
  }

  // ---- Remembered device / periodic auto-search ---------------------------

  void _cancelAutoSearch() {
    _autoSearchTimer?.cancel();
    _autoSearchTimer = null;
  }

  Future<void> _ensureRememberedLoaded() {
    if (_rememberedLoaded) {
      return Future<void>.value();
    }
    final Future<void>? pending = _rememberedLoadFuture;
    if (pending != null) {
      return pending;
    }
    final int generation = _rememberedGeneration;
    final Future<void> future = () async {
      BleDeviceInfo? loaded;
      try {
        loaded = await _deviceStore.load();
      } catch (_) {
        loaded = null;
      }
      if (_disposed || generation != _rememberedGeneration) {
        return;
      }
      _rememberedDevice = loaded;
      _rememberedLoaded = true;
    }();
    _rememberedLoadFuture = future;
    return future.whenComplete(() {
      if (identical(_rememberedLoadFuture, future)) {
        _rememberedLoadFuture = null;
      }
    });
  }

  Future<void> _persistRemembered(BleDeviceInfo device) async {
    _rememberedDevice = device;
    _rememberedLoaded = true;
    try {
      await _deviceStore.save(device);
    } catch (_) {
      // Best-effort persistence: the in-memory memory still works this session.
    }
  }

  Future<void> _clearRemembered() async {
    _rememberedGeneration++;
    _rememberedDevice = null;
    _rememberedLoaded = true;
    _rememberedLoadFuture = null;
    try {
      await _deviceStore.clear();
    } catch (_) {
      // Best-effort persistence.
    }
  }

  /// Same as [autoConnectIfRemembered] but waits for the remembered device to
  /// be loaded from storage first. Convenience for lifecycle hooks / tests.
  Future<void> autoConnectOnLaunchOrResume() => autoConnectIfRemembered();

  /// Auto-connect entry point for app launch / app resume.
  ///
  /// When a device was remembered (last successful connection) and the app is
  /// not connected, starts a periodic scan (one scan window per
  /// [autoScanWindow] + [autoScanCooldown], staying within Android's scan
  /// limits). The remembered device is connected automatically as soon as it
  /// is seen. Does nothing after an explicit disconnect / forget.
  Future<void> autoConnectIfRemembered() async {
    if (_disposed) {
      return;
    }
    if (_phase == BleConnectPhase.connecting ||
        _phase == BleConnectPhase.connected ||
        _phase == BleConnectPhase.reconnecting ||
        _phase == BleConnectPhase.requestingPermission) {
      return;
    }
    // A manual scan is already running: do not hijack it.
    if (_phase == BleConnectPhase.scanning && !_autoSearchOwnedScan) {
      return;
    }
    await _ensureRememberedLoaded();
    if (_disposed) {
      return;
    }
    final BleDeviceInfo? remembered = _rememberedDevice;
    if (remembered == null) {
      return;
    }
    if (_autoSearchWanted && _phase == BleConnectPhase.scanning) {
      return;
    }
    _appInBackground = false;
    _autoSearchWanted = true;
    await _beginAutoSearch();
  }

  Future<void> _beginAutoSearch() async {
    if (_disposed || !_autoSearchWanted || _appInBackground) {
      return;
    }
    if (_phase == BleConnectPhase.connecting ||
        _phase == BleConnectPhase.connected ||
        _phase == BleConnectPhase.reconnecting) {
      return;
    }
    final BleDeviceInfo? remembered = _rememberedDevice;
    if (remembered == null) {
      _autoSearchWanted = false;
      return;
    }
    try {
      bool granted = await gateway.hasPermissions();
      if (_disposed || !_autoSearchWanted) {
        return;
      }
      if (!granted) {
        granted = await gateway.requestPermissions();
        if (_disposed || !_autoSearchWanted) {
          return;
        }
      }
      if (!granted) {
        _phase = BleConnectPhase.permissionDenied;
        _statusText =
            'ยังไม่ได้รับสิทธิ์ Bluetooth — ต้องอนุญาตเพื่อค้นหาและเชื่อมต่อตาชั่ง';
        _notify();
        return;
      }
      final BleAvailability availability = await gateway.checkAvailability();
      if (_disposed || !_autoSearchWanted) {
        return;
      }
      if (availability != BleAvailability.poweredOn) {
        _handleUnavailable(availability);
        return;
      }
    } catch (error) {
      if (_disposed) {
        return;
      }
      _phase = BleConnectPhase.failed;
      _statusText = 'เริ่ม Bluetooth ไม่สำเร็จ: ${describeBleError(error)}';
      _notify();
      _scheduleAutoSearchRetry();
      return;
    }
    if (_disposed || !_autoSearchWanted) {
      return;
    }
    if (_phase == BleConnectPhase.connecting ||
        _phase == BleConnectPhase.connected ||
        _phase == BleConnectPhase.reconnecting) {
      return;
    }
    _cancelAutoSearch();
    _scanTimer?.cancel();
    _scanTimer = null;
    _autoSearchOwnedScan = true;
    _devices.clear();
    _connectionError = null;
    _phase = BleConnectPhase.scanning;
    _statusText = 'กำลังค้นหาตาชั่งที่จำไว้…';
    _notify();
    await _startAutoSearchScan();
  }

  Future<void> _startAutoSearchScan() async {
    _cancelAutoSearch();
    if (_disposed ||
        !_autoSearchWanted ||
        _phase != BleConnectPhase.scanning) {
      return;
    }
    try {
      await gateway.startScan();
    } catch (error) {
      if (_disposed || !_autoSearchWanted) {
        return;
      }
      _phase = BleConnectPhase.failed;
      _statusText = 'สแกนไม่สำเร็จ: ${describeBleError(error)}';
      _notify();
      _scheduleAutoSearchRetry();
      return;
    }
    if (_disposed ||
        !_autoSearchWanted ||
        _phase != BleConnectPhase.scanning) {
      return;
    }
    _scanTimer?.cancel();
    _scanTimer = Timer(autoScanWindow, () {
      _scanTimer = null;
      unawaited(_endAutoSearchWindow());
    });
  }

  Future<void> _endAutoSearchWindow() async {
    _scanTimer?.cancel();
    _scanTimer = null;
    if (_disposed) {
      return;
    }
    try {
      await gateway.stopScan();
    } catch (_) {
      // A failed stop must not block the next periodic window.
    }
    if (_disposed ||
        !_autoSearchWanted ||
        _phase != BleConnectPhase.scanning) {
      return;
    }
    _statusText = 'กำลังค้นหาตาชั่งที่จำไว้…';
    _notify();
    _scheduleAutoSearchRetry();
  }

  void _scheduleAutoSearchRetry() {
    _cancelAutoSearch();
    if (_disposed ||
        !_autoSearchWanted ||
        _appInBackground ||
        _rememberedDevice == null) {
      return;
    }
    _autoSearchTimer = Timer(autoScanCooldown, () {
      _autoSearchTimer = null;
      if (_disposed ||
          !_autoSearchWanted ||
          _appInBackground ||
          _phase == BleConnectPhase.connecting ||
          _phase == BleConnectPhase.connected ||
          _phase == BleConnectPhase.reconnecting) {
        return;
      }
      if (_phase == BleConnectPhase.scanning && _autoSearchOwnedScan) {
        unawaited(_startAutoSearchScan());
      } else {
        unawaited(_beginAutoSearch());
      }
    });
  }

  /// Stops the periodic auto-search while the app is in the background;
  /// [autoConnectIfRemembered] restarts it on resume (unless the user
  /// explicitly disconnected / forgot the device).
  void pauseAutoSearch() {
    if (_disposed) {
      return;
    }
    _appInBackground = true;
    _cancelAutoSearch();
    _scanTimer?.cancel();
    _scanTimer = null;
    if (_autoSearchOwnedScan && _phase == BleConnectPhase.scanning) {
      _autoSearchOwnedScan = false;
      unawaited(() async {
        try {
          await gateway.stopScan();
        } catch (_) {
          // Best-effort stop.
        }
      }());
      if (!_disposed) {
        _phase = BleConnectPhase.idle;
        _statusText = '';
        _notify();
      }
    }
  }

  void _handleUnavailable(BleAvailability availability) {
    _cancelAutoSearch();
    _autoSearchOwnedScan = false;
    switch (availability) {
      case BleAvailability.poweredOff:
        _phase = BleConnectPhase.bluetoothOff;
        _statusText = 'Bluetooth ปิดอยู่ — เปิด Bluetooth แล้วลองอีกครั้ง';
      case BleAvailability.unauthorized:
        _phase = BleConnectPhase.permissionDenied;
        _statusText =
            'ไม่ได้รับสิทธิ์ Bluetooth — อนุญาตในการตั้งค่าแอพแล้วลองอีกครั้ง';
      case BleAvailability.unsupported:
        _phase = BleConnectPhase.unsupported;
        _statusText = 'อุปกรณ์นี้ไม่รองรับ Bluetooth LE';
      case BleAvailability.unknown:
        _phase = BleConnectPhase.failed;
        _statusText = 'ตรวจสอบสถานะ Bluetooth ไม่ได้ — ลองใหม่อีกครั้ง';
      case BleAvailability.poweredOn:
        _phase = BleConnectPhase.idle;
    }
    _notify();
  }

  void _onAvailabilityChanged(BleAvailability availability) {
    if (_disposed) {
      return;
    }
    if (availability == BleAvailability.poweredOff &&
        (_phase == BleConnectPhase.scanning ||
            _phase == BleConnectPhase.scanFinished ||
            _phase == BleConnectPhase.requestingPermission)) {
      _scanTimer?.cancel();
      _scanTimer = null;
      _handleUnavailable(availability);
      return;
    }
    if (availability == BleAvailability.poweredOn &&
        _phase == BleConnectPhase.bluetoothOff) {
      if (_autoSearchWanted) {
        unawaited(_beginAutoSearch());
      } else {
        unawaited(start());
      }
    }
  }

  /// Connects to [device], discovers every service/characteristic and
  /// subscribes **only** to the scale's `FFB0/FFB2` notification. Other
  /// characteristics are not subscribed and nothing is read automatically.
  Future<void> connectDevice(
    BleDeviceInfo device, {
    bool fromAutoSearch = false,
  }) async {
    if (_disposed ||
        _phase == BleConnectPhase.connecting ||
        _phase == BleConnectPhase.connected ||
        _phase == BleConnectPhase.reconnecting) {
      return;
    }
    // A user-initiated connect takes over from periodic auto-search.
    if (!fromAutoSearch) {
      _cancelAutoSearch();
      _autoSearchWanted = false;
      _autoSearchOwnedScan = false;
    }
    _scanTimer?.cancel();
    _scanTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _reconnectAttempt = 0;
    try {
      await gateway.stopScan();
    } catch (_) {
      // Scanning may already be stopped; connecting can still proceed.
    }
    if (_disposed) {
      return;
    }

    // A previous session that dropped is torn down best-effort first.
    final BleDeviceInfo? previous = _selectedDevice;
    if (previous != null) {
      try {
        await gateway.disconnect(previous.id);
      } catch (_) {
        // Ignore: connect below reports the authoritative error.
      }
      if (_disposed) {
        return;
      }
    }

    _connectToken++;
    final int token = _connectToken;
    final StreamSubscription<BleConnectionEvent>? oldSub = _connectionSub;
    _connectionSub = null;
    if (oldSub != null) {
      unawaited(oldSub.cancel());
    }
    _selectedDevice = device;
    _services = const <BleServiceInfo>[];
    _probes.clear();
    _packets.clear();
    _linkLog.clear();
    _droppedPackets = 0;
    _resetRealScaleState();
    _connectionError = null;
    _exportMessage = null;
    _lastExportPath = null;
    _phase = BleConnectPhase.connecting;
    _statusText = 'กำลังเชื่อมต่อ ${device.displayName}…';
    _notify();

    _connectionSub = gateway.connectionEvents(device.id).listen(
      (BleConnectionEvent event) => _onConnectionEvent(token, event),
    );

    try {
      await gateway.connect(device.id, timeout: const Duration(seconds: 20));
      if (!_active(token)) {
        return;
      }
      _statusText = 'เชื่อมต่อแล้ว · กำลังค้นหา services และ characteristics…';
      _notify();

      final bool ready = await _discoverAndSubscribe(token, device.id);
      if (!ready || !_active(token)) {
        return;
      }

      _phase = BleConnectPhase.connected;
      _connectionError = null;
      _statusText = _connectedStatusText();
      // A successful connection is remembered so the next launch / resume can
      // reconnect without opening the connect page. Auto-search stops here.
      _autoSearchWanted = false;
      _autoSearchOwnedScan = false;
      _cancelAutoSearch();
      _rememberedGeneration++;
      unawaited(_persistRemembered(device));
      _recordLink(
        BleLinkLogKind.connected,
        'เชื่อมต่อ ${device.displayName} สำเร็จ',
      );
      _notify();
    } catch (error) {
      if (!_active(token)) {
        return;
      }
      final String message = describeBleError(error);
      _connectionSub?.cancel();
      _connectionSub = null;
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
      _reconnectAttempt = 0;
      _phase = BleConnectPhase.failed;
      _connectionError = message;
      _statusText = 'เชื่อมต่อไม่สำเร็จ: $message';
      _selectedDevice = null;
      _services = const <BleServiceInfo>[];
      _probes.clear();
      _resetRealScaleState();
      _notify();
      try {
        await gateway.disconnect(device.id);
      } catch (_) {
        // Best-effort cleanup of a half-open connection.
      }
      // If this connect attempt was started by auto-search, keep searching
      // periodically for the remembered scale (e.g. it was powered off).
      if (!_disposed && _autoSearchWanted && _rememberedDevice != null) {
        _autoSearchOwnedScan = false;
        _scheduleAutoSearchRetry();
      }
    }
  }

  /// Discovers the GATT map, then subscribes only to the single `FFB0/FFB2`
  /// notification characteristic. Never reads any characteristic and never
  /// touches the `F000FFC0` firmware-update service.
  ///
  /// Returns false when the session token became stale while awaiting.
  Future<bool> _discoverAndSubscribe(int token, String deviceId) async {
    final List<BleServiceInfo> discovered = await gateway.discoverServices(
      deviceId,
    );
    if (!_active(token)) {
      return false;
    }
    _services = List<BleServiceInfo>.unmodifiable(discovered);
    _probes.clear();
    for (final BleServiceInfo service in _services) {
      for (final BleCharacteristicInfo characteristic
          in service.characteristics) {
        _probes[bleCharacteristicKey(
          characteristic.serviceUuid,
          characteristic.uuid,
        )] = const BleCharacteristicProbe();
      }
    }

    final List<BleCharacteristicInfo> targets = _scaleNotifyCharacteristics();
    _statusText = targets.isEmpty
        ? 'เชื่อมต่อแล้ว · ไม่พบช่องข้อมูลตาชั่งที่รองรับ (FFB0/FFB2, FFF0/FFF2, 181D/2A9D)'
        : 'เชื่อมต่อแล้ว · กำลังสมัครรับข้อมูล ${scaleProtocolLabel(_protocol)}…';
    _notify();

    for (final BleCharacteristicInfo characteristic in targets) {
      final String key = bleCharacteristicKey(
        characteristic.serviceUuid,
        characteristic.uuid,
      );
      bool subscribed = false;
      String? error;
      if (!bleSubscriptionAllowed(
        characteristic.serviceUuid,
        characteristic.uuid,
      )) {
        // Defensive: targets already satisfy this rule by construction.
        error = 'สมัครรับได้เฉพาะ FFB0/FFB2, FFF0/FFF2, 181D/2A9D เท่านั้น';
      } else if (!characteristic.supportsNotify &&
          !characteristic.supportsIndicate) {
        error =
            '${shortBleUuid(characteristic.uuid)} ไม่มีคุณสมบัติ notify/indicate';
      } else {
        try {
          await gateway.subscribe(deviceId, characteristic);
          subscribed = true;
        } catch (subscribeError) {
          error = describeBleError(subscribeError);
        }
      }
      if (!_active(token)) {
        return false;
      }
      _probes[key] = BleCharacteristicProbe(
        subscribed: subscribed,
        read: false,
        error: error,
      );
      _notify();
    }
    return true;
  }

  List<BleCharacteristicInfo> _scaleNotifyCharacteristics() {
    final List<BleCharacteristicInfo> targets = <BleCharacteristicInfo>[];
    final Set<String> seen = <String>{};

    void addChar(BleCharacteristicInfo c) {
      final String key = bleCharacteristicKey(c.serviceUuid, c.uuid);
      if (seen.add(key)) {
        targets.add(c);
      }
    }

    // 1. Prefer primary service pairs matching Crema's priority:
    //    ICOMON (FFB0/FFB2) -> Lefu (FFF0/FFF2,FFF4,FFF1) -> TIMEMORE (181D/2A9D).
    for (final BleServiceInfo service in _services) {
      if (isBleFirmwareUpdateService(service.uuid) ||
          detectScaleProtocolForService(service.uuid) != ScaleProtocol.icomon) {
        continue;
      }
      for (final BleCharacteristicInfo c in service.characteristics) {
        if (isBleScaleNotifyCharacteristic(service.uuid, c.uuid) &&
            isBleScaleNotifyCharacteristic(c.serviceUuid, c.uuid)) {
          _protocol = ScaleProtocol.icomon;
          addChar(c);
          return targets;
        }
      }
    }

    for (final BleServiceInfo service in _services) {
      if (isBleFirmwareUpdateService(service.uuid) ||
          detectScaleProtocolForService(service.uuid) != ScaleProtocol.lefu) {
        continue;
      }
      final List<BleCharacteristicInfo> preferred = <BleCharacteristicInfo>[];
      final List<BleCharacteristicInfo> others = <BleCharacteristicInfo>[];
      for (final BleCharacteristicInfo c in service.characteristics) {
        if (!c.supportsNotify && !c.supportsIndicate) continue;
        if (!isBleScaleNotifyCharacteristic(service.uuid, c.uuid) ||
            !isBleScaleNotifyCharacteristic(c.serviceUuid, c.uuid)) {
          continue;
        }
        final String ch = shortBleUuid(c.uuid);
        if (ch == kBleLefuNotifyShortUuid || ch == kBleLefuAltNotifyShortUuid) {
          preferred.add(c);
        } else {
          others.add(c);
        }
      }
      if (preferred.isNotEmpty || others.isNotEmpty) {
        _protocol = ScaleProtocol.lefu;
        for (final BleCharacteristicInfo c in preferred) {
          addChar(c);
        }
        for (final BleCharacteristicInfo c in others) {
          addChar(c);
        }
        return targets;
      }
    }

    for (final BleServiceInfo service in _services) {
      if (isBleFirmwareUpdateService(service.uuid) ||
          detectScaleProtocolForService(service.uuid) !=
              ScaleProtocol.timemore) {
        continue;
      }
      for (final BleCharacteristicInfo c in service.characteristics) {
        if (!c.supportsNotify && !c.supportsIndicate) continue;
        if (isBleScaleNotifyCharacteristic(service.uuid, c.uuid) &&
            isBleScaleNotifyCharacteristic(c.serviceUuid, c.uuid)) {
          _protocol = ScaleProtocol.timemore;
          addChar(c);
        }
      }
      if (targets.isNotEmpty) return targets;
    }

    return targets;
  }

  String _connectedStatusText({bool reconnected = false}) {
    final String prefix = reconnected ? 'เชื่อมต่ออีกครั้งสำเร็จ' : 'เชื่อมต่อแล้ว';
    final int subscribedCount = subscribedCharacteristicCount;
    if (subscribedCount > 0) {
      return '$prefix · รับข้อมูลจาก $subscribedCount ลักษณะ (${scaleProtocolLabel(_protocol)}) · '
          'ไม่มีการส่งคำสั่งเขียน';
    }
    return '$prefix · ไม่ได้สมัครรับช่องข้อมูลตาชั่ง (FFB0/FFB2, FFF0/FFF2, 181D/2A9D)';
  }

  void _recordLink(BleLinkLogKind kind, String reason, {int? attempt}) {
    _linkLog.add(
      BleLinkLogEntry(
        timestamp: DateTime.now(),
        kind: kind,
        reason: reason,
        attempt: attempt,
      ),
    );
  }

  static String _formatDelay(Duration delay) {
    if (delay.inMilliseconds < 1000) {
      return '${delay.inMilliseconds} ms';
    }
    final double seconds = delay.inMilliseconds / 1000.0;
    return seconds == seconds.roundToDouble()
        ? '${seconds.round()} วิ'
        : '${seconds.toStringAsFixed(1)} วิ';
  }

  void _addPacket(BleRawPacket packet) {
    if (_packets.length >= maxPackets) {
      _droppedPackets++;
      return;
    }
    _packets.add(packet.copyWith(seq: _packets.length + 1));
  }

  bool _packetAllowed(BleRawPacket packet) {
    final String? serviceUuid = packet.serviceUuid;
    if (serviceUuid != null && serviceUuid.isNotEmpty) {
      // Only supported scale notify streams (FFB0/FFB2, FFF0/FFF2|FFF4|FFF1,
      // 181D/2A9D) are accepted; F000FFC0 firmware-update is always rejected.
      return bleSubscriptionAllowed(
        serviceUuid,
        packet.characteristicUuid,
      );
    }
    final String ch = shortBleUuid(packet.characteristicUuid);
    return ch == kBleScaleNotifyShortUuid ||
        ch == kBleLefuNotifyShortUuid ||
        ch == kBleLefuAltNotifyShortUuid ||
        ch == kBleLefuWriteShortUuid ||
        ch == kBleTimemoreNotifyShortUuid;
  }

  void _onPacket(BleRawPacket packet) {
    if (_disposed) {
      return;
    }
    final BleDeviceInfo? device = _selectedDevice;
    if (device == null || packet.deviceId != device.id) {
      return;
    }
    if (_phase != BleConnectPhase.connecting &&
        _phase != BleConnectPhase.connected &&
        _phase != BleConnectPhase.reconnecting &&
        _phase != BleConnectPhase.linkLost) {
      return;
    }
    if (!_packetAllowed(packet)) {
      return;
    }
    _addPacket(packet);
    if (_phase == BleConnectPhase.connected) {
      _applyScalePacket(packet);
    }
    // Every packet reaches value listeners immediately; only the raw packet
    // log list is throttled to [packetNotifyInterval].
    _notifyValues();
    _notifyPacketLog();
  }

  void _onConnectionEvent(int token, BleConnectionEvent event) {
    if (!_active(token)) {
      return;
    }
    if (event.deviceId != _selectedDevice?.id) {
      return;
    }
    if (event.connected) {
      return;
    }
    if (_phase != BleConnectPhase.connected) {
      // Drops during an already-running reconnect are handled by the
      // reconnect attempt's own error handling; stale events are ignored.
      return;
    }
    final String raw = event.error?.trim() ?? '';
    final String reason = raw.isNotEmpty
        ? raw
        : 'อุปกรณ์รายงานว่าหลุดการเชื่อมต่อ (ไม่ระบุสาเหตุ)';
    _handleLinkLost(token, reason);
  }

  void _handleLinkLost(int token, String reason) {
    if (!_active(token)) {
      return;
    }
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _reconnectAttempt = 0;
    _connectionError = reason;
    _resetRealScaleState();
    _recordLink(BleLinkLogKind.linkLost, reason);
    if (reconnectDelays.isEmpty) {
      _phase = BleConnectPhase.linkLost;
      _statusText = 'การเชื่อมต่อหลุด: $reason';
      _notify();
      return;
    }
    _phase = BleConnectPhase.reconnecting;
    _scheduleReconnect(token, dropReason: reason);
    _notify();
  }

  void _scheduleReconnect(int token, {required String dropReason}) {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    final int nextAttempt = _reconnectAttempt + 1;
    final int backoffCount = reconnectDelays.length;
    final Duration delay = _reconnectAttempt < backoffCount
        ? reconnectDelays[_reconnectAttempt]
        : reconnectDelays.last;
    final String attemptLabel = nextAttempt <= backoffCount
        ? 'ครั้งที่ $nextAttempt/$backoffCount'
        : 'ครั้งที่ $nextAttempt · ลองทุก ${_formatDelay(delay)}';
    _recordLink(
      BleLinkLogKind.reconnectScheduled,
      'จะเชื่อมต่อใหม่อัตโนมัติใน ${_formatDelay(delay)} '
          '($attemptLabel) หลังหลุด: $dropReason',
      attempt: nextAttempt,
    );
    _statusText =
        'การเชื่อมต่อหลุด: $dropReason · กำลังเชื่อมต่อใหม่อัตโนมัติใน '
        '${_formatDelay(delay)} ($attemptLabel)';
    _reconnectTimer = Timer(
      delay,
      () => unawaited(_attemptReconnect(token, dropReason)),
    );
  }

  Future<void> _attemptReconnect(int token, String dropReason) async {
    if (!_active(token)) {
      return;
    }
    final BleDeviceInfo? device = _selectedDevice;
    if (device == null || _phase != BleConnectPhase.reconnecting) {
      return;
    }
    _reconnectAttempt++;
    final int attempt = _reconnectAttempt;
    final int backoffCount = reconnectDelays.length;
    final String attemptLabel = attempt <= backoffCount
        ? 'ครั้งที่ $attempt/$backoffCount'
        : 'ครั้งที่ $attempt · ลองทุก ${_formatDelay(reconnectDelays.last)}';
    _recordLink(
      BleLinkLogKind.reconnectAttempt,
      'กำลังเชื่อมต่อใหม่อัตโนมัติ $attemptLabel '
          '(สาเหตุที่หลุด: $dropReason)',
      attempt: attempt,
    );
    _statusText = 'กำลังเชื่อมต่อใหม่อัตโนมัติ ($attemptLabel)…';
    _notify();

    try {
      await gateway.connect(device.id, timeout: const Duration(seconds: 20));
      if (!_active(token) || _phase != BleConnectPhase.reconnecting) {
        return;
      }
      final bool ready = await _discoverAndSubscribe(token, device.id);
      if (!ready || !_active(token) || _phase != BleConnectPhase.reconnecting) {
        return;
      }
      _phase = BleConnectPhase.connected;
      _connectionError = null;
      _reconnectAttempt = 0;
      _recordLink(
        BleLinkLogKind.reconnectSucceeded,
        'เชื่อมต่อใหม่อัตโนมัติสำเร็จในครั้งที่ $attempt',
        attempt: attempt,
      );
      _statusText = _connectedStatusText(reconnected: true);
      _notify();
    } catch (error) {
      if (!_active(token)) {
        return;
      }
      final String message = describeBleError(error);
      _recordLink(
        BleLinkLogKind.reconnectFailed,
        'เชื่อมต่อใหม่อัตโนมัติ $attemptLabel ไม่สำเร็จ: $message',
        attempt: attempt,
      );
      try {
        await gateway.disconnect(device.id);
      } catch (_) {
        // Best-effort cleanup of a half-open reconnect attempt.
      }
      if (!_active(token) || _phase != BleConnectPhase.reconnecting) {
        return;
      }
      _connectionError = message;
      // After the initial backoff steps are exhausted, keep retrying at the
      // last delay (8 s by default) until the user cancels/disconnects/forgets.
      _scheduleReconnect(token, dropReason: dropReason);
      final Duration nextDelay = _reconnectAttempt < backoffCount
          ? reconnectDelays[_reconnectAttempt]
          : reconnectDelays.last;
      final String nextLabel = (_reconnectAttempt + 1) <= backoffCount
          ? 'ครั้งที่ ${_reconnectAttempt + 1}/$backoffCount'
          : 'ครั้งที่ ${_reconnectAttempt + 1} · ลองทุก ${_formatDelay(nextDelay)}';
      _statusText =
          'ต่อใหม่อัตโนมัติ $attemptLabel ไม่สำเร็จ: $message · '
          'จะลองใหม่ใน ${_formatDelay(nextDelay)} ($nextLabel)';
      _notify();
    }
  }

  /// Clears the packet log for the current session.
  void clearPackets() {
    if (_disposed || _selectedDevice == null) {
      return;
    }
    _packets.clear();
    _droppedPackets = 0;
    _exportMessage = null;
    _notify();
  }

  /// Ends the connection explicitly (also cancels a pending automatic
  /// reconnect), stops any periodic auto-search and forgets the remembered
  /// device so the app does not reconnect behind the user's back.
  Future<void> disconnect() async {
    _connectToken++;
    _cancelAutoSearch();
    _autoSearchWanted = false;
    final bool wasAutoScanning =
        _autoSearchOwnedScan && _phase == BleConnectPhase.scanning;
    _autoSearchOwnedScan = false;
    _scanTimer?.cancel();
    _scanTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _reconnectAttempt = 0;
    if (wasAutoScanning) {
      try {
        await gateway.stopScan();
      } catch (_) {
        // Best-effort stop of an auto-search window.
      }
    }
    final StreamSubscription<BleConnectionEvent>? oldSub = _connectionSub;
    _connectionSub = null;
    if (oldSub != null) {
      unawaited(oldSub.cancel());
    }
    final BleDeviceInfo? device = _selectedDevice;
    if (device != null) {
      try {
        await gateway.disconnect(device.id);
      } catch (_) {
        // The UI leaves the session regardless of the teardown result.
      }
    }
    if (_disposed) {
      return;
    }
    _selectedDevice = null;
    _services = const <BleServiceInfo>[];
    _probes.clear();
    _packets.clear();
    _linkLog.clear();
    _droppedPackets = 0;
    _connectionError = null;
    _resetRealScaleState();
    unawaited(_clearRemembered());
    if (_disposed) {
      return;
    }
    _phase = BleConnectPhase.scanFinished;
    _statusText = _devices.isEmpty
        ? 'ตัดการเชื่อมต่อแล้ว · แตะสแกนเพื่อค้นหาอีกครั้ง'
        : 'ตัดการเชื่อมต่อแล้ว · เลือกอุปกรณ์เพื่อเชื่อมต่อใหม่';
    _notify();
  }

  /// "ลืมอุปกรณ์": ends any session, clears the remembered device and stops
  /// periodic auto-search. The caller (connect page) starts a fresh manual
  /// scan afterwards.
  Future<void> forgetDevice() async {
    await disconnect();
  }

  /// Writes and shares the raw packet + link log JSON.
  Future<void> exportLog() async {
    final BleDeviceInfo? device = _selectedDevice;
    if (_disposed || device == null || _exporting) {
      return;
    }
    _exporting = true;
    _exportMessage = null;
    _notify();
    try {
      final DateTime now = DateTime.now();
      final String json = buildBleExportJson(
        device: device,
        services: _services,
        packets: _packets,
        linkLog: _linkLog,
        exportedAt: now,
        droppedPackets: _droppedPackets,
      );
      final String fileName =
          'dropa_ble_${_safeFileToken(device.displayName)}_${_fileTimestamp(now)}.json';
      final BleExportResult result = await exportStore.saveAndShare(
        fileName: fileName,
        content: json,
        subject: 'DROPA BLE packet log — ${device.displayName}',
      );
      _lastExportPath = result.path;
      _exportMessage = result.shareError == null
          ? 'บันทึกและส่งออกแล้ว: ${result.path}'
          : 'บันทึกไฟล์แล้ว (${result.path}) แต่เปิดหน้าส่งออกไม่ได้: ${result.shareError}';
    } catch (error) {
      _exportMessage = 'ส่งออกไม่สำเร็จ: ${describeBleError(error)}';
    } finally {
      _exporting = false;
      _notify();
    }
  }

  static String _safeFileToken(String name) {
    final String cleaned = name
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final String token = cleaned.isEmpty ? 'device' : cleaned;
    return token.length > 24 ? token.substring(0, 24) : token;
  }

  static String _fileTimestamp(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}${two(time.month)}${two(time.day)}_'
        '${two(time.hour)}${two(time.minute)}${two(time.second)}';
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelAutoSearch();
    _scanTimer?.cancel();
    _scanTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _packetNotifyTimer?.cancel();
    _packetNotifyTimer = null;
    _statusNotifier.dispose();
    _packetLogNotifier.dispose();
    unawaited(_scanSub.cancel());
    unawaited(_availabilitySub.cancel());
    unawaited(_packetSub.cancel());
    unawaited(_connectionSub?.cancel());
    _connectionSub = null;
    final BleDeviceInfo? device = _selectedDevice;
    if (device != null) {
      unawaited(
        gateway.disconnect(device.id).catchError((Object _) {
          // Best-effort cleanup when leaving the page.
        }),
      );
    }
    super.dispose();
  }
}

/// Tiny [ChangeNotifier] wrapper used for state-only / log-only streams so the
/// connect page and Brew screen can subscribe to the slice they need.
class _PingNotifier extends ChangeNotifier {
  void ping() => notifyListeners();
}
