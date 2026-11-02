import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';

import '../../text.main.dart';
import 'asstra.util.dialog.dart';

/// Where errors end up which nobody is waiting for: writes in the background and errors nothing else catches.
/// Nothing is lost silently: it is logged and, if the user's data is concerned, shown.
class AssTraErrorReporter {
  /// the navigator of the app: the way to a dialog from code which has no widget, see [MaterialApp.navigatorKey]
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  static bool _problemShown = false;

  /// a test which ends with the message still shown leaves the flag set: it never sees the box closed
  @visibleForTesting
  static void reset() => _problemShown = false;

  /// Errors which no zone catches are logged and do not end the app.
  static void install() {
    PlatformDispatcher.instance.onError = (error, stackTrace) {
      debugPrint('Unhandled error: $error\n$stackTrace');
      return true;
    };
  }

  /// Runs a write nobody can wait for (a quest is answered, the next one is due): the app goes on at once,
  /// a failure is reported by [saveFailed].
  static void inBackground(Future<void> save) => unawaited(_report(save));

  static Future<void> _report(Future<void> save) async {
    try {
      await save;
    } catch (exception, stackTrace) {
      saveFailed(exception, stackTrace);
    }
  }

  /// Logs the failure and tells the user, once as long as the message is shown: a disk which is full would
  /// otherwise fail with every answer and stack the messages.
  static void saveFailed(Object exception, StackTrace stackTrace) {
    debugPrint('Saving failed: $exception\n$stackTrace');
    var context = navigatorKey.currentContext;
    if (context == null || _problemShown) return;
    _problemShown = true;
    unawaited(AssTraDialogUtil.showProblemBoxAndWait(context, textSaveFailedTitle, textSaveFailedMessage)
        .whenComplete(() => _problemShown = false));
  }
}
