import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'ui.dart';

/// Keeps the phone and the server in step without the user tapping anything:
/// sync when the network comes back, when the app returns to the screen,
/// and every 90 seconds while something is still waiting to upload.
class AutoSync with WidgetsBindingObserver {
  static Timer? _timer;
  static StreamSubscription? _net;
  static bool _on = false;

  static void start() {
    if (_on) return;
    _on = true;
    WidgetsBinding.instance.addObserver(_Obs());
    try {
      _net = Connectivity().onConnectivityChanged.listen((r) {
        if (r.any((x) => x != ConnectivityResult.none)) _go();
      });
    } catch (_) {}
    _timer = Timer.periodic(const Duration(seconds: 90), (_) {
      if (S.hasPendingWork) _go();
    });
  }

  static void _go() {
    if (S.cloud.hasSession) S.sync();
  }
}

class _Obs with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) AutoSync._go();
  }
}
