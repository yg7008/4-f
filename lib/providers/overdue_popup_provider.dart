import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../main.dart';

class OverduePopupNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final hiveService = ref.read(hiveServiceProvider);
    return hiveService.getOverduePopupEnabledPreference();
  }

  Future<void> setEnabled(bool value) async {
    state = AsyncData(value);
    final hiveService = ref.read(hiveServiceProvider);
    await hiveService.setOverduePopupEnabledPreference(value);
  }
}

final overduePopupProvider =
    AsyncNotifierProvider<OverduePopupNotifier, bool>(
      OverduePopupNotifier.new,
    );
