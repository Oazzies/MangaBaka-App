import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mangabaka_app/core/constants/app_constants.dart';

class StackSearchController extends ValueNotifier<String> {
  Timer? _debounce;

  StackSearchController() : super('');

  void onChanged(String text) {
    _debounce?.cancel();
    final query = text.trim();
    if (query.isEmpty) {
      value = '';
      return;
    }
    _debounce = Timer(AppConstants.debounceDelay, () => value = query);
  }

  void submit(String text) {
    _debounce?.cancel();
    value = text.trim();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
