import 'dart:io';

/// Janela redimensionável (window_manager); no iPhone não há.
bool get isDesktop => Platform.isMacOS || Platform.isWindows || Platform.isLinux;
