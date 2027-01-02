import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../ble/ble_connect_controller.dart';
import '../ble/ble_models.dart';
import 'brew_v3_appearance.dart';
import 'brew_v3_themes.dart';
import 'brew_v3_tokens.dart';
import 'brew_v3_view.dart';

TextStyle _sans({
  double size = 13,
  FontWeight weight = FontWeight.w400,
  Color color = BrewV3Colors.textPrimary,
  double? height,
}) {
  return BrewV3Typography.sans(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
  );
}

TextStyle _mono({
  double size = 11.5,
  FontWeight weight = FontWeight.w400,
  Color color = BrewV3Colors.textSub,
}) {
  return BrewV3Typography.mono(
    fontSize: size,
    fontWeight: weight,
    color: color,
  );
}

/// Colours derived from the background theme the user picked so the connect
/// page follows the same look as the Brew screen (`BrewV3Appearance`).
@immutable
class _ConnectPalette {
  const _ConnectPalette({
    required this.isLight,
    required this.textPrimary,
    required this.textSub,
    required this.textLabel,
    required this.accent,
    required this.success,
    required this.error,
    required this.neutralBorder,
    required this.cardFill,
    required this.cardBorder,
    required this.secondaryFill,
    required this.secondaryBorder,
    required this.secondaryText,
    required this.surfaceFill,
    required this.chipFill,
    required this.chipBorder,
    required this.divider,
    required this.barInactive,
    required this.backFill,
    required this.indicateBlue,
    required this.onAccent,
  });

  factory _ConnectPalette.of(BrewBackgroundSelection selection) {
    final BrewV3Appearance a = BrewV3Appearance.of(selection);
    if (a.isLight) {
      return _ConnectPalette(
        isLight: true,
        textPrimary: a.textPrimary,
        textSub: a.textPrimary.withValues(alpha: 0.74),
        textLabel: a.textPrimary.withValues(alpha: 0.62),
        accent: a.accent,
        success: a.targetGreen,
        error: BrewV3Colors.overTarget,
        neutralBorder: const Color(0xFF2A2A30),
        cardFill: const Color(0xFFFFFCF6).withValues(alpha: 0.90),
        cardBorder: a.textPrimary.withValues(alpha: 0.16),
        secondaryFill: a.sheetButtonFill,
        secondaryBorder: a.textPrimary.withValues(alpha: 0.18),
        secondaryText: a.textPrimary,
        surfaceFill: const Color(0xFFFFFCF6).withValues(alpha: 0.82),
        chipFill: a.textPrimary.withValues(alpha: 0.07),
        chipBorder: a.textPrimary.withValues(alpha: 0.16),
        divider: a.textPrimary.withValues(alpha: 0.10),
        barInactive: a.textPrimary.withValues(alpha: 0.22),
        backFill: const Color(0xFFFFFCF6).withValues(alpha: 0.72),
        indicateBlue: const Color(0xFF1F6FA8),
        onAccent: Colors.white,
      );
    }
    const Color cardFill = Color(0xFF141417);
    const Color cardBorder = Color(0xFF2A2A30);
    return _ConnectPalette(
      isLight: false,
      textPrimary: BrewV3Colors.textPrimary,
      textSub: const Color(0xFF9A9AA2),
      textLabel: const Color(0xFF8C8C94),
      accent: BrewV3Colors.accent,
      success: BrewV3Colors.targetGreen,
      error: BrewV3Colors.overTarget,
      neutralBorder: const Color(0xFF2A2A30),
      cardFill: cardFill,
      cardBorder: cardBorder,
      secondaryFill: const Color(0xFF232328),
      secondaryBorder: const Color(0xFF2F2F36),
      secondaryText: Colors.white,
      surfaceFill: const Color(0xFF101013),
      chipFill: const Color(0xFF1A1A1E),
      chipBorder: cardBorder,
      divider: const Color(0xFF1C1C20),
      barInactive: const Color(0xFF3A3A40),
      backFill: const Color(0xFF141417).withValues(alpha: 0.75),
      indicateBlue: const Color(0xFF7CC4FF),
      onAccent: Colors.white,
    );
  }

  final bool isLight;
  final Color textPrimary;
  final Color textSub;
  final Color textLabel;
  final Color accent;
  final Color success;
  final Color error;
  final Color neutralBorder;
  final Color cardFill;
  final Color cardBorder;
  final Color secondaryFill;
  final Color secondaryBorder;
  final Color secondaryText;
  final Color surfaceFill;
  final Color chipFill;
  final Color chipBorder;
  final Color divider;
  final Color barInactive;
  final Color backFill;
  final Color indicateBlue;
  final Color onAccent;
}

/// Connect page following `docs/ui_v3/dropa_connect_ui.html` (approved by the
/// project owner).
///
/// The main screen shows only the radar + scale glyph, the big status title and
/// short human subtitle, device card(s) and the pill buttons. Services,
/// characteristics, the raw packet log, the link log and the safety note live
/// inside the collapsed "ข้อมูลสำหรับนักพัฒนา" section (closed by default),
/// which also holds the "ล้าง" and "ส่งออก" buttons. Raw error strings are
/// never shown on the main screen.
///
/// The [BleConnectController] is owned at app level (created once by
/// `DropaApp` / the root `BrewV3Screen`) and passed in here. This page only
/// observes and drives it: leaving the page disposes the page/radar animation
/// but **never** disposes or disconnects the controller, so a live scale
/// connection survives navigating back to the Brew screen. Only the user's
/// explicit actions ("ตัดการเชื่อมต่อ", "ลืมอุปกรณ์", "สแกนใหม่") end a session.
///
/// Re-entering while a session is already active (connected / connecting /
/// reconnecting / scanning / listing devices) shows that session as-is and
/// does not start a new scan. A fresh controller in [BleConnectPhase.idle]
/// starts its first scan when this page is opened.
///
/// BLE behaviour is unchanged (MY_SCALE fix, 2026-12-24): subscribes only to
/// `FFB0/FFB2`, never reads/writes/subscribes the `F000FFC0` firmware-update
/// service, does not read other characteristics automatically, logs every link
/// loss (time + reason) and reconnects automatically. It does not display a
/// weight, send write commands or parse packet bytes.
class BleConnectPage extends StatefulWidget {
  const BleConnectPage({
    super.key,
    required this.controller,
    this.background = BrewBackgroundSelection.studioBlack,
  });

