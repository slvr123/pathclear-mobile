import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pathclear/services/esp32_camera.dart';

void main() {
  test('accepts private IPv4 and defaults to firmware stream path', () {
    expect(
      cameraFrameUri('http://192.168.1.7').toString(),
      'http://192.168.1.7:81/stream',
    );
    for (final bad in [
      'http://example.com',
      'http://8.8.8.8',
      'http://172.32.0.1',
      'https://192.168.1.1',
      'http://192.168.1.1/control',
      'http://user:pass@10.0.0.1',
    ]) {
      expect(() => cameraFrameUri(bad), throwsFormatException);
    }
  });
  test('rejects redirects and non-image responses', () async {
    for (final response in [
      http.Response('', 302, headers: {'location': 'http://example.com'}),
      http.Response('oops', 200),
    ]) {
      final camera = Esp32Camera(
        createClient: () => MockClient((request) async {
          expect(request.followRedirects, false);
          return response;
        }),
      );
      await expectLater(camera.capture('http://10.0.0.1'), throwsStateError);
      camera.close();
    }
  });
}
