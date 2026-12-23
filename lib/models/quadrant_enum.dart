import 'dart:ui';

import 'package:hive/hive.dart';

part 'quadrant_enum.g.dart'; // Generated file by Hive

@HiveType(typeId: 1) // Unique typeId different from Task model (which uses 0)
enum Quadrant {
  @HiveField(0)
  urgentImportant,

  @HiveField(1)
  notUrgentImportant,

  @HiveField(2)
  urgentNotImportant,

  @HiveField(3)
  notUrgentNotImportant,
}

extension QuadrantExtension on Quadrant {
  /// Human-readable title for UI
  String get title {
    switch (this) {
      case Quadrant.urgentImportant:
        return '重要且紧急';
      case Quadrant.notUrgentImportant:
        return '重要不紧急';
      case Quadrant.urgentNotImportant:
        return '紧急不重要';
      case Quadrant.notUrgentNotImportant:
        return '不重要不紧急';
    }
  }

  String get shortTag {
    switch (this) {
      case Quadrant.urgentImportant:
        return 'Q1';
      case Quadrant.notUrgentImportant:
        return 'Q2';
      case Quadrant.urgentNotImportant:
        return 'Q3';
      case Quadrant.notUrgentNotImportant:
        return 'Q4';
    }
  }

  String get actionHint {
    switch (this) {
      case Quadrant.urgentImportant:
        return '立即处理';
      case Quadrant.notUrgentImportant:
        return '计划安排';
      case Quadrant.urgentNotImportant:
        return '委托/速办';
      case Quadrant.notUrgentNotImportant:
        return '暂缓/舍弃';
    }
  }

  /// Short string representation, e.g., "urgentImportant"
  String get key {
    return this.toString().split('.').last;
  }

  /// Returns a color associated with each quadrant
  Color get color {
    switch (this) {
      case Quadrant.urgentImportant:
        return const Color(0xFFFF4757); // Red
      case Quadrant.notUrgentImportant:
        return const Color(0xFF2ED573); // Green
      case Quadrant.urgentNotImportant:
        return const Color(0xFFFFA726); // Orange
      case Quadrant.notUrgentNotImportant:
        return const Color(0xFF747D8C); // Gray
    }
  }

  /// Get Quadrant from its string representation
  static Quadrant fromKey(String key) {
    return Quadrant.values.firstWhere(
          (q) => q.key == key,
      orElse: () => Quadrant.urgentImportant,
    );
  }
}