  /// App-level BLE session controller. The page never disposes it.
  final BleConnectController controller;

  /// Background theme selected by the user on the Brew screen; the page paints
  /// the same [BrewV3Background] and derives its text/card palette from it.
  final BrewBackgroundSelection background;

  @override
  State<BleConnectPage> createState() => _BleConnectPageState();
}

class _BleConnectPageState extends State<BleConnectPage>
    with SingleTickerProviderStateMixin {
  late final BleConnectController _controller;
  late final AnimationController _radarController;

  /// Last device the user tried to connect to. The controller clears
  /// `selectedDevice` on failure; the error state still shows the card with
  /// "ลองอีกครั้ง" for that device.
  BleDeviceInfo? _lastDevice;

  /// "ข้อมูลสำหรับนักพัฒนา" is collapsed by default.
  bool _devExpanded = false;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller;
    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
    // First open on an idle controller starts the permission + scan flow.
    // Any existing session (connected, reconnecting, scanning, list, error)
    // is shown as-is without rescanning.
    // Starting is deferred to after this frame: `start()` notifies listeners
    // synchronously, and the Brew screen behind this route is also listening.
    if (_controller.phase == BleConnectPhase.idle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        if (_controller.phase == BleConnectPhase.idle) {
          unawaited(_controller.start());
        }
      });
    }
  }

  @override
  void dispose() {
    // Intentionally do NOT dispose/disconnect _controller: it is app-level
    // and the connection must survive leaving this page.
    _radarController.dispose();
    super.dispose();
  }

  void _connect(BleDeviceInfo device) {
    setState(() => _lastDevice = device);
    unawaited(_controller.connectDevice(device));
  }

  /// "สแกนใหม่": ends the current session if there is one, then starts a
  /// fresh scan. Uses only existing controller calls.
  Future<void> _scanAgain() async {
    final BleConnectController c = _controller;
    if (c.selectedDevice != null) {
      await c.disconnect();
    }
    _lastDevice = null;
    if (!mounted) {
      return;
    }
    await c.rescan();
  }

  /// "ลืมอุปกรณ์": ends the session, clears the remembered device so no
  /// automatic reconnect happens, then starts a fresh manual scan.
  Future<void> _forgetDevice() async {
    await _controller.forgetDevice();
    _lastDevice = null;
    if (!mounted) {
      return;
    }
    await _controller.rescan();
  }

  @override
  Widget build(BuildContext context) {
    final _ConnectPalette palette = _ConnectPalette.of(widget.background);
    return Scaffold(
      backgroundColor: widget.background.baseColor,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fill(
            child: BrewV3Background(selection: widget.background),
          ),
          SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Positioned.fill(
                  child: ListenableBuilder(
                    // State-only notifier: decoded values arrive per packet and
                    // must not rebuild the whole diagnostics page.
                    listenable: _controller.statusListenable,
                    builder: (BuildContext context, Widget? _) =>
                        _buildPage(context, palette),
                  ),
                ),
                Positioned(
                  top: 4,
                  left: 4,
                  child: BackButton(
                    key: const Key('ble-back-button'),
                    color: palette.textPrimary,
                    style: IconButton.styleFrom(
                      backgroundColor: palette.backFill,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPage(BuildContext context, _ConnectPalette p) {
    final BleConnectController c = _controller;
    final BleConnectPhase phase = c.phase;
    final BleDeviceInfo? selected = c.selectedDevice;
    final bool hasSession = selected != null;

    bool rings = false;
    Color coreBorder = p.neutralBorder;
    String title = '';
    String subtitle = '';
    final List<Widget> cards = <Widget>[];
    _ActionSpec? centeredPrimary;
    _ActionSpec? secondary;

    if (selected != null) {
      switch (phase) {
        case BleConnectPhase.connecting:
          rings = true;
          coreBorder = p.accent;
          title = 'กำลังเชื่อมต่อ…';
          subtitle = 'รอสักครู่';
          cards.add(
            _cardFor(
              selected,
              subtitle: 'กำลังเชื่อมต่อ',
              buttonKey: const Key('ble-disconnect-button'),
              buttonLabel: 'ยกเลิก',
              onTap: c.disconnect,
              palette: p,
            ),
          );
        case BleConnectPhase.connected:
          coreBorder = p.success;
          title = 'เชื่อมต่อแล้ว';
          subtitle = 'ครั้งหน้าจะต่อให้อัตโนมัติ';
          cards.add(
            _cardFor(
              selected,
              subtitle: 'เชื่อมต่ออยู่',
              buttonKey: const Key('ble-disconnect-button'),
              buttonLabel: 'ตัดการเชื่อมต่อ',
              onTap: c.disconnect,
              palette: p,
            ),
          );
          secondary = _ActionSpec(
            buttonKey: const Key('ble-forget-button'),
            label: 'ลืมอุปกรณ์',
            onTap: _forgetDevice,
            kind: _PillKind.secondary,
          );
        case BleConnectPhase.reconnecting:
          rings = true;
          coreBorder = p.accent;
          title = 'กำลังเชื่อมต่อใหม่…';
          subtitle = 'รอสักครู่';
          cards.add(
            _cardFor(
              selected,
              subtitle: 'กำลังเชื่อมต่อใหม่',
              buttonKey: const Key('ble-disconnect-button'),
              buttonLabel: 'ยกเลิก',
              onTap: c.disconnect,
              palette: p,
            ),
          );
        case BleConnectPhase.linkLost:
          coreBorder = p.error;
          title = 'การเชื่อมต่อหลุด';
          subtitle = 'ลองเชื่อมต่อตาชั่งอีกครั้ง';
          cards.add(
            _cardFor(
              selected,
              subtitle: 'ยังไม่เชื่อมต่อ',
              buttonKey: const Key('ble-reconnect-button'),
              buttonLabel: 'ลองอีกครั้ง',
              onTap: () => _connect(selected),
              palette: p,
            ),
          );
          secondary = _ActionSpec(
            buttonKey: const Key('ble-rescan-button'),
            label: 'สแกนใหม่',
            onTap: _scanAgain,
            kind: _PillKind.secondary,
          );
        default:
          rings =
              phase == BleConnectPhase.connecting ||
              phase == BleConnectPhase.reconnecting;
          coreBorder = phase == BleConnectPhase.connected
              ? p.success
              : p.accent;
          title = 'กำลังเชื่อมต่อ…';
          subtitle = 'รอสักครู่';
          cards.add(
            _cardFor(
              selected,
              subtitle: 'กำลังเชื่อมต่อ',
              buttonKey: const Key('ble-disconnect-button'),
              buttonLabel: 'ยกเลิก',
              onTap: c.disconnect,
              palette: p,
            ),
          );
      }
    } else {
      switch (phase) {
        case BleConnectPhase.scanning:
          rings = true;
          coreBorder = p.neutralBorder;
          title = 'กำลังหาตาชั่ง…';
          subtitle = 'เปิดตาชั่งและวางไว้ใกล้มือถือ';
          for (final BleDeviceInfo device in c.devices) {
            cards.add(
              _cardFor(
                device,
                subtitle: 'ตาชั่ง Bluetooth',
                buttonKey: Key('ble-device-${device.id}'),
                buttonLabel: 'เชื่อมต่อ',
                onTap: () => _connect(device),
                palette: p,
              ),
            );
          }
          secondary = _ActionSpec(
            buttonKey: const Key('ble-stop-scan-button'),
            label: 'หยุดสแกน',
            onTap: c.stopScanNow,
            kind: _PillKind.secondary,
          );
        case BleConnectPhase.requestingPermission:
          rings = true;
          coreBorder = p.accent;
          title = 'กำลังขอสิทธิ์ Bluetooth…';
          subtitle = 'รอสักครู่';
        case BleConnectPhase.permissionDenied:
          coreBorder = p.error;
          title = 'ยังไม่ได้รับสิทธิ์ Bluetooth';
          subtitle = 'อนุญาตให้แอปใช้ Bluetooth ในการตั้งค่า แล้วลองอีกครั้ง';
          centeredPrimary = _ActionSpec(
            buttonKey: const Key('ble-retry-permission-button'),
            label: 'ขอสิทธิ์อีกครั้ง',
            onTap: c.retryPermission,
            kind: _PillKind.primary,
          );
        case BleConnectPhase.bluetoothOff:
          coreBorder = p.error;
          title = 'Bluetooth ปิดอยู่';
          subtitle = 'เปิด Bluetooth แล้วลองอีกครั้ง';
          centeredPrimary = _ActionSpec(
            buttonKey: const Key('ble-retry-button'),
            label: 'ลองอีกครั้ง',
            onTap: c.retry,
            kind: _PillKind.primary,
          );
        case BleConnectPhase.unsupported:
          coreBorder = p.error;
          title = 'ไม่รองรับ Bluetooth LE';
          subtitle = 'อุปกรณ์นี้ใช้ตาชั่ง Bluetooth ไม่ได้';
        case BleConnectPhase.failed:
          coreBorder = p.error;
          title = 'เชื่อมต่อไม่สำเร็จ';
          if (c.connectionError != null) {
            subtitle = 'ลองเข้าใกล้ตาชั่งแล้วเชื่อมต่ออีกครั้ง';
            final BleDeviceInfo? last = _lastDevice;
            if (last != null) {
              cards.add(
                _cardFor(
                  last,
                  subtitle: 'ยังไม่เชื่อมต่อ',
                  buttonKey: const Key('ble-retry-button'),
                  buttonLabel: 'ลองอีกครั้ง',
                  onTap: () => _connect(last),
                  palette: p,
                ),
              );
            } else {
              centeredPrimary = _ActionSpec(
                buttonKey: const Key('ble-retry-button'),
                label: 'ลองอีกครั้ง',
                onTap: c.retry,
                kind: _PillKind.primary,
              );
            }
          } else {
            subtitle = 'ลองอีกครั้ง หรือสแกนหาใหม่';
            centeredPrimary = _ActionSpec(
              buttonKey: const Key('ble-retry-button'),
              label: 'ลองอีกครั้ง',
              onTap: c.retry,
              kind: _PillKind.primary,
            );
          }
          secondary = _ActionSpec(
            buttonKey: const Key('ble-rescan-button'),
            label: 'สแกนใหม่',
            onTap: _scanAgain,
            kind: _PillKind.secondary,
          );
        case BleConnectPhase.scanFinished:
          if (c.devices.isNotEmpty) {
            coreBorder = p.neutralBorder;
            title = 'เลือกตาชั่ง';
            subtitle = 'แตะการ์ดด้านล่างเพื่อเชื่อมต่อ';
            for (final BleDeviceInfo device in c.devices) {
              cards.add(
                _cardFor(
                  device,
                  subtitle: 'ตาชั่ง Bluetooth',
                  buttonKey: Key('ble-device-${device.id}'),
                  buttonLabel: 'เชื่อมต่อ',
                  onTap: () => _connect(device),
                  palette: p,
                ),
              );
            }
          } else {
            coreBorder = p.neutralBorder;
            title = 'ไม่พบตาชั่ง';
            subtitle = 'เช็กว่าเปิดตาชั่ง Bluetooth และปิดแอพอื่นที่ต่ออยู่';
          }
          secondary = _ActionSpec(
            buttonKey: const Key('ble-rescan-button'),
            label: 'สแกนใหม่',
            onTap: _scanAgain,
            kind: _PillKind.secondary,
          );
        case BleConnectPhase.idle:
          coreBorder = p.neutralBorder;
          title = 'พร้อมค้นหาตาชั่ง';
          subtitle = 'แตะสแกนใหม่เพื่อค้นหาตาชั่ง';
          secondary = _ActionSpec(
            buttonKey: const Key('ble-rescan-button'),
            label: 'สแกนใหม่',
            onTap: _scanAgain,
            kind: _PillKind.secondary,
          );
        case BleConnectPhase.connecting:
        case BleConnectPhase.connected:
        case BleConnectPhase.reconnecting:
        case BleConnectPhase.linkLost:
          break;
      }
    }

    final List<Widget> children = <Widget>[
      _Radar(
        ringsVisible: rings,
        coreBorder: coreBorder,
        animation: _radarController,
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          title,
          key: const Key('ble-state-title'),
          textAlign: TextAlign.center,
          style: _sans(
            size: 22,
            weight: FontWeight.w600,
            color: p.textPrimary,
            height: 1.25,
          ),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        subtitle,
        key: const Key('ble-state-subtitle'),
        textAlign: TextAlign.center,
        style: _sans(size: 14, color: p.textSub, height: 1.4),
      ),
      const SizedBox(height: 18),
      if (cards.isNotEmpty)
        for (int i = 0; i < cards.length; i++)
          Padding(
            padding: EdgeInsets.only(
              bottom: i == cards.length - 1 ? 0 : 10,
            ),
            child: cards[i],
          ),
      if (cards.isNotEmpty && (centeredPrimary != null || secondary != null))
        const SizedBox(height: 14),
      if (centeredPrimary != null)
        Center(
          child: _PillButton(
            buttonKey: centeredPrimary.buttonKey,
            label: centeredPrimary.label,
            onTap: centeredPrimary.onTap,
            palette: p,
            kind: centeredPrimary.kind,
          ),
        ),
      if (centeredPrimary != null && secondary != null)
        const SizedBox(height: 10),
      if (secondary != null)
        Center(
          child: _PillButton(
            buttonKey: secondary.buttonKey,
            label: secondary.label,
            onTap: secondary.onTap,
            palette: p,
            kind: secondary.kind,
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: _buildDeveloperSection(p),
      ),
    ];

    return SingleChildScrollView(
      key: hasSession
          ? const Key('ble-session-view')
          : const Key('ble-scan-view'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 388),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }

  Widget _cardFor(
    BleDeviceInfo device, {
    required String subtitle,
    required Key buttonKey,
    required String buttonLabel,
    required VoidCallback? onTap,
    required _ConnectPalette palette,
  }) {
    return _DeviceCard(
      device: device,
      subtitle: subtitle,
      buttonKey: buttonKey,
      buttonLabel: buttonLabel,
      onTap: onTap,
      palette: palette,
    );
  }

  // -------------------------------------------------------------------------
  // "ข้อมูลสำหรับนักพัฒนา" (collapsed by default)
  // -------------------------------------------------------------------------

  Widget _buildDeveloperSection(_ConnectPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          button: true,
          expanded: _devExpanded,
          label: 'ข้อมูลสำหรับนักพัฒนา',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('ble-dev-toggle'),
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _devExpanded = !_devExpanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'ข้อมูลสำหรับนักพัฒนา',
                        style: _sans(
                          size: 13,
                          weight: FontWeight.w600,
                          color: p.textSub,
                        ),
                      ),
                    ),
                    Icon(
                      _devExpanded ? Icons.expand_less : Icons.expand_more,
                      size: 20,
                      color: p.textSub,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_devExpanded)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: _buildDeveloperContent(p),
          ),
      ],
    );
  }

  Widget _buildDeveloperContent(_ConnectPalette p) {
    final BleConnectController c = _controller;
    final bool hasSession = c.selectedDevice != null;
    final bool exporting = c.exporting;
    return Column(
      key: const Key('ble-dev-content'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SafetyNote(palette: p),
        const SizedBox(height: 12),
        _buildDeviceInfo(c, p),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: _PillButton(
                buttonKey: const Key('ble-clear-packets-button'),
                label: 'ล้าง',
                onTap: hasSession && !exporting ? c.clearPackets : null,
                palette: p,
                kind: _PillKind.secondary,
                expand: true,
                minHeight: 48,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PillButton(
                buttonKey: const Key('ble-export-button'),
                label: exporting ? 'กำลังส่งออก…' : 'ส่งออก',
                onTap: hasSession && !exporting ? c.exportLog : null,
                palette: p,
                kind: _PillKind.primary,
                expand: true,
                minHeight: 48,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          hasSession
              ? 'ล้าง = ล้าง packet log · ส่งออก = บันทึก JSON '
                    '(packet + บันทึกการเชื่อมต่อ) แล้วเปิดหน้าส่งออก'
              : 'เชื่อมต่อตาชั่งก่อน จึงจะล้างและส่งออก log ได้',
          style: _sans(size: 11, color: p.textLabel, height: 1.4),
        ),
        if (c.exportMessage != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              c.exportMessage!,
              key: const Key('ble-export-message'),
              style: _sans(
                size: 12,
                color: c.exportMessage!.startsWith('ส่งออกไม่สำเร็จ')
                    ? p.error
                    : p.success,
                height: 1.4,
              ),
            ),
          ),
        if (c.droppedPackets > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'บันทึกครบ ${c.maxPackets} รายการแล้ว จึงทิ้ง ${c.droppedPackets} '
              'packet หลังสุด (ส่งออกเฉพาะที่บันทึกไว้)',
              style: _sans(size: 11.5, color: p.accent, height: 1.4),
            ),
          ),
        if (hasSession) ...<Widget>[
          const SizedBox(height: 18),
          _LinkLogCard(entries: c.linkLog, palette: p),
          const SizedBox(height: 18),
          _ServicesSection(controller: c, palette: p),
          const SizedBox(height: 16),
          _PacketLogSection(controller: c, palette: p),
        ] else ...<Widget>[
          const SizedBox(height: 18),
          _LinkLogCard(entries: c.linkLog, palette: p),
        ],
      ],
    );
  }

  Widget _buildDeviceInfo(BleConnectController c, _ConnectPalette p) {
    final BleDeviceInfo? selected = c.selectedDevice;
    final List<BleDeviceInfo> devices = c.devices;
    final List<Widget> rows = <Widget>[];

    if (selected != null) {
      rows.addAll(_deviceInfoRows(selected, p));
    } else if (c.phase == BleConnectPhase.failed && _lastDevice != null) {
      rows.addAll(_deviceInfoRows(_lastDevice!, p));
    } else if (devices.isEmpty) {
      rows.add(
        Text(
          'ยังไม่พบอุปกรณ์',
          key: const Key('ble-devices-empty'),
          style: _sans(size: 12, color: p.textLabel, height: 1.4),
        ),
      );
    } else {
      rows.add(
        Text(
          'อุปกรณ์ที่พบ (${devices.length})',
          style: _sans(
            size: 12,
            weight: FontWeight.w600,
            color: p.textSub,
          ),
        ),
      );
      for (int i = 0; i < devices.length; i++) {
        if (i > 0) {
          rows.add(const SizedBox(height: 8));
        }
        rows.addAll(_deviceInfoRows(devices[i], p));
      }
    }

    final String? rawError = c.connectionError;
    return Container(
      key: const Key('ble-device-info'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: p.surfaceFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'ข้อมูลอุปกรณ์',
            style: _sans(
              size: 12.5,
              weight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          ...rows,
          if (c.statusText.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'สถานะ: ${c.statusText}',
              key: const Key('ble-dev-status-text'),
              style: _sans(size: 11.5, color: p.textSub, height: 1.4),
            ),
          ],
          if (rawError != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'ข้อผิดพลาดล่าสุด: $rawError',
              key: const Key('ble-dev-raw-error'),
              style: _sans(size: 11.5, color: p.error, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _deviceInfoRows(BleDeviceInfo device, _ConnectPalette p) {
    return <Widget>[
      Text(
        device.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _sans(
          size: 12.5,
          weight: FontWeight.w600,
          color: p.textPrimary,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        'MAC ${device.id} · '
        '${device.rssi != null ? '${device.rssi} dBm' : '-- dBm'}',
        style: _mono(size: 11, color: p.textSub),
      ),
    ];
  }
}

// ---------------------------------------------------------------------------
// Main screen pieces
// ---------------------------------------------------------------------------

class _Radar extends StatelessWidget {
  const _Radar({
    required this.ringsVisible,
    required this.coreBorder,
    required this.animation,
  });

  final bool ringsVisible;
  final Color coreBorder;
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 250,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: <Widget>[
          if (ringsVisible)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  key: const Key('ble-radar-rings'),
                  painter: _RadarRingsPainter(
                    progress: animation,
                    color: BrewV3Colors.accent,
                  ),
                ),
              ),
            ),
          Container(
            key: const Key('ble-status-core'),
            width: 120,
            height: 120,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF141417),
              border: Border.all(color: coreBorder, width: 2),
            ),
            child: CustomPaint(
              key: const Key('ble-scale-glyph'),
              size: const Size(80, 46),
              painter: _ScaleGlyphPainter(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Three staggered rings: scale 0.8 → 1.7, opacity 0.9 → 0 over 2.4 s,
/// delays 0 / 0.8 / 1.6 s (HTML `.r i` + `@keyframes p`).
class _RadarRingsPainter extends CustomPainter {
  _RadarRingsPainter({required this.progress, required this.color})
    : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  static const double _baseDiameter = 150.0;
  static const double _delayFraction = 0.8 / 2.4;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    for (int i = 0; i < 3; i++) {
      final double t = (progress.value - i * _delayFraction) % 1.0;
      final double scale = 0.8 + 0.9 * t;
      final double opacity = 0.9 * (1.0 - t);
      final Paint paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: opacity.clamp(0.0, 1.0));
      canvas.drawCircle(center, _baseDiameter * scale / 2, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RadarRingsPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.progress != progress;
}

/// Vector of the scale from `dropa_connect_ui.html` (80x46 viewBox).
class _ScaleGlyphPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Top bar: <rect x="12" y="2" width="56" height="7" rx="3" fill="#6A6D74"/>
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(12, 2, 56, 7),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF6A6D74),
    );
    // Body: <rect x="4" y="11" width="72" height="30" rx="9"
    //         fill="#232327" stroke="#8D8A84"/>
    final RRect body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4, 11, 72, 30),
      const Radius.circular(9),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0xFF232327));
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF8D8A84),
    );
    // Display: <rect x="34" y="18" width="34" height="15" rx="4"
    //           fill="#07110C"/>
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(34, 18, 34, 15),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFF07110C),
    );
    // Dashed line: <path d="M42 26H60" stroke="#3DDC97" stroke-width="2"
    //               stroke-dasharray="4 3"/>
    final Paint dashPaint = Paint()
      ..color = const Color(0xFF3DDC97)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (double x = 42; x < 60; x += 7) {
      final double end = (x + 4).clamp(42, 60).toDouble();
      canvas.drawLine(Offset(x, 26), Offset(end, 26), dashPaint);
    }
    // Knob: <circle cx="16" cy="26" r="4" fill="#666"/>
    canvas.drawCircle(
      const Offset(16, 26),
      4,
      Paint()..color = const Color(0xFF666666),
    );
  }

  @override
  bool shouldRepaint(covariant _ScaleGlyphPainter oldDelegate) => false;
}

