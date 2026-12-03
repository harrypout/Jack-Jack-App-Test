import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Shared by alert recording, cooldowns and history retention.
final alertClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
