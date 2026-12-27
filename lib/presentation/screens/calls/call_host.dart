import 'package:flutter/material.dart';

/// Knows whether the page on screen shows the call itself, as the chat with
/// the counselor does in its header. The island stays away there.
class CallHosts extends NavigatorObserver with ChangeNotifier {
  static final CallHosts instance = CallHosts();

  /// Sheets and dialogs are left out: the page under them still counts.
  final List<Route<dynamic>> _pages = [];
  Route<dynamic>? _host;

  bool get showsCall => _host != null && _pages.lastOrNull == _host;

  void _attach(Route<dynamic>? page) {
    if (page == _host) return;
    _host = page;
    _changed();
  }

  void _detach(Route<dynamic>? page) {
    if (page != _host) return;
    _host = null;
    _changed();
  }

  /// Pages and widgets come and go while the tree is being built, so the news
  /// waits for the end of the frame.
  void _changed() => WidgetsBinding.instance
    ..addPostFrameCallback((_) => notifyListeners())
    ..ensureVisualUpdate();

  void _add(Route<dynamic>? route) {
    if (route is! PageRoute) return;
    _pages.add(route);
    _changed();
  }

  void _remove(Route<dynamic>? route) {
    if (_pages.remove(route)) _changed();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => _add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final at = _pages.indexWhere((page) => page == oldRoute);
    if (at < 0 || newRoute is! PageRoute) {
      _remove(oldRoute);
      _add(newRoute);
      return;
    }
    _pages[at] = newRoute;
    _changed();
  }
}

/// Put around the part of a page that shows the call, for as long as it does.
class CallHost extends StatefulWidget {
  CallHost({super.key, CallHosts? hosts, required this.child}) : hosts = hosts ?? CallHosts.instance;

  final CallHosts hosts;
  final Widget child;

  @override
  State<CallHost> createState() => _CallHostState();
}

class _CallHostState extends State<CallHost> {
  Route<dynamic>? _page;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _page = ModalRoute.of(context);
    widget.hosts._attach(_page);
  }

  @override
  void dispose() {
    widget.hosts._detach(_page);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
