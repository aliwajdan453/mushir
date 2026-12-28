import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:movies_app/core/design_system/foundations/app_colors.dart';
import 'package:movies_app/modules/ask_ai/models/ask_ai_state.dart';
import 'package:movies_app/modules/ask_ai/models/llm_types.dart';
import 'package:movies_app/modules/ask_ai/view_models/ask_ai.dart';
import 'package:movies_app/modules/ask_ai/widgets/chat_model_title.dart';
import 'package:movies_app/modules/ask_ai/widgets/context_ring.dart';

import '../../support/fakes.dart';

class _Stub extends AskAi {
  @override
  AskAiState build() =>
      const AskAiState(modelId: 'm', backend: AskAiBackend.cpu);

  void setContext(int? used, int? window) =>
      state = state.copyWith(contextUsed: used, contextWindow: window);

  @override
  Future<void> newChat() async => setContext(null, null);
}

final _ring = find.byType(ContextRingView);
final _paint = find.byKey(const ValueKey('context-ring-paint'));

ContextRingPainter _painter(WidgetTester t) =>
    t.widget<CustomPaint>(_paint).painter! as ContextRingPainter;

void main() {
  setUpAll(loadFonts);

  Future<ProviderContainer> pump(
    WidgetTester t, {
    String name = 'Gemma',
    VoidCallback? onTap,
    double scale = 1,
    Size size = const Size(800, 600),
  }) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      testApp(
        extra: [askAiProvider.overrideWith(_Stub.new)],
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(scale),
          ),
          child: Scaffold(
            body: Center(
              child: ChatModelTitle(name: name, onTap: onTap ?? () {}),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    return ProviderScope.containerOf(t.element(find.byType(ChatModelTitle)));
  }

  Future<void> set(
    WidgetTester t,
    ProviderContainer c,
    int? used,
    int? window,
  ) async {
    (c.read(askAiProvider.notifier) as _Stub).setContext(used, window);
    await t.pumpAndSettle();
  }

  testWidgets('hidden until both values exist and window above 0', (t) async {
    final c = await pump(t);
    expect(_ring, findsNothing);
    await set(t, c, 10, null);
    expect(_ring, findsNothing);
    await set(t, c, 10, 0);
    expect(_ring, findsNothing);
    await set(t, c, 10, 100);
    expect(_ring, findsOneWidget);
  });

  testWidgets('fraction, clamp and warning from 80 percent', (t) async {
    final c = await pump(t);
    await set(t, c, 30, 100);
    expect(_painter(t).fraction, closeTo(0.3, 1e-9));
    expect(_painter(t).color, AppColors.textSecondary);
    await set(t, c, 79, 100);
    expect(_painter(t).color, AppColors.textSecondary);
    await set(t, c, 80, 100);
    expect(_painter(t).color, AppColors.danger);
    await set(t, c, 500, 100);
    expect(_painter(t).fraction, 1);
    expect(find.bySemanticsLabel('Context 100 percent used'), findsOneWidget);
  });

  testWidgets('tap shows the numbers', (t) async {
    final c = await pump(t);
    await set(t, c, 1240, 4096);
    await t.tap(_ring);
    await t.pump();
    expect(find.textContaining('1,240 of 4,096 tokens used'), findsOneWidget);
    expect(find.textContaining('Older messages are shortened'), findsOneWidget);
  });

  testWidgets('model name tap still works', (t) async {
    var taps = 0;
    final c = await pump(t, onTap: () => taps++);
    await set(t, c, 10, 100);
    await t.tap(find.text('Gemma'));
    expect(taps, 1);
  });

  testWidgets('narrow screen, text scale 2, long name', (t) async {
    final c = await pump(
      t,
      name: 'A very long model name that must be cut off somewhere',
      scale: 2,
      size: const Size(320, 600),
    );
    await set(t, c, 10, 100);
    expect(t.takeException(), isNull);
    expect(_ring, findsOneWidget);
    expect(t.getSize(_ring).height, greaterThanOrEqualTo(44));
    expect(t.getSize(_ring).width, greaterThanOrEqualTo(44));
  });

  testWidgets('semantics label is a button', (t) async {
    final c = await pump(t);
    await set(t, c, 30, 100);
    final node = t.getSemantics(
      find.bySemanticsLabel('Context 30 percent used'),
    );
    expect(node.flagsCollection.isButton, isTrue);
  });

  testWidgets('disappears after new chat', (t) async {
    final c = await pump(t);
    await set(t, c, 30, 100);
    expect(_ring, findsOneWidget);
    await c.read(askAiProvider.notifier).newChat();
    await t.pumpAndSettle();
    expect(_ring, findsNothing);
  });
}
