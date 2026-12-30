import 'package:flutter/material.dart';

import 'task.dart';

extension PriorityStyle on TaskPriority {
  Color color(ColorScheme colors) => switch (this) {
    TaskPriority.high => colors.error,
    TaskPriority.medium => colors.tertiary,
    TaskPriority.low => colors.outline,
  };
}