/// Signal bars in the device card (28x24 SVG from the reference).
class _SignalBarsPainter extends CustomPainter {
  const _SignalBarsPainter({required this.active, required this.inactive});

  final Color active;
  final Color inactive;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint bar = Paint()
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      const Offset(4, 20),
      const Offset(4, 15),
      bar..color = active,
    );
    canvas.drawLine(
      const Offset(11, 20),
      const Offset(11, 11),
      bar..color = active,
    );
    canvas.drawLine(
      const Offset(18, 20),
      const Offset(18, 7),
      bar..color = active,
    );
    canvas.drawLine(
      const Offset(25, 20),
      const Offset(25, 3),
      bar..color = inactive,
    );
  }

  @override
  bool shouldRepaint(covariant _SignalBarsPainter oldDelegate) =>
      oldDelegate.active != active || oldDelegate.inactive != inactive;
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.device,
    required this.subtitle,
    required this.buttonKey,
    required this.buttonLabel,
    required this.onTap,
    required this.palette,
  });

  final BleDeviceInfo device;
  final String subtitle;
  final Key buttonKey;
  final String buttonLabel;
  final VoidCallback? onTap;
  final _ConnectPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('ble-device-card-${device.id}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.cardFill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Row(
        children: <Widget>[
          CustomPaint(
            size: const Size(28, 24),
            painter: _SignalBarsPainter(
              active: palette.success,
              inactive: palette.barInactive,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  device.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(
                    size: 15,
                    weight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(size: 12, color: palette.textLabel),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _PillButton(
            buttonKey: buttonKey,
            label: buttonLabel,
            onTap: onTap,
            palette: palette,
            kind: _PillKind.primary,
          ),
        ],
      ),
    );
  }
}

