import 'package:budgetwise/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// App entry point: Riverpod scope hosting [BudgetWiseApp].
void main() {
  runApp(const ProviderScope(child: BudgetWiseApp()));
}
