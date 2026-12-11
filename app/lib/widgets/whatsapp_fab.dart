import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config.dart';

/// Floating "click to chat" WhatsApp button (bottom-right), like Forex Signals Live.
class WhatsAppFab extends StatelessWidget {
  const WhatsAppFab({super.key});

  static const _waGreen = Color(0xFF25D366);

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Chat on WhatsApp',
      child: Material(
        color: _waGreen,
        shape: const CircleBorder(),
        elevation: 6,
        shadowColor: Colors.black54,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => launchUrl(Uri.parse(AppConfig.whatsappLink('Hi! I use DayFX Signals and have a question.')), mode: LaunchMode.externalApplication),
          child: const SizedBox(
            width: 54,
            height: 54,
            child: Icon(Icons.chat_rounded, color: Colors.white, size: 26),
          ),
        ),
      ),
    );
  }
}
