import 'do.main.dart';

/// The data of the running app: set once when the app starts (by tests as well), then used by all views.
/// It lives in its own file, so views do not have to import `main.dart`, which imports all the views.
late AssTraRuntimeData appRuntimeData;
