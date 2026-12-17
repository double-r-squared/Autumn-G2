import 'package:material_ui/material_ui.dart';

import 'models/hud_layout.dart';
import 'services/glasses/glasses_factory.dart';
import 'services/glasses/glasses_service.dart';

void main() {
  runApp(const MaterialApp(home: HelloG2Screen()));
}

class HelloG2Screen extends StatefulWidget {
  const HelloG2Screen({super.key});

  @override
  State<HelloG2Screen> createState() => _HelloG2ScreenState();
}

class _HelloG2ScreenState extends State<HelloG2Screen> {
  static const int _containerId = HudLayout.defaultContainerId;
  static const String _containerName = HudLayout.defaultContainerName;

  late final GlassesService _glasses;
  GlassesConnectionState _status = GlassesConnectionState.disconnected;
  bool _hudOpen = false;
  bool _autoStarted = false;
  int _counter = 0;
  String _lastEvent = 'None yet';

  @override
  void initState() {
    super.initState();
    _glasses = createGlassesService();

    _glasses.connectionState.listen((state) {
      if (!mounted) return;
      setState(() => _status = state);
      if (state == GlassesConnectionState.connected &&
          !_autoStarted &&
          Uri.base.queryParameters['autostart'] == '1') {
        _autoStarted = true;
        _sendStartupPage();
      }
    });

    _glasses.inputEvents.listen((event) {
      if (!mounted) return;
      setState(() {
        _lastEvent = '${event.label} (${event.rawCode})';
        if (event.label == 'CLICK') _counter++;
      });
      if (_hudOpen) _pushTextUpdate();
    });

    _glasses.initialize();
  }

  String _formatHudText() =>
      'Hello from G2!\n\nCounter: $_counter\nLast input: $_lastEvent';

  Future<void> _sendStartupPage() async {
    await _glasses.createStartupPage(
      containerId: _containerId,
      containerName: _containerName,
      content: _formatHudText(),
    );
    if (mounted) setState(() => _hudOpen = true);
  }

  Future<void> _pushTextUpdate() async {
    await _glasses.updateText(
      containerId: _containerId,
      containerName: _containerName,
      content: _formatHudText(),
    );
  }

  Future<void> _shutdownPage() async {
    await _glasses.shutdownPage();
    if (mounted) setState(() => _hudOpen = false);
  }

  @override
  void dispose() {
    _glasses.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('G2 Starter Harness')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bridge Status: ${_status.name}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text('HUD Page Open: $_hudOpen'),
                    Text('Counter: $_counter'),
                    Text('Last Glasses Input: $_lastEvent'),
                    if (_status == GlassesConnectionState.browserPreview) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Preview mode: HUD calls are no-ops. '
                        'Open via the Even Hub simulator or app for output.',
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _sendStartupPage,
              child: const Text('1. Open HUD Page (createStartUpPage)'),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _hudOpen
                  ? () {
                      setState(() => _counter++);
                      _pushTextUpdate();
                    }
                  : null,
              child: const Text('2. Increment Counter (textContainerUpgrade)'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _hudOpen ? _shutdownPage : null,
              child: const Text('3. Close HUD Page (shutDownPage)'),
            ),
          ],
        ),
      ),
    );
  }
}
