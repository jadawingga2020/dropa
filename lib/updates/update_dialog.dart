import 'package:material_ui/material_ui.dart';

import '../ui_v3/brew_v3_appearance.dart';
import '../ui_v3/brew_v3_tokens.dart';
import 'app_update.dart';
import 'update_controller.dart';

/// Shows the DROPA update dialog and keeps it in sync with [update].
///
/// The dialog is barrier-dismissible only while a download is not running, so
/// Android's install permission step can send the user to system settings and
/// let them come back to the same dialog.
Future<void> showUpdateDialog(
  BuildContext context,
  UpdateController update, {
  BrewV3Appearance appearance = BrewV3Appearance.dark,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0x99000000),
    builder: (BuildContext context) =>
        _UpdateDialog(update: update, appearance: appearance),
  );
}

class _UpdateDialog extends StatelessWidget {
  const _UpdateDialog({required this.update, required this.appearance});

  final UpdateController update;
  final BrewV3Appearance appearance;

  TextStyle _text({
    double size = 14,
    FontWeight weight = FontWeight.w400,
    required Color color,
    double? height,
  }) => BrewV3Typography.sans(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
  );

  @override
  Widget build(BuildContext context) {
    final BrewV3Appearance a = appearance;
    return AnimatedBuilder(
      animation: update,
      builder: (BuildContext context, Widget? _) {
        final UpdateStatus status = update.status;
        final UpdateInfo? info = update.availableUpdate;
        final String version = info?.versionLabel ?? '';
        final int percent = ((update.progress ?? 0) * 100).round();

        Widget content;
        List<Widget> actions;
        String title;

        switch (status) {
          case UpdateStatus.available:
            final String? size = _formatBytes(info?.apkSize);
            title = 'มีอัปเดต · $version';
            content = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'เวอร์ชัน $version พร้อมติดตั้งแล้ว',
                  key: const Key('update-dialog-subtitle'),
                  style: _text(
                    size: 14,
                    weight: FontWeight.w600,
                    color: a.sheetText,
                    height: 1.35,
                  ),
                ),
                if (update.isAndroid && size != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    'ดาวน์โหลด · $size',
                    style: _text(size: 12, color: a.sheetSubText),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  update.isAndroid
                      ? 'ดาวน์โหลด APK ภายใน DROPA แล้วยืนยันตัวติดตั้ง Android'
                      : 'บน iPhone ให้เปิดหน้า Release เพื่อดาวน์โหลด IPA ใหม่ แล้วติดตั้งด้วย Sideloadly หรือ TestFlight',
                  style: _text(
                    size: 12,
                    color: a.sheetSubText,
                    height: 1.45,
                  ),
                ),
              ],
            );
            actions = <Widget>[
              TextButton(
                key: const Key('update-dialog-later'),
                onPressed: () {
                  update.dismissPrompt();
                  Navigator.of(context).pop();
                },
                child: Text(
                  'ไว้ทีหลัง',
                  style: _text(
                    size: 13,
                    weight: FontWeight.w600,
                    color: a.sheetSubText,
                  ),
                ),
              ),
              TextButton(
                key: const Key('update-dialog-primary'),
                onPressed: () {
                  if (update.isAndroid) {
                    update.downloadAndInstall();
                  } else {
                    Navigator.of(context).pop();
                    update.openReleasePage();
                  }
                },
                child: Text(
                  update.isAndroid ? 'อัปเดตเป็น $version' : 'เปิดหน้า Release',
                  style: _text(
                    size: 13,
                    weight: FontWeight.w700,
                    color: a.accent,
                  ),
                ),
              ),
            ];
          case UpdateStatus.downloading:
            title = 'กำลังอัปเดต · $version';
            content = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'กำลังดาวน์โหลด… $percent%',
                  key: const Key('update-dialog-downloading'),
                  style: _text(
                    size: 14,
                    weight: FontWeight.w600,
                    color: a.sheetText,
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    key: const Key('update-dialog-progress'),
                    value: update.progress?.clamp(0.0, 1.0).toDouble(),
                    minHeight: 6,
                    backgroundColor: a.sheetBorder,
                    valueColor: AlwaysStoppedAnimation<Color>(a.accent),
                  ),
                ),
              ],
            );
            actions = <Widget>[
              TextButton(
                key: const Key('update-dialog-hide'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'ซ่อน',
                  style: _text(
                    size: 13,
                    weight: FontWeight.w600,
                    color: a.sheetSubText,
                  ),
                ),
              ),
            ];
          case UpdateStatus.permissionRequired:
            title = 'อนุญาตติดตั้งอัปเดต';
            content = Text(
              'อนุญาตให้ DROPA ติดตั้งแอปจากแหล่งอื่น แล้วกลับมากดติดตั้ง',
              key: const Key('update-dialog-message'),
              style: _text(
                size: 14,
                weight: FontWeight.w500,
                color: a.sheetText,
                height: 1.45,
              ),
            );
            actions = <Widget>[
              TextButton(
                key: const Key('update-dialog-close'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'ปิด',
                  style: _text(
                    size: 13,
                    weight: FontWeight.w600,
                    color: a.sheetSubText,
                  ),
                ),
              ),
              TextButton(
                key: const Key('update-dialog-primary'),
                onPressed: update.openInstallPermissionSettings,
                child: Text(
                  'เปิดการตั้งค่าการติดตั้ง',
                  style: _text(
                    size: 13,
                    weight: FontWeight.w700,
                    color: a.accent,
                  ),
                ),
              ),
            ];
          case UpdateStatus.readyToInstall:
            title = 'พร้อมติดตั้งอัปเดต';
            content = Text(
              'ดาวน์โหลดแล้ว · พร้อมติดตั้ง',
              key: const Key('update-dialog-message'),
              style: _text(
                size: 14,
                weight: FontWeight.w500,
                color: a.sheetText,
              ),
            );
            actions = <Widget>[
              TextButton(
                key: const Key('update-dialog-close'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'ปิด',
                  style: _text(
                    size: 13,
                    weight: FontWeight.w600,
                    color: a.sheetSubText,
                  ),
                ),
              ),
              TextButton(
                key: const Key('update-dialog-primary'),
                onPressed: update.installDownloaded,
                child: Text(
                  'ติดตั้งอัปเดต',
                  style: _text(
                    size: 13,
                    weight: FontWeight.w700,
                    color: a.accent,
                  ),
                ),
              ),
            ];
          case UpdateStatus.installPrompted:
            title = 'กำลังติดตั้งอัปเดต';
            content = Text(
              'ทำตามตัวติดตั้งของระบบเพื่ออัปเดตให้เสร็จ',
              key: const Key('update-dialog-message'),
              style: _text(
                size: 14,
                weight: FontWeight.w500,
                color: a.sheetText,
                height: 1.45,
              ),
            );
            actions = <Widget>[
              TextButton(
                key: const Key('update-dialog-close'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'ปิด',
                  style: _text(
                    size: 13,
                    weight: FontWeight.w700,
                    color: a.accent,
                  ),
                ),
              ),
            ];
          case UpdateStatus.error:
            title = 'อัปเดตไม่สำเร็จ';
            content = Text(
              'อัปเดตไม่สำเร็จ: ${update.errorMessage ?? ''}',
              key: const Key('update-dialog-message'),
              style: _text(
                size: 14,
                weight: FontWeight.w500,
                color: a.overTarget,
                height: 1.45,
              ),
            );
            actions = <Widget>[
              TextButton(
                key: const Key('update-dialog-close'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'ปิด',
                  style: _text(
                    size: 13,
                    weight: FontWeight.w600,
                    color: a.sheetSubText,
                  ),
                ),
              ),
              TextButton(
                key: const Key('update-dialog-primary'),
                onPressed: update.downloadedPath != null
                    ? update.installDownloaded
                    : update.downloadAndInstall,
                child: Text(
                  'ลองอีกครั้ง',
                  style: _text(
                    size: 13,
                    weight: FontWeight.w700,
                    color: a.accent,
                  ),
                ),
              ),
            ];
          case UpdateStatus.idle:
          case UpdateStatus.checking:
          case UpdateStatus.upToDate:
            title = 'อัปเดตแอป';
            content = Text(
              status == UpdateStatus.checking
                  ? 'กำลังตรวจสอบอัปเดต…'
                  : 'คุณใช้เวอร์ชันล่าสุดแล้ว',
              key: const Key('update-dialog-message'),
              style: _text(
                size: 14,
                weight: FontWeight.w500,
                color: a.sheetText,
                height: 1.45,
              ),
            );
            actions = <Widget>[
              TextButton(
                key: const Key('update-dialog-close'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'ปิด',
                  style: _text(
                    size: 13,
                    weight: FontWeight.w600,
                    color: a.sheetSubText,
                  ),
                ),
              ),
            ];
        }

        return Dialog(
          key: const Key('update-dialog'),
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Material(
              color: a.sheetSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(color: a.sheetBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: a.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: a.accent.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Icon(
                            Icons.system_update_alt_rounded,
                            size: 20,
                            color: a.accent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            title,
                            key: const Key('update-dialog-title'),
                            style: _text(
                              size: 17,
                              weight: FontWeight.w700,
                              color: a.sheetText,
                              height: 1.25,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    content,
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 4,
                      children: actions,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

String? _formatBytes(int? bytes) {
  if (bytes == null || bytes <= 0) return null;
  final double mb = bytes / (1024 * 1024);
  return '${mb.toStringAsFixed(1)} MB';
}
