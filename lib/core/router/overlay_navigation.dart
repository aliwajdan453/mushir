import 'package:flutter/widgets.dart';

extension OverlayNavigation on BuildContext {
  void dismissOverlay<T>([T? result]) => Navigator.of(this).pop(result);

  Future<bool> goBack() => Navigator.of(this).maybePop();
}
