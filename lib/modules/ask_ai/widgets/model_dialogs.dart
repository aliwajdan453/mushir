import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_dialog.dart';
import '../models/byte_format.dart';
import '../models/llm_types.dart';
import '../models/model_fit.dart';

/// Asks before a model that is too big for this phone's RAM is chosen.
Future<bool> confirmTooBig(BuildContext context, LlmModelInfo model) =>
    showAppConfirm(
      context,
      title: '${model.name} may not run well',
      message:
          'This model needs ${modelMinRamGb[model.id]} GB of RAM. '
          'The app may close or run very slowly.',
      confirmLabel: 'Use anyway',
    );

Future<bool> confirmDelete(
  BuildContext context,
  LlmModelInfo model, {
  required bool loaded,
}) => showAppConfirm(
  context,
  title: 'Delete ${model.name}?',
  message:
      'This frees ${formatBytes(model.sizeBytes)}.'
      '${loaded ? ' It is unloaded first.' : ''}',
  confirmLabel: 'Delete',
  destructive: true,
);
