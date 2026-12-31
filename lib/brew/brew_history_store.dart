import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui_v3/brew_v3_chart.dart';

/// Saved summary and graph samples of one completed/stopped real brew.
@immutable
class BrewHistoryRecord {
  const BrewHistoryRecord({
    required this.id,
    required this.finishedAt,
    required this.recipeName,
    required this.doseGrams,
    required this.targetGrams,
    required this.finalWeightGrams,
    required this.elapsed,
    required this.completed,
    required this.hadDisconnect,
    required this.samples,
    this.recipeId,
  });

  final String id;
  final DateTime finishedAt;
  final String? recipeId;
  final String recipeName;
  final double? doseGrams;
  final double? targetGrams;
  final double finalWeightGrams;
  final Duration elapsed;
  final bool completed;
  final bool hadDisconnect;
  final List<BrewChartSample> samples;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'finished_at': finishedAt.toUtc().toIso8601String(),
    'recipe_id': recipeId,
    'recipe_name': recipeName,
    'dose_g': doseGrams,
    'target_g': targetGrams,
    'final_weight_g': finalWeightGrams,
    'elapsed_ms': elapsed.inMilliseconds,
    'completed': completed,
    'had_disconnect': hadDisconnect,
    'samples': <List<double>>[
      for (final BrewChartSample s in samples)
        <double>[
          s.elapsed.inMilliseconds.toDouble(),
          s.weightGrams,
          s.flowGramsPerSecond,
        ],
    ],
  };

  factory BrewHistoryRecord.fromJson(Map<String, Object?> map) {
    const int maxSamplesPerRecord = 5000;
    final List<Object?> rawSamples =
        (map['samples'] as List<Object?>?) ?? const <Object?>[];
    final List<BrewChartSample> samples = <BrewChartSample>[];
    for (final Object? entry in rawSamples) {
      if (samples.length >= maxSamplesPerRecord) break;
      if (entry is List && entry.length >= 3) {
        final Object? e0 = entry[0];
        final Object? e1 = entry[1];
        final Object? e2 = entry[2];
        if (e0 is num && e1 is num && e2 is num &&
            e0.isFinite && e1.isFinite && e2.isFinite) {
          samples.add(
            BrewChartSample(
              elapsed: Duration(milliseconds: e0.round().clamp(0, 86400000)),
              weightGrams: e1.toDouble().clamp(-5000.0, 10000.0),
              flowGramsPerSecond: e2.toDouble().clamp(-500.0, 500.0),
            ),
          );
        }
      }
    }
    final Object? rawId = map['id'];
    final String id = (rawId is String && rawId.isNotEmpty)
        ? rawId
        : 'brew_${DateTime.now().microsecondsSinceEpoch}';
    final DateTime parsedTime =
        (map['finished_at'] is String
            ? DateTime.tryParse(map['finished_at']! as String)
            : null) ??
        DateTime.now();
    final num? rawDose = map['dose_g'] is num && (map['dose_g']! as num).isFinite
        ? map['dose_g']! as num
        : null;
    final num? rawTarget =
        map['target_g'] is num && (map['target_g']! as num).isFinite
        ? map['target_g']! as num
        : null;
    final num rawFinal =
        map['final_weight_g'] is num &&
            (map['final_weight_g']! as num).isFinite
        ? map['final_weight_g']! as num
        : 0;
    final num rawElapsed =
        map['elapsed_ms'] is num && (map['elapsed_ms']! as num).isFinite
        ? map['elapsed_ms']! as num
        : 0;
    return BrewHistoryRecord(
      id: id,
      finishedAt: parsedTime.toLocal(),
      recipeId: map['recipe_id'] is String ? map['recipe_id']! as String : null,
      recipeName: (map['recipe_name'] is String && (map['recipe_name']! as String).isNotEmpty)
          ? map['recipe_name']! as String
          : 'ชงอิสระ',
      doseGrams: rawDose?.toDouble().clamp(0.0, 500.0),
      targetGrams: rawTarget?.toDouble().clamp(0.0, 5000.0),
      finalWeightGrams: rawFinal.toDouble().clamp(-5000.0, 10000.0),
      elapsed: Duration(milliseconds: rawElapsed.round().clamp(0, 86400000)),
      completed: map['completed'] == true,
      hadDisconnect: map['had_disconnect'] == true,
      samples: List<BrewChartSample>.unmodifiable(samples),
    );
  }
}

/// Persistence boundary for completed real-scale brew records.
abstract class BrewHistoryStore {
  Future<List<BrewHistoryRecord>> loadRecords();
  Future<void> saveRecord(BrewHistoryRecord record);
}

/// SharedPreferences-backed brew history store (keeps the latest 50 brews).
class SharedPreferencesBrewHistoryStore implements BrewHistoryStore {
  const SharedPreferencesBrewHistoryStore();

  static const String storageKey = 'dropa_real_brew_history_v1';
  static const int maxRecords = 50;

  @override
  Future<List<BrewHistoryRecord>> loadRecords() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) {
        return <BrewHistoryRecord>[];
      }
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return <BrewHistoryRecord>[];
      }
      final List<BrewHistoryRecord> out = <BrewHistoryRecord>[];
      for (final Object? item in decoded) {
        if (out.length >= maxRecords) break;
        if (item is Map) {
          try {
            out.add(
              BrewHistoryRecord.fromJson(<String, Object?>{
                for (final MapEntry<Object?, Object?> e in item.entries)
                  if (e.key is String) e.key! as String: e.value,
              }),
            );
          } catch (_) {
            // Skip malformed single record without losing the rest of history.
          }
        }
      }
      return out;
    } catch (_) {
      return <BrewHistoryRecord>[];
    }
  }

  @override
  Future<void> saveRecord(BrewHistoryRecord record) async {
    final List<BrewHistoryRecord> existing = await loadRecords();
    final List<BrewHistoryRecord> updated = <BrewHistoryRecord>[
      record,
      ...existing.where((BrewHistoryRecord r) => r.id != record.id),
    ];
    final List<BrewHistoryRecord> capped = updated.length > maxRecords
        ? updated.sublist(0, maxRecords)
        : updated;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      storageKey,
      jsonEncode(<Map<String, Object?>>[
        for (final BrewHistoryRecord r in capped) r.toJson(),
      ]),
    );
  }
}
