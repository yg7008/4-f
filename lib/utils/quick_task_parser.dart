class ParsedQuickTask {
  final String title;
  final DateTime? dueDate;
  final String? datePreview;

  const ParsedQuickTask({
    required this.title,
    this.dueDate,
    this.datePreview,
  });
}

/// Parses lightweight Chinese date/time phrases from quick-add input.
/// Examples:
/// - "明天 18:00 软著申请" -> title: "软著申请", dueDate: tomorrow 18:00
/// - "今天 9:30 开会" -> title: "开会", dueDate: today 09:30
/// - "12月21日 09:00 发版" -> title: "发版", dueDate: Dec 21 09:00
/// - "后天 整理周报" -> title: "整理周报", dueDate: +2 days 18:00
class QuickTaskParser {
  static final RegExp _relativeDateRegex = RegExp(
    r'(今天|明天|后天|下周)(?:\s*(\d{1,2})[:：](\d{2}))?',
  );
  static final RegExp _monthDayRegex = RegExp(
    r'(\d{1,2})月(\d{1,2})[日号](?:\s*(\d{1,2})[:：](\d{2}))?',
  );

  static ParsedQuickTask parse(String raw, {DateTime? now}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return const ParsedQuickTask(title: '');
    }

    final reference = now ?? DateTime.now();
    DateTime? dueDate;
    String? preview;
    String cleaned = trimmed;

    final relMatch = _relativeDateRegex.firstMatch(trimmed);
    if (relMatch != null) {
      final keyword = relMatch.group(1)!;
      final hourStr = relMatch.group(2);
      final minStr = relMatch.group(3);

      int dayOffset = 0;
      switch (keyword) {
        case '今天':
          dayOffset = 0;
          break;
        case '明天':
          dayOffset = 1;
          break;
        case '后天':
          dayOffset = 2;
          break;
        case '下周':
          dayOffset = 7;
          break;
      }

      final baseDay = DateTime(
        reference.year,
        reference.month,
        reference.day,
      ).add(Duration(days: dayOffset));

      int hour = 18;
      int minute = 0;
      bool hasExplicitTime = false;
      if (hourStr != null && minStr != null) {
        final parsedHour = int.tryParse(hourStr);
        final parsedMin = int.tryParse(minStr);
        if (parsedHour != null &&
            parsedMin != null &&
            parsedHour >= 0 &&
            parsedHour <= 23 &&
            parsedMin >= 0 &&
            parsedMin <= 59) {
          hour = parsedHour;
          minute = parsedMin;
          hasExplicitTime = true;
        }
      } else if (dayOffset == 0 && reference.hour >= 18) {
        hour = (reference.hour + 1).clamp(0, 23);
        minute = 0;
      }

      dueDate = DateTime(
        baseDay.year,
        baseDay.month,
        baseDay.day,
        hour,
        minute,
      );
      final hh = hour.toString().padLeft(2, '0');
      final mm = minute.toString().padLeft(2, '0');
      preview = hasExplicitTime ? '$keyword $hh:$mm' : keyword;
      cleaned = trimmed.replaceRange(relMatch.start, relMatch.end, ' ').trim();
    } else {
      final mdMatch = _monthDayRegex.firstMatch(trimmed);
      if (mdMatch != null) {
        final month = int.tryParse(mdMatch.group(1) ?? '');
        final day = int.tryParse(mdMatch.group(2) ?? '');
        final hourStr = mdMatch.group(3);
        final minStr = mdMatch.group(4);

        if (month != null &&
            day != null &&
            month >= 1 &&
            month <= 12 &&
            day >= 1 &&
            day <= 31) {
          int year = reference.year;
          var candidate = DateTime(year, month, day);
          if (candidate.month == month && candidate.day == day) {
            final today = DateTime(
              reference.year,
              reference.month,
              reference.day,
            );
            if (candidate.isBefore(today)) {
              year += 1;
            }
            int hour = 18;
            int minute = 0;
            bool hasExplicitTime = false;
            if (hourStr != null && minStr != null) {
              final parsedHour = int.tryParse(hourStr);
              final parsedMin = int.tryParse(minStr);
              if (parsedHour != null &&
                  parsedMin != null &&
                  parsedHour >= 0 &&
                  parsedHour <= 23 &&
                  parsedMin >= 0 &&
                  parsedMin <= 59) {
                hour = parsedHour;
                minute = parsedMin;
                hasExplicitTime = true;
              }
            }
            dueDate = DateTime(year, month, day, hour, minute);
            final hh = hour.toString().padLeft(2, '0');
            final mm = minute.toString().padLeft(2, '0');
            preview = hasExplicitTime
                ? '$month月$day日 $hh:$mm'
                : '$month月$day日';
            cleaned =
                trimmed.replaceRange(mdMatch.start, mdMatch.end, ' ').trim();
          }
        }
      }
    }

    cleaned = cleaned.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
    if (cleaned.isEmpty) {
      cleaned = trimmed;
    }

    return ParsedQuickTask(
      title: cleaned,
      dueDate: dueDate,
      datePreview: preview,
    );
  }
}
