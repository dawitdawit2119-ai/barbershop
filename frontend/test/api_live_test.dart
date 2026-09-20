import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Live API smoke for CI. Skipped locally unless RUN_LIVE_API=true.
void main() {
  const runLive = bool.fromEnvironment('RUN_LIVE_API', defaultValue: false);
  const host = String.fromEnvironment('API_HOST', defaultValue: 'localhost');
  const port = int.fromEnvironment('API_PORT', defaultValue: 8090);
  const baseUrl = 'http://$host:$port/api/v1';

  group('Live API', () {
    test('health endpoint responds', () async {
      if (!runLive) {
        // ignore: avoid_print
        print('Skipping live API tests (set RUN_LIVE_API=true)');
        return;
      }

      final res = await http.get(Uri.parse('$baseUrl/actuator/health'));
      expect(res.statusCode, 200);
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      expect(body['status'], anyOf('UP', 'up'));
    });

    test('public style recommendations return catalog matches', () async {
      if (!runLive) return;

      final uri = Uri.parse('$baseUrl/recommendations/styles')
          .replace(queryParameters: {'faceShape': 'oval'});
      final res = await http.get(uri);
      expect(res.statusCode, 200);
      final list = jsonDecode(res.body) as List<dynamic>;
      expect(list, isNotEmpty);
      final first = list.first as Map<String, dynamic>;
      expect(first['styleName'], isNotEmpty);
      expect(first['matchPercentage'], isA<num>());
    });

    test('demo login succeeds against seeded tenant', () async {
      if (!runLive) return;

      final res = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {HttpHeaders.contentTypeHeader: 'application/json'},
        body: jsonEncode({
          'email': 'admin@kemekem.et',
          'password': 'password123',
        }),
      );
      expect(res.statusCode, 200);
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      expect(body['token'], isNotEmpty);
      expect(body['role'], isNotEmpty);
    });
  });
}
