import 'package:freezed_annotation/freezed_annotation.dart';

part '../../generated/core/catalog/catalog_install_state.freezed.dart';

@freezed
abstract class CatalogInstallState with _$CatalogInstallState {
  const factory CatalogInstallState({
    required double progress,
    required bool ready,
  }) = _CatalogInstallState;
}
