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

    return AutumnCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AutumnStatusDot(connected: connected),
              const SizedBox(width: 8),
              Text(
                'Glasses',
                style: autumnText(p, size: 17, letterSpacing: -0.17),
              ),
              const Spacer(),
              AutumnYellowButton(
                label: state.hudOpen ? 'Close HUD' : 'Open HUD',
                iconPath: AutumnIcons.glasses,
                tone: state.hudOpen
                    ? AutumnButtonTone.muted
                    : AutumnButtonTone.yellow,
                onTap: state.hudOpen ? state.closeHud : state.openHud,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Bridge: ${state.bridge.name}\nLast input: ${state.lastInput}',
            style: autumnText(
              p,
              size: 13,
              letterSpacing: -0.13,
              color: p.textDim,
            ),
          ),
        ],
      ),
    );
  }
}
