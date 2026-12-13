import 'package:flutter/material.dart';
import 'account_permissions.dart';

class OnboardingOption {
  final String id;
  final String stepNumber;
  final String category;
  final String title;
  final String description;
  final String actionLabel;
  final IconData icon;
  final AppFeaturePermission? requiredPermission;

  const OnboardingOption({
    required this.id,
    required this.stepNumber,
    required this.category,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.icon,
    this.requiredPermission,
  });
}