enum _PillKind { primary, secondary }

@immutable
class _ActionSpec {
  const _ActionSpec({
    required this.buttonKey,
    required this.label,
    required this.onTap,
    required this.kind,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback? onTap;
  final _PillKind kind;
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.buttonKey,
    required this.label,
    required this.onTap,
    required this.palette,
    this.kind = _PillKind.primary,
    this.expand = false,
    this.minHeight = 42,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback? onTap;
  final _ConnectPalette palette;
  final _PillKind kind;
  final bool expand;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    final bool primary = kind == _PillKind.primary;
    final Color fill = (primary ? palette.accent : palette.secondaryFill)
        .withValues(alpha: enabled ? 1.0 : 0.42);
    final Color borderColor = primary
        ? Colors.transparent
        : palette.secondaryBorder.withValues(alpha: enabled ? 1.0 : 0.4);
    final Color textColor = (primary ? palette.onAccent : palette.secondaryText)
        .withValues(alpha: enabled ? 1.0 : 0.55);

    final Widget button = Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: _sans(
                  size: 14,
                  weight: FontWeight.w600,
                  color: textColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (expand) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }
}

// ---------------------------------------------------------------------------
// Collapsible developer section
// ---------------------------------------------------------------------------

class _SafetyNote extends StatelessWidget {
  const _SafetyNote({required this.palette});

  final _ConnectPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('ble-safety-note'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: palette.surfaceFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.only(top: 5),
            decoration: BoxDecoration(
              color: palette.accent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'รองรับโปรโตคอลเดียวกับ Crema: ICOMON/MY_SCALE (FFB0/FFB2), '
              'Lefu/Unique Health (FFF0/FFF2), TIMEMORE (181D/2A9D) · '
              'แอปไม่ส่งคำสั่งเขียนไปยังตาชั่ง และไม่แตะ service F000FFC0 '
              '(อ่าน/เขียน/สมัครรับ) · ไม่อ่าน characteristics อื่นอัตโนมัติ',
              key: const Key('ble-safety-note-text'),
              style: _sans(
                size: 11.5,
                color: palette.textSub,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ServicesSection extends StatelessWidget {
  const _ServicesSection({required this.controller, required this.palette});

  final BleConnectController controller;
  final _ConnectPalette palette;

  @override
  Widget build(BuildContext context) {
    final BleConnectController c = controller;
    final List<BleServiceInfo> services = c.services;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Services & Characteristics',
                style: _sans(
                  size: 14,
                  weight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '${services.length} services · ${c.characteristicCount} chars',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: _mono(size: 10.5, color: palette.textLabel),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (services.isEmpty)
          Container(
            key: const Key('ble-services-empty'),
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            decoration: BoxDecoration(
              color: palette.surfaceFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.cardBorder),
            ),
            child: Text(
              c.phase == BleConnectPhase.connecting
                  ? 'กำลังค้นหา services และ characteristics…'
                  : 'ไม่พบ services',
              style: _sans(
                size: 12,
                color: palette.textLabel,
                height: 1.4,
              ),
            ),
          )
        else
          ...services.map(
            (BleServiceInfo service) => _ServiceCard(
              service: service,
              probes: c.probes,
              palette: palette,
            ),
          ),
      ],
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.service,
    required this.probes,
    required this.palette,
  });

  final BleServiceInfo service;
  final Map<String, BleCharacteristicProbe> probes;
  final _ConnectPalette palette;

  @override
  Widget build(BuildContext context) {
    final bool blocked = isBleFirmwareUpdateService(service.uuid);
    return Container(
      key: Key('ble-service-${service.uuid}'),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: palette.surfaceFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Row(
              children: <Widget>[
                Text(
                  blocked ? 'BLOCKED' : 'SERVICE',
                  style: _mono(
                    size: 9.5,
                    weight: FontWeight.w700,
                    color: blocked ? palette.error : palette.accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    shortBleUuid(service.uuid),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _mono(
                      size: 12,
                      weight: FontWeight.w700,
                      color: blocked
                          ? palette.textSub
                          : palette.textPrimary,
                    ),
                  ),
                ),
                Text(
                  '${service.characteristics.length} chars',
                  style: _mono(size: 10, color: palette.textLabel),
                ),
              ],
            ),
          ),
          if (blocked)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Text(
                'service อัปเดตเฟิร์มแวร์ — แอปไม่แตะ service นี้เลย '
                '(ไม่อ่าน ไม่เขียน ไม่สมัครรับ)',
                key: Key('ble-blocked-service-${service.uuid}'),
                style: _sans(
                  size: 11,
                  color: palette.error,
                  height: 1.35,
                ),
              ),
            ),
          if (service.characteristics.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Text(
                'ไม่มี characteristics ที่มองเห็น',
                style: _sans(size: 11.5, color: palette.textLabel),
              ),
            )
          else
            ...service.characteristics.map((BleCharacteristicInfo c) {
              final String key = bleCharacteristicKey(
                c.serviceUuid,
                c.uuid,
              );
              return _CharacteristicRow(
                rowKey: ValueKey<String>('ble-char-$key'),
                characteristic: c,
                probe: probes[key],
                palette: palette,
              );
            }),
        ],
      ),
    );
  }
}

