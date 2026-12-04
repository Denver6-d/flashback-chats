import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'phone_column.dart';

/// From this width on, the website is no longer laid out as a phone.
const double columnBreakpoint = 600;

/// From this width on, the website has its desktop layout.
const double desktopBreakpoint = 1024;

/// How the app is laid out. Only the website has more than one layout, chosen
/// by the width of the window; the Android app is always [phone].
enum AppLayout {
  /// Narrower than [columnBreakpoint], and Android at every width.
  phone,

  /// The phone layout in the middle of a wider page.
  column,

  /// From [desktopBreakpoint].
  desktop;

  /// The layout of the website in a window [width] logical pixels wide.
  static AppLayout ofWebsite(double width) => width >= desktopBreakpoint
      ? desktop
      : width >= columnBreakpoint
      ? column
      : phone;

  static AppLayout of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LayoutScope>()?.layout ??
      phone;

  bool get isWide => this != phone;
  bool get isDesktop => this == desktop;

  /// The margin at each side of content in a page [pageWidth] wide: 24 on a
  /// phone, and what keeps the content in the middle on wider pages.
  /// [desktopWidth] is the widest the content gets on a desktop page.
  double sideMargin(double pageWidth, {required double desktopWidth}) =>
      switch (this) {
        phone => 24,
        column => (pageWidth - maxAppWidth) / 2 + 24,
        desktop => math.max(24, (pageWidth - desktopWidth) / 2),
      };
}

/// Tells the widgets below which [AppLayout] to use. Without one it is the
/// phone layout.
class LayoutScope extends InheritedWidget {
  const LayoutScope({super.key, required this.layout, required super.child});

  final AppLayout layout;

  @override
  bool updateShouldNotify(LayoutScope oldWidget) => layout != oldWidget.layout;
}
