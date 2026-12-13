/// Calendar days as plain integers (days since 1970-01-01 in local time).
int dayNumber(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

int todayNumber() => dayNumber(DateTime.now());
