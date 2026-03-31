import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/fair.dart';

class ParticipationService {
  static const String historyKey = 'participation_history';
  static const String totalPointsKey = 'total_points';

  static Future<void> addParticipation(Fair fair) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getStringList(historyKey) ?? [];

    final record = {
      'fairName': fair.name,
      'venue': fair.venue,
      'points': fair.points,
      'time': DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now()),
    };

    existing.add(jsonEncode(record));
    await prefs.setStringList(historyKey, existing);

    final totalPoints = prefs.getInt(totalPointsKey) ?? 0;
    await prefs.setInt(totalPointsKey, totalPoints + fair.points);
  }

  static Future<List<Map<String, dynamic>>> getHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getStringList(historyKey) ?? [];

    return existing
        .map((e) => jsonDecode(e) as Map<String, dynamic>)
        .toList()
        .reversed
        .toList();
  }

  static Future<int> getTotalPoints() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(totalPointsKey) ?? 0;
  }
}