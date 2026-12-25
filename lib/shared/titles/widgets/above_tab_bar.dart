import 'package:material_ui/material_ui.dart';

/// Keeps a centred state clear of the translucent tab bar.
class AboveTabBar extends StatelessWidget {
  const AboveTabBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
    child: child,
  );
}
