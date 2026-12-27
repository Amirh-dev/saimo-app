import 'package:flutter/material.dart';
import 'package:simo_learn/features/calls/call_store.dart';

import 'call_host.dart';
import 'call_island.dart';
import 'call_screen.dart';

/// Puts the voice call over the whole app: full screen, or as an island under
/// the status bar, except where the page shows the call itself. Mounted once, through `MaterialApp.builder`.
class CallLayer extends StatelessWidget {
  CallLayer({super.key, required this.store, CallHosts? hosts, required this.child})
      : hosts = hosts ?? CallHosts.instance;

  final CallStore store;
  final CallHosts hosts;
  final Widget child;

  /// Between the status bar and the island.
  static const double _gap = 10;
  static const _duration = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([store, hosts]),
      child: child,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final island = store.showsIsland && !hosts.showsCall;
        // The app's own headers move down, so the island covers none of them.
        final room = EdgeInsets.only(top: island ? CallIsland.height + _gap : 0);
        return Stack(
          children: [
            MediaQuery(
              data: media.copyWith(
                padding: media.padding + room,
                viewPadding: media.viewPadding + room,
              ),
              child: child!,
            ),
            Positioned(
              top: media.viewPadding.top + _gap,
              left: 16,
              right: 16,
              child: _Switcher(
                from: const Offset(0, -0.4),
                child: !island
                    ? const SizedBox.shrink(key: ValueKey('no-island'))
                    : Center(
                        key: const ValueKey('island'),
                        heightFactor: 1,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: CallIsland(store: store),
                        ),
                      ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !store.expanded,
                child: _Switcher(
                  from: const Offset(0, 0.06),
                  child: store.expanded
                      ? CallScreen(store: store)
                      : const SizedBox.shrink(key: ValueKey('no-screen')),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Switcher extends StatelessWidget {
  const _Switcher({required this.from, required this.child});

  final Offset from;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: CallLayer._duration,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(begin: from, end: Offset.zero).animate(animation),
            child: child,
          ),
        ),
        child: child,
      );
}
