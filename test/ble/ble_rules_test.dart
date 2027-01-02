import 'package:flutter_test/flutter_test.dart';

import 'package:dropa/ble/ble_models.dart';
import 'package:dropa/ble/universal_ble_gateway.dart';

const String _ffb0 = '0000FFB0-0000-1000-8000-00805F9B34FB';
const String _ffb2 = '0000FFB2-0000-1000-8000-00805F9B34FB';
const String _ffb1 = '0000FFB1-0000-1000-8000-00805F9B34FB';
const String _fff0 = '0000FFF0-0000-1000-8000-00805F9B34FB';
const String _fff2 = '0000FFF2-0000-1000-8000-00805F9B34FB';
const String _fff4 = '0000FFF4-0000-1000-8000-00805F9B34FB';
const String _fff1 = '0000FFF1-0000-1000-8000-00805F9B34FB';
const String _s181d = '0000181D-0000-1000-8000-00805F9B34FB';
const String _c2a9d = '00002A9D-0000-1000-8000-00805F9B34FB';
const String _ffc0 = 'F000FFC0-0000-1000-8000-00805F9B34FB';
const String _ffc1 = 'F000FFC1-0000-1000-8000-00805F9B34FB';
const String _battery = '00002A19-0000-1000-8000-00805F9B34FB';

