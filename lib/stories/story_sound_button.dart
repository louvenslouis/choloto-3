import 'package:flutter/material.dart';

import '/app_state.dart';
import '/flutter_flow/flutter_flow_icon_button.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/internationalization.dart';

class StorySoundButton extends StatelessWidget {
  const StorySoundButton({super.key, this.onChanged});

  static const size = 40.0;
  final void Function(BuildContext context, bool enabled)? onChanged;

  @override
  Widget build(BuildContext context) {
    final device = FFAppState().devicePreferences;
    final theme = FlutterFlowTheme.of(context);
    final strings = FFLocalizations.of(context);
    return ListenableBuilder(
      listenable: device,
      builder: (context, _) {
        final enabled = device.soundEffects;
        final label = enabled
            ? strings.getVariableText(
                frText: 'Couper le son', enText: 'Mute', crText: 'Koupe son an')
            : strings.getVariableText(
                frText: 'Activer le son',
                enText: 'Unmute',
                crText: 'Mete son an');
        return Semantics(
          toggled: enabled,
          child: Tooltip(
            message: label,
            child: FlutterFlowIconButton(
              key: const ValueKey('story-sound-toggle'),
              buttonSize: size,
              borderRadius: theme.designToken.radius.full,
              icon: Icon(
                enabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                size: 19,
                color: theme.designToken.home.mutedText,
              ),
              onPressed: () async {
                // Web playback needs the original gesture, before the save.
                onChanged?.call(context, !enabled);
                try {
                  await device.setSoundEffects(!enabled);
                } catch (_) {
                  if (!context.mounted) return;
                  if (!enabled) onChanged?.call(context, false);
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    SnackBar(
                        content: Text(strings.getText('settings_save_error'))),
                  );
                }
              },
            ),
          ),
        );
      },
    );
  }
}
