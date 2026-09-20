import 'package:barbershop_app/core/config/api_config.dart';
import 'package:barbershop_app/core/services/api_result.dart';
import 'package:barbershop_app/core/services/api_service.dart';
import 'package:barbershop_app/core/utils/money.dart';
import 'package:barbershop_app/core/utils/user_messages.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatEtb', () {
    test('groups thousands and drops cents when whole', () {
      expect(formatEtb(12500), '12,500 ETB');
      expect(formatEtb(0), '0 ETB');
      expect(formatEtb(null), '0 ETB');
    });

    test('keeps two decimals when cents are present', () {
      expect(formatEtb(12500.5), '12,500.50 ETB');
    });

    test('parseEtb rejects empty, negative and garbage', () {
      expect(parseEtb(''), isNull);
      expect(parseEtb('-5'), isNull);
      expect(parseEtb('abc'), isNull);
      expect(parseEtb('1,200'), 1200);
      expect(parseEtb(' 300 ETB '), 300);
    });
  });

  group('ApiConfig.parseEndpoint', () {
    test('bare host keeps fallback port', () {
      final p = ApiConfig.parseEndpoint('192.168.1.10', fallbackPort: 8090);
      expect(p.host, '192.168.1.10');
      expect(p.port, 8090);
      expect(p.scheme, isNull);
    });

    test('host:port and http scheme are parsed', () {
      final p = ApiConfig.parseEndpoint('http://10.0.0.5:8080/api/v1');
      expect(p.host, '10.0.0.5');
      expect(p.port, 8080);
      expect(p.scheme, 'http');
    });

    test('https origin without port implies 443', () {
      final p = ApiConfig.parseEndpoint('https://api.kemekem.et');
      expect(p.host, 'api.kemekem.et');
      expect(p.port, 443);
      expect(p.scheme, 'https');
    });
  });

  group('ApiService.localIsoWithOffset', () {
    test('keeps the local calendar day and appends the UTC offset', () {
      final local = DateTime(2026, 9, 20);
      final iso = ApiService.localIsoWithOffset(local);
      expect(iso, startsWith('2026-09-20T00:00:00'));
      expect(RegExp(r'[+-]\d{2}:\d{2}$').hasMatch(iso), isTrue);
    });
  });

  group('ApiResult', () {
    test('distinguishes transport failure from server rejection', () {
      const offline = ApiResult<void>.failure('offline');
      const rejected = ApiResult<void>.failure('nope', statusCode: 409);
      expect(offline.isNetworkError, isTrue);
      expect(offline.isServerRejection, isFalse);
      expect(rejected.isNetworkError, isFalse);
      expect(rejected.isServerRejection, isTrue);
    });
  });

  group('UserMessages.friendly', () {
    test('hides developer copy and exceptions', () {
      expect(UserMessages.friendly('Cannot reach backend. Run: make up && make boot-backend'),
          UserMessages.cannotConnect);
      expect(UserMessages.friendly('SocketException: Connection refused'), UserMessages.cannotConnect);
      expect(UserMessages.friendly('Exception: something'), UserMessages.genericFailure);
    });

    test('passes short server messages through', () {
      expect(UserMessages.friendly('Slot already booked'), 'Slot already booked');
    });
  });
}
