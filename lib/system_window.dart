import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Keep the entire Navigator (including modal routes) inside the usable window.
/// SafeArea consumes the system padding once; viewInsets remains available for
/// Scaffold and dialogs to react to the keyboard independently.
class SystemWindow extends StatelessWidget {
  const SystemWindow({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background = theme.scaffoldBackgroundColor;
    final darkBackground = ThemeData.estimateBrightnessForColor(background) == Brightness.dark;
    final icons = darkBackground ? Brightness.light : Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        statusBarIconBrightness: icons,
        statusBarBrightness: darkBackground ? Brightness.dark : Brightness.light,
        systemNavigationBarIconBrightness: icons,
      ),
      child: ColoredBox(color: background, child: SafeArea(child: child)),
    );
  }
}
