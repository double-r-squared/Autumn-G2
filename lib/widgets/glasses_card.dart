import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/glasses/glasses_service.dart';
import '../theme/autumn_theme.dart';
import 'autumn_widgets.dart';

class GlassesCard extends StatelessWidget {
  final AppState state;

  const GlassesCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final p = AutumnPalette.of(context);
    final connected = state.bridge == GlassesConnectionState.connected;
    final connecting = state.bridge == GlassesConnectionState.connecting;

    return AutumnCard(
      child: Row(
        children: [
          AutumnStatusDot(connected: connected),
          const SizedBox(width: 8),
          Text(
            'Glasses',
            style: autumnText(p, size: 17, letterSpacing: -0.17),
          ),
          const Spacer(),
          AutumnYellowButton(
            label: connected
                ? 'Connected'
                : connecting
                    ? 'Connecting'
                    : 'Connect',
            iconPath: AutumnIcons.glasses,
            tone: connected || connecting
                ? AutumnButtonTone.muted
                : AutumnButtonTone.yellow,
            onTap: connected || connecting
                ? null
                : () => unawaited(state.connectGlasses()),
          ),
        ],
      ),
    );
  }
}