class _CharacteristicRow extends StatelessWidget {
  const _CharacteristicRow({
    required this.rowKey,
    required this.characteristic,
    required this.probe,
    required this.palette,
  });

  final Key rowKey;
  final BleCharacteristicInfo characteristic;
  final BleCharacteristicProbe? probe;
  final _ConnectPalette palette;

  @override
  Widget build(BuildContext context) {
    final bool blocked =
        isBleFirmwareUpdateService(characteristic.serviceUuid) ||
        isBleFirmwareUpdateService(characteristic.uuid);
    final bool isScaleNotify = isBleScaleNotifyCharacteristic(
      characteristic.serviceUuid,
      characteristic.uuid,
    );
    final bool wantsNotify =
        characteristic.supportsNotify || characteristic.supportsIndicate;
    final bool wantsRead = characteristic.supportsRead;
    final List<String> parts = <String>[];
    if (blocked) {
      parts.add('ห้ามแตะ service F000FFC0 (ไม่อ่าน / ไม่เขียน / ไม่สมัครรับ)');
    } else if (isScaleNotify) {
      final String channel =
          '${shortBleUuid(characteristic.serviceUuid)}/${shortBleUuid(characteristic.uuid)}';
      parts.add(
        (probe?.subscribed ?? false)
            ? 'สมัครรับแล้ว ($channel)'
            : 'ยังไม่สมัครรับ ($channel)',
      );
      if (probe?.error != null) {
        parts.add('ผิดพลาด: ${probe!.error}');
      }
    } else {
      if (wantsNotify) {
        parts.add('ไม่ได้สมัครรับ (รองรับ FFB0/FFB2, FFF0/FFF2, 181D/2A9D)');
      }
      if (wantsRead) {
        parts.add('ไม่อ่านอัตโนมัติ');
      }
      if (parts.isEmpty) {
        parts.add(
          characteristic.supportsWrite
              ? 'ไม่ได้ใช้งาน (ห้ามส่งคำสั่งเขียน)'
              : 'ไม่ได้ใช้งาน',
        );
      }
    }
    final bool probedOk = isScaleNotify && (probe?.subscribed ?? false);
    final Color statusColor = blocked || probe?.error != null
        ? palette.error
        : (probedOk ? palette.success : palette.textLabel);

    return Container(
      key: rowKey,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 9),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.divider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            shortBleUuid(characteristic.uuid),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _mono(
              size: 11.5,
              weight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          if (characteristic.properties.isNotEmpty) ...<Widget>[
            const SizedBox(height: 5),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: <Widget>[
                for (final String property in characteristic.properties)
                  _PropertyChip(property: property, palette: palette),
              ],
            ),
          ],
          const SizedBox(height: 5),
          Text(
            parts.join(' · '),
            style: _sans(size: 11, color: statusColor, height: 1.35),
          ),
        ],
      ),
    );
  }
}

