import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../repo/flutter_edge_llm_runtime.dart';
import '../repo/llm_runtime.dart';

part '../../../generated/modules/ask_ai/providers/llm_runtime_provider.g.dart';

@Riverpod(keepAlive: true)
LlmRuntime llmRuntime(Ref ref) => FlutterEdgeLlmRuntime();
