import 'package:flutter/material.dart';

IconData taskMetadataIcon(int codePoint) {
  const icons = {
    0xe8b8: Icons.folder_outlined,
    0xe88a: Icons.label_outline,
    0xe8f9: Icons.work_outline,
    0xe7fd: Icons.person_outline,
    0xe80c: Icons.school_outlined,
    0xe3f3: Icons.health_and_safety_outlined,
    0xe59c: Icons.shopping_bag_outlined,
    0xe8b5: Icons.star_outline,
  };
  return icons[codePoint] ?? Icons.folder_outlined;
}
