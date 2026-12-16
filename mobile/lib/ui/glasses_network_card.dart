import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'components.dart';

/// Survives tab changes. The native activity owns the network request.
class _NetworkRequest extends ValueNotifier<String> {
  _NetworkRequest() : super('idle') {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'status') value = call.arguments as String;
    });
  }
  static const _channel = MethodChannel('pathclear/glasses_wifi');

  Future<void> change(String? password) async {
    if (password != null &&
        const {'requesting', 'connected', 'reconnecting'}.contains(value)) {
      return;
    }
    try {
      await _channel.invokeMethod<void>(
        password == null ? 'leave' : 'join',
        password,
      );
    } on PlatformException {
      value = 'failed';
    } on MissingPluginException {
      value = 'failed';
    }
  }
}

class GlassesNetworkCard extends StatefulWidget {
  const GlassesNetworkCard({super.key});

  /// Requests Android to join the prototype's default glasses hotspot.
  /// Android still asks the user to approve the nearby Wi-Fi connection.
  static Future<void> connectDefault() =>
      _GlassesNetworkCardState.request.change('pathclear123');

  @override
  State<GlassesNetworkCard> createState() => _GlassesNetworkCardState();
}

class _GlassesNetworkCardState extends State<GlassesNetworkCard> {
  static final request = _NetworkRequest();
  final keyField = TextEditingController();
  bool invalid = false;

  @override
  void dispose() {
    keyField.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppCard(
    child: ValueListenableBuilder(
      valueListenable: request,
      builder: (context, state, _) {
        final active = const {
          'requesting',
          'connected',
          'reconnecting',
        }.contains(state);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTitle('Camera Wi-Fi', subtitle: 'PathClear-Glasses'),
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(switch (state) {
                'connected' =>
                  'Android connected. The app will request this network again if the link drops.',
                'reconnecting' =>
                  'Connection lost. Waiting for the glasses network to return.',
                'requesting' => 'Approve the connection in Android.',
                'denied' =>
                  'Permission denied. Join manually using Wi-Fi settings.',
                'failed' =>
                  'Could not join. Check the password or join manually in Android Wi-Fi settings.',
                _ =>
                  'For automatic reconnection on Android 10 or later, enter the glasses Wi-Fi password and approve the request.',
              }),
            ),
            const SizedBox(height: 12),
            if (!active)
              TextField(
                controller: keyField,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: 'Glasses Wi-Fi password (default: pathclear123)',
                  errorText: invalid ? 'Enter 8 to 63 characters.' : null,
                ),
              ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () {
                final password = keyField.text;
                if (!active && (password.length < 8 || password.length > 63)) {
                  setState(() => invalid = true);
                  return;
                }
                setState(() => invalid = false);
                keyField.clear();
                request.change(active ? null : password);
              },
              child: Text(
                active ? 'Release Wi-Fi request' : 'Join glasses Wi-Fi',
              ),
            ),
          ],
        );
      },
    ),
  );
}
