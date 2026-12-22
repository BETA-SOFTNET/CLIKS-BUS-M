import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Global dark-mode toggle synced with backend `/settings` (`darkMode`).
final appDarkModeProvider = StateProvider<bool>((ref) => false);