String _propertyLabel(String property) {
  return switch (property) {
    'read' => 'READ',
    'write' => 'WRITE',
    'writeWithoutResponse' => 'WRITE NO RSP',
    'notify' => 'NOTIFY',
    'indicate' => 'INDICATE',
    'broadcast' => 'BROADCAST',
    'authenticatedSignedWrites' => 'SIGNED WRITE',
    'extendedProperties' => 'EXTENDED',
    _ => property.toUpperCase(),
  };
}

class _PropertyChip extends StatelessWidget {
  const _PropertyChip({required this.property, required this.palette});

  final String property;
  final _ConnectPalette palette;

  @override
  Widget build(BuildContext context) {
    final bool isWrite =
        property == 'write' || property == 'writeWithoutResponse';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: palette.chipFill,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isWrite
              ? Color.alphaBlend(
                  const Color(0x33FF5A1F),
                  palette.isLight ? Colors.white : const Color(0xFF3A2A22),
                )
              : palette.chipBorder,
        ),
      ),
      child: Text(
        _propertyLabel(property),
        style: _mono(
          size: 9,
          weight: FontWeight.w700,
          color: isWrite ? palette.textLabel : palette.textSub,
        ),
      ),
    );
  }
}

class _PacketLogSection extends StatelessWidget {
  const _PacketLogSection({required this.controller, required this.palette});

