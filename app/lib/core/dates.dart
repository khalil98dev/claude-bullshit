import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Calendar days are represented as local midnight.
DateTime dayOf(DateTime moment) =>
    DateTime(moment.year, moment.month, moment.day);

DateTime addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// Whole days from [from] to [to], unaffected by daylight-saving changes.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

String describeDay(DateTime day, DateTime today) =>
    switch (daysBetween(today, day)) {
      -1 => 'Yesterday',
      0 => 'Today',
      1 => 'Tomorrow',
      > 1 && < 7 => DateFormat.EEEE().format(day),
      _ when day.year == today.year => DateFormat.MMMd().format(day),
      _ => DateFormat.yMMMd().format(day),
    };

String describeMoment(DateTime moment, DateTime today) =>
    '${describeDay(moment, today)}, ${DateFormat.jm().format(moment)}';

/// The current day. Updates by itself when midnight passes.
final todayProvider = NotifierProvider<TodayNotifier, DateTime>(
  TodayNotifier.new,
);

class TodayNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    final timer = Timer.periodic(const Duration(seconds: 30), (_) {
      final now = dayOf(DateTime.now());
      if (now != state) state = now;
    });
    ref.onDispose(timer.cancel);
    return dayOf(DateTime.now());
  }
}
