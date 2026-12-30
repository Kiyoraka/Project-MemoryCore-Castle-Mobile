import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'shell.dart';
import 'theme/aurora_glass.dart';
import 'theme/castle_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const CastleApp());
}

class CastleApp extends StatelessWidget {
  const CastleApp({super.key, this.theme = auroraGlass});

  /// The one look every screen reads from.
  final CastleTheme theme;

  @override
  Widget build(BuildContext context) {
    return CastleThemeScope(
      theme: theme,
      child: MaterialApp(
        title: 'MemoryCore Castle',
        debugShowCheckedModeBanner: false,
        theme: theme.toMaterial(),
        home: const CastleShell(),
      ),
    );
  }
}
