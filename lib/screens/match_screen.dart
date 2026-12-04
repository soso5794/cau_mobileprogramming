import 'package:flutter/material.dart';
import 'sport_select_screen.dart';

/// Legacy sport-specific URLs keep working with the new discovery UI.
class MatchScreen extends StatelessWidget {
  const MatchScreen({super.key, required this.sport});
  final String sport;
  @override
  Widget build(BuildContext context) => SportSelectScreen(initialSport: sport);
}