  final BleConnectController controller;
  final _ConnectPalette palette;

  static const int _maxVisiblePackets = 200;

  @override
  Widget build(BuildContext context) {
    // Only the raw packet log rebuilds on packets (throttled to ~4/s). Status
    // changes (connect/disconnect/clear) also update the log immediately.
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        controller.statusListenable,
        controller.packetLogListenable,
      ]),
      builder: (BuildContext context, Widget? _) => _buildLog(context),
    );
  }

  Widget _buildLog(BuildContext context) {
    final BleConnectController c = controller;
    final List<BleRawPacket> packets = c.packets;
    final bool connected = c.phase == BleConnectPhase.connected;
    final List<BleRawPacket> visiblePackets = packets.length > _maxVisiblePackets
        ? packets.sublist(packets.length - _maxVisiblePackets).reversed.toList()
        : packets.reversed.toList();
    final int? lastGapMs = c.lastPacketIntervalMs;
    final double? hz = c.packetsPerSecond;
    final int? maxGapMs = c.maxPacketIntervalMs;
    final String? rateStats = lastGapMs == null
        ? null
        : 'อัตรารับน้ำหนักจริง: '
              '${hz == null ? '—' : '~${hz.toStringAsFixed(1)} packet/วิ'} · '
              'ล่าสุด $lastGapMs ms · '
              'สูงสุด ${maxGapMs == null ? '—' : '$maxGapMs ms'}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Flexible(
              child: Text(
                'บันทึก packet ดิบ',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _sans(
                  size: 14,
                  weight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '(${packets.length})',
              key: const Key('ble-packet-count'),
              style: _mono(size: 12, color: palette.textSub),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'บันทึกเฉพาะค่าดิบ (hex) จาก notification ของช่องตาชั่งที่รองรับ '
          '(FFB0/FFB2, FFF0/FFF2, 181D/2A9D) — ไม่อ่าน characteristics '
          'อื่นอัตโนมัติ และไม่แตะ F000FFC0',
          style: _sans(size: 11.5, color: palette.textLabel, height: 1.4),
        ),
        const SizedBox(height: 10),
        if (packets.isEmpty)
          Container(
            key: const Key('ble-packets-empty'),
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            decoration: BoxDecoration(
              color: palette.surfaceFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.cardBorder),
            ),
            child: Text(
              connected
                  ? 'ยังไม่มี packet — รอ notification จากตาชั่ง '
                        '(FFB0/FFB2, FFF0/FFF2, 181D/2A9D) จะถูกบันทึกที่นี่'
                  : 'ยังไม่มี packet',
              style: _sans(
                size: 12,
                color: palette.textLabel,
                height: 1.45,
              ),
            ),
          )
        else ...<Widget>[
          if (rateStats != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                rateStats,
                key: const Key('ble-packet-rate-stats'),
                style: _mono(size: 11, color: palette.textSub),
              ),
            ),
          if (packets.length > _maxVisiblePackets)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'แสดง $_maxVisiblePackets ล่าสุดจาก ${packets.length} รายการ — '
                'ส่งออกได้ทั้งหมด',
                style: _sans(size: 11, color: palette.textLabel),
              ),
            ),
          ...visiblePackets.map(
            (BleRawPacket packet) => _PacketRow(packet: packet, palette: palette),
          ),
        ],
      ],
    );
  }
}

