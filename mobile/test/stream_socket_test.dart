import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/io_client.dart';
import 'package:image/image.dart' as img;
import 'package:pathclear/services/esp32_camera.dart';

void main() {
  test(
    'real HTTP stream delivers fresh JPEG frames through local test server',
    () async {
      // A loopback proxy simulates the private camera without contacting a LAN device.
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      var requests = 0;
      final jpeg = img.encodeJpg(img.Image(width: 8, height: 4));
      server.listen((request) async {
        requests++;
        request.response.headers.set(
          'content-type',
          'multipart/x-mixed-replace;boundary=frame',
        );
        request.response.bufferOutput = false;
        request.response.add(
          ascii.encode(
            '--frame\r\nContent-Type: image/jpeg\r\nContent-Length: ${jpeg.length}\r\n\r\n',
          ),
        );
        request.response.add(jpeg.sublist(0, 1));
        await request.response.flush();
        request.response.add(jpeg.sublist(1));
        await request.response.close();
      });
      final camera = Esp32Camera(
        createClient: () => IOClient(
          HttpClient()..findProxy = (_) => 'PROXY 127.0.0.1:${server.port}',
        ),
      );
      try {
        for (var i = 0; i < 2; i++) {
          final bytes = await camera.capture('http://192.168.1.100:81/stream');
          expect(bytes, jpeg);
          expect(img.decodeJpg(bytes)!.width, 8);
        }
        expect(requests, 2);
      } finally {
        camera.close();
        await server.close(force: true);
      }
    },
  );
}
