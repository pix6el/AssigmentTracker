import 'package:flutter/material.dart';

class SubjectTag {
  final int? id;
  final String name;
  final int colorValue;

  const SubjectTag({
    this.id,
    required this.name,
    required this.colorValue,
  });

  Color get color => Color(colorValue);

  SubjectTag copyWith({
    int? id,
    String? name,
    int? colorValue,
  }) {
    return SubjectTag(
      id: id ?? this.id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'color_value': colorValue,
    };
  }

  factory SubjectTag.fromMap(Map<String, Object?> map) {
    return SubjectTag(
      id: map['id'] as int?,
      name: map['name'] as String,
      colorValue: map['color_value'] as int,
    );
  }
}

const List<int> kTagColorPalette = [
  0xFF3F51B5, // Indigo
  0xFF00897B, // Teal
  0xFFE53935, // Red
  0xFFFB8C00, // Orange
  0xFF8E24AA, // Purple
  0xFF1E88E5, // Blue
  0xFF43A047, // Green
  0xFFD81B60, // Pink
  0xFF00ACC1, // Cyan
  0xFF6D4C41, // Brown
  0xFF546E7A, // Blue Grey
  0xFFF4511E, // Deep Orange
];
