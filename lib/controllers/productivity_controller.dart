import 'package:flutter/widgets.dart';

import '../services/productivity_service.dart';

class ProductivityController extends ChangeNotifier with WidgetsBindingObserver {
  ProductivityController({ProductivityService? service})
    : service = service ?? ProductivityService() {
    this.service.onChanged = notifyListeners;
    WidgetsBinding.instance.addObserver(this);
  }

  final ProductivityService service;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      service.pauseTimers();
    }
  }

  void pauseTimers() => service.pauseTimers();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    service.dispose();
    super.dispose();
  }
}
