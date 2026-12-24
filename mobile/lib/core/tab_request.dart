import 'package:flutter/widgets.dart';

/// Lets any screen ask the bottom-nav shell to switch tab (0 Home,
/// 1 Activity, 2 Analytics, 3 Me). The shell listens, switches, and clears it.
final ValueNotifier<int?> rootTabRequest = ValueNotifier<int?>(null);

/// Extra bottom space the tab pages need so their last item clears the
/// floating nav pill (pages scroll BEHIND the glass). 0 anywhere the pill
/// isn't shown (pushed screens, tablet rail).
class NavClearance extends InheritedWidget {
  final double value;
  const NavClearance({super.key, required this.value, required super.child});

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NavClearance>()?.value ?? 0;

  @override
  bool updateShouldNotify(NavClearance old) => old.value != value;
}
