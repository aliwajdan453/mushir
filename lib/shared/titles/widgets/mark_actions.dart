import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/components/app_message.dart';
import '../models/title_view.dart';
import '../view_models/marks.dart';
import 'rating_sheet.dart';

/// Runs a mark write and shows one message if it fails.
Future<void> runMark(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (_) {
    if (context.mounted) {
      showAppMessage(context, 'Could not save that. Try again.');
    }
  }
}

/// Opens the rating sheet for [title] and saves what the user picked.
Future<void> rateTitle(
  BuildContext context,
  WidgetRef ref,
  TitleView title,
) async {
  final result = await showRatingSheet(
    context,
    title: title.title,
    rating: title.rating,
    review: title.review,
  );
  if (result == null || !context.mounted) return;
  await runMark(context, () async {
    await ref
        .read(marksProvider.notifier)
        .rateAndReview(
          title.id,
          title.type,
          rating: result.rating,
          review: result.review,
        );
    unawaited(HapticFeedback.successNotification());
  });
}