class _PacketRow extends StatelessWidget {
  const _PacketRow({required this.packet, required this.palette});

  final BleRawPacket packet;
  final _ConnectPalette palette;

  static String _time(DateTime time) {
    String two(int v) => v.toString().padLeft(2, '0');
    String three(int v) => v.toString().padLeft(3, '0');
    return '${two(time.hour)}:${two(time.minute)}:${two(time.second)}.'
        '${three(time.millisecond)}';
  }

  @override
  Widget build(BuildContext context) {
    final Color sourceColor = switch (packet.source) {
      BlePacketSource.notification => palette.accent,
      BlePacketSource.indication => palette.indicateBlue,
      BlePacketSource.read =>
        palette.isLight ? const Color(0xFF8A5A20) : BrewV3Colors.cream,
    };
    return Container(
      key: ValueKey<int>(packet.seq),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
      decoration: BoxDecoration(
        color: palette.surfaceFill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                '#${packet.seq}',
                style: _mono(size: 10.5, color: palette.textLabel),
              ),
              const SizedBox(width: 6),
              Text(
                _time(packet.timestamp),
                style: _mono(size: 10.5, color: palette.textLabel),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: sourceColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  blePacketSourceLabel(packet.source),
                  style: _mono(
                    size: 9,
                    weight: FontWeight.w700,
                    color: sourceColor,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${shortBleUuid(packet.characteristicUuid)} · '
                  '${packet.bytes.length} B',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _mono(size: 10.5, color: palette.textSub),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            packet.bytes.isEmpty ? '(ไม่มีข้อมูล)' : packet.hexSpaced,
            key: ValueKey<String>('ble-packet-hex-${packet.seq}'),
            style: _mono(
              size: 11.5,
              weight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

String _linkLogKindLabel(BleLinkLogKind kind) {
  return switch (kind) {
    BleLinkLogKind.connected => 'เชื่อมต่อ',
    BleLinkLogKind.linkLost => 'หลุด',
    BleLinkLogKind.reconnectScheduled => 'ตั้งเวลาต่อใหม่',
    BleLinkLogKind.reconnectAttempt => 'กำลังต่อใหม่',
    BleLinkLogKind.reconnectSucceeded => 'ต่อใหม่สำเร็จ',
    BleLinkLogKind.reconnectFailed => 'ต่อใหม่ไม่สำเร็จ',
    BleLinkLogKind.reconnectGaveUp => 'หยุดต่อใหม่',
  };
}

/// Timestamped connect / link-loss / automatic-reconnect log for the current
/// session. Every disconnect records the time and the reason reported by the
/// gateway and is also included in the JSON export.
class _LinkLogCard extends StatelessWidget {
  const _LinkLogCard({required this.entries, required this.palette});

  final List<BleLinkLogEntry> entries;
  final _ConnectPalette palette;

  static String _time(DateTime time) {
    String two(int v) => v.toString().padLeft(2, '0');
    final DateTime local = time.toLocal();
    return '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
  }

  Color _kindColor(BleLinkLogKind kind) {
    return switch (kind) {
      BleLinkLogKind.connected || BleLinkLogKind.reconnectSucceeded =>
        palette.success,
      BleLinkLogKind.linkLost ||
      BleLinkLogKind.reconnectFailed ||
      BleLinkLogKind.reconnectGaveUp => palette.error,
      BleLinkLogKind.reconnectScheduled ||
      BleLinkLogKind.reconnectAttempt => palette.accent,
    };
  }

  @override
  Widget build(BuildContext context) {
    const int maxVisible = 50;
    final List<BleLinkLogEntry> visible = entries.length > maxVisible
        ? entries.sublist(entries.length - maxVisible).reversed.toList()
        : entries.reversed.toList();
    return Container(
      key: const Key('ble-link-log-card'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: palette.surfaceFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'บันทึกการเชื่อมต่อ / หลุด / ต่อใหม่อัตโนมัติ',
                  style: _sans(
                    size: 12.5,
                    weight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '(${entries.length})',
                key: const Key('ble-link-log-count'),
                style: _mono(size: 11, color: palette.textSub),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'บันทึกเวลาและสาเหตุทุกครั้งที่หลุด แล้วลองเชื่อมต่อใหม่อัตโนมัติ '
            '(รวมอยู่ในไฟล์ส่งออก)',
            style: _sans(
              size: 11,
              color: palette.textLabel,
              height: 1.4,
            ),
          ),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'ยังไม่มีเหตุการณ์',
                key: const Key('ble-link-log-empty'),
                style: _sans(size: 11.5, color: palette.textLabel),
              ),
            )
          else ...<Widget>[
            if (entries.length > maxVisible)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'แสดง $maxVisible ล่าสุดจาก ${entries.length} รายการ',
                  style: _sans(size: 10.5, color: palette.textLabel),
                ),
              ),
            const SizedBox(height: 6),
            for (int i = 0; i < visible.length; i++)
              _LinkLogRow(
                rowKey: ValueKey<String>('ble-link-log-$i'),
                entry: visible[i],
                timeLabel: _time(visible[i].timestamp),
                color: _kindColor(visible[i].kind),
                palette: palette,
              ),
          ],
        ],
      ),
    );
  }
}

class _LinkLogRow extends StatelessWidget {
  const _LinkLogRow({
    required this.rowKey,
    required this.entry,
    required this.timeLabel,
    required this.color,
    required this.palette,
  });

  final Key rowKey;
  final BleLinkLogEntry entry;
  final String timeLabel;
  final Color color;
  final _ConnectPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: rowKey,
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 58,
            child: Text(
              timeLabel,
              style: _mono(size: 10.5, color: palette.textLabel),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              _linkLogKindLabel(entry.kind),
              style: _mono(size: 9.5, weight: FontWeight.w700, color: color),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              entry.reason,
              style: _sans(
                size: 11,
                color: palette.textSub,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
