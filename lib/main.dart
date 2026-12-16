import 'package:flutter/material.dart';

import 'app.dart';
import 'bootstrap.dart';
import 'core/audio/recitation_audio_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Wires lock-screen / notification controls on mobile; a no-op on web.
  await RecitationAudioService.init();
  final appBootstrap = await bootstrap();
  runApp(NoorApp(bootstrap: appBootstrap));
}
