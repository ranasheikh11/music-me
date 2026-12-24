enum ScreenSize { compact, medium, expanded }

ScreenSize screenSizeOf(double width) {
  if (width < 700) return ScreenSize.compact;
  if (width < 1100) return ScreenSize.medium;
  return ScreenSize.expanded;
}
