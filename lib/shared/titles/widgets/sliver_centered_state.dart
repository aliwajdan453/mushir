import 'package:material_ui/material_ui.dart';

/// Fills the rest of the page and keeps [child] clear of the bottom bar.
class SliverCenteredState extends StatelessWidget {
  const SliverCenteredState({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SliverFillRemaining(
    hasScrollBody: false,
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: child,
    ),
  );
}
