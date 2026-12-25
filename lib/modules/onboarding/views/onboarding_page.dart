import 'package:material_ui/material_ui.dart';

import '../widgets/intro_view.dart';
import 'picker_page.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  bool _started = false;

  @override
  Widget build(BuildContext context) {
    return _started
        ? const PickerPage()
        : IntroView(onStart: () => setState(() => _started = true));
  }
}