void main() {
  group('UUID rules', () {
    test('shortBleUuid formats SIG base UUIDs and keeps vendor UUIDs', () {
      expect(shortBleUuid(_ffb0), 'FFB0');
      expect(shortBleUuid(_ffb2), 'FFB2');
      expect(shortBleUuid('0000ffb0-0000-1000-8000-00805f9b34fb'), 'FFB0');
      expect(shortBleUuid(_ffc0), 'F000FFC0-0000-1000-8000-00805F9B34FB');
      expect(shortBleUuid('ffb0'), 'FFB0');
    });

    test('scale service/notify helpers accept ICOMON, Lefu, and TIMEMORE', () {
      expect(isBleScaleService(_ffb0), isTrue);
      expect(isBleScaleService('FFB0'), isTrue);
      expect(isBleScaleService(_fff0), isTrue);
      expect(isBleScaleService('FFF0'), isTrue);
      expect(isBleScaleService(_s181d), isTrue);
      expect(isBleScaleService('181D'), isTrue);
      expect(isBleScaleService(_ffc0), isFalse);
      expect(isBleScaleService(_battery), isFalse);

      expect(detectScaleProtocolForService(_ffb0), ScaleProtocol.icomon);
      expect(detectScaleProtocolForService(_fff0), ScaleProtocol.lefu);
      expect(detectScaleProtocolForService(_s181d), ScaleProtocol.timemore);
      expect(detectScaleProtocolForService(_battery), isNull);

      expect(isBleScaleNotifyCharacteristic(_ffb0, _ffb2), isTrue);
      expect(isBleScaleNotifyCharacteristic('FFB0', 'FFB2'), isTrue);
      expect(isBleScaleNotifyCharacteristic(_ffb0, _ffb1), isFalse);
      expect(isBleScaleNotifyCharacteristic(_fff0, _fff2), isTrue);
      expect(isBleScaleNotifyCharacteristic(_fff0, _fff4), isTrue);
      expect(isBleScaleNotifyCharacteristic(_fff0, _fff1), isTrue);
      expect(isBleScaleNotifyCharacteristic(_s181d, _c2a9d), isTrue);
      expect(isBleScaleNotifyCharacteristic(_s181d, _battery), isFalse);
      expect(isBleScaleNotifyCharacteristic(_ffc0, _ffc1), isFalse);
      expect(isBleScaleNotifyCharacteristic(_ffc0, _ffb2), isFalse);
    });

    test('firmware-update service F000FFC0 is recognised in every form', () {
      expect(isBleFirmwareUpdateService(_ffc0), isTrue);
      expect(isBleFirmwareUpdateService(_ffc1), isTrue);
      expect(isBleFirmwareUpdateService('f000ffc000001000800000805f9b34fb'), isTrue);
      expect(isBleFirmwareUpdateService('F000FFC0'), isTrue);
      expect(isBleFirmwareUpdateService(_ffb0), isFalse);
      expect(isBleFirmwareUpdateService(_battery), isFalse);
      expect(isBleFirmwareUpdateService(''), isFalse);
    });

    test('subscription gate allows ICOMON, Lefu, TIMEMORE and blocks F000FFC0', () {
      expect(bleSubscriptionAllowed(_ffb0, _ffb2), isTrue);
      expect(bleSubscriptionAllowed(_ffb0, _ffb1), isFalse);
      expect(bleSubscriptionAllowed(_ffb0, _ffb2.toLowerCase()), isTrue);
      expect(bleSubscriptionAllowed(_fff0, _fff2), isTrue);
      expect(bleSubscriptionAllowed(_fff0, _fff4), isTrue);
      expect(bleSubscriptionAllowed(_fff0, _fff1), isTrue);
      expect(bleSubscriptionAllowed(_s181d, _c2a9d), isTrue);
      expect(bleSubscriptionAllowed(_ffc0, _ffc1), isFalse);
      expect(bleSubscriptionAllowed(_ffc0, _ffb2), isFalse);
      expect(
        bleSubscriptionAllowed(
          '0000180f-0000-1000-8000-00805f9b34fb',
          _battery,
        ),
        isFalse,
      );
    });

    test('read gate blocks everything in F000FFC0', () {
      expect(bleReadAllowed(_ffc0), isFalse);
      expect(bleReadAllowed(_ffc1), isFalse);
      expect(bleReadAllowed(_ffb0), isTrue);
      expect(bleReadAllowed('0000180f-0000-1000-8000-00805f9b34fb'), isTrue);
      expect(bleReadAllowed(_ffb0, _ffc1), isFalse);
      expect(bleReadAllowed(_ffb0, _ffb2), isTrue);
    });
  });

  group('UniversalBleGateway hard guards (before touching the plugin)', () {
    final UniversalBleGateway gateway = UniversalBleGateway();

    BleCharacteristicInfo char(
      String serviceUuid,
      String uuid,
      List<String> properties,
    ) {
      return BleCharacteristicInfo(
        uuid: uuid,
        serviceUuid: serviceUuid,
        properties: properties,
      );
    }

    test('refuses to subscribe to F000FFC0 even when it advertises notify', () async {
      await expectLater(
        gateway.subscribe(
          'dev',
          char(_ffc0, _ffc1, <String>['read', 'notify', 'indicate']),
        ),
        throwsA(
          isA<BleGatewayException>().having(
            (BleGatewayException e) => e.message,
            'message',
            contains('FFB0/FFB2'),
          ),
        ),
      );
    });

    test('refuses to subscribe to other characteristics in FFB0', () async {
      await expectLater(
        gateway.subscribe('dev', char(_ffb0, _ffb1, <String>['notify'])),
        throwsA(isA<BleGatewayException>()),
      );
      await expectLater(
        gateway.subscribe(
          'dev',
          char('0000180f-0000-1000-8000-00805f9b34fb', _battery, <String>[
            'indicate',
          ]),
        ),
        throwsA(isA<BleGatewayException>()),
      );
    });

    test('refuses to subscribe to FFB2 when it lacks notify/indicate', () async {
      await expectLater(
        gateway.subscribe('dev', char(_ffb0, _ffb2, <String>['read'])),
        throwsA(
          isA<BleGatewayException>().having(
            (BleGatewayException e) => e.message,
            'message',
            contains('notify/indicate'),
          ),
        ),
      );
    });

    test('refuses to read anything inside F000FFC0', () async {
      await expectLater(
        gateway.readCharacteristic('dev', char(_ffc0, _ffc1, <String>['read'])),
        throwsA(
          isA<BleGatewayException>().having(
            (BleGatewayException e) => e.message,
            'message',
            contains('F000FFC0'),
          ),
        ),
      );
      await expectLater(
        gateway.readCharacteristic('dev', char(_ffc0, 'F000FFC2', <String>['read'])),
        throwsA(isA<BleGatewayException>()),
      );
    });

    test('readCharacteristic checks the characteristic service UUID', () async {
      // Even if the characteristic carries FFB2, a read inside F000FFC0 is
      // refused (the service UUID is authoritative for the block).
      await expectLater(
        gateway.readCharacteristic('dev', char(_ffc0, _ffb2, <String>['read'])),
        throwsA(isA<BleGatewayException>()),
      );
    });
  });
}
