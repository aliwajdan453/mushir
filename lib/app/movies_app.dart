import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design_system/foundations/app_theme.dart';
import 'app_gate.dart';

class MoviesApp extends StatelessWidget {
  const MoviesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Movies',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: 1,
          maxScaleFactor: 2,
          child: child!,
        ),
      ),
      home: const AppGate(),
    );
  }
}
