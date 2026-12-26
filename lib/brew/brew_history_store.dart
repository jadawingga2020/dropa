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
    final List<Object?> rawSamples =
        (map['samples'] as List<Object?>?) ?? const <Object?>[];
    final List<BrewChartSample> samples = <BrewChartSample>[];
    for (final Object? entry in rawSamples) {
      if (entry is List && entry.length >= 3) {
        samples.add(
          BrewChartSample(
            elapsed: Duration(milliseconds: (entry[0] as num).round()),
            weightGrams: (entry[1] as num).toDouble(),
            flowGramsPerSecond: (entry[2] as num).toDouble(),
          ),
        );
      }
    }
    return BrewHistoryRecord(
      id: map['id']! as String,
      finishedAt: DateTime.parse(map['finished_at']! as String).toLocal(),
      recipeId: map['recipe_id'] as String?,
      recipeName: (map['recipe_name'] as String?) ?? 'ชงอิสระ',
      doseGrams: (map['dose_g'] as num?)?.toDouble(),
      targetGrams: (map['target_g'] as num?)?.toDouble(),
      finalWeightGrams: ((map['final_weight_g'] as num?) ?? 0).toDouble(),
      elapsed: Duration(milliseconds: ((map['elapsed_ms'] as num?) ?? 0).round()),
      completed: (map['completed'] as bool?) ?? false,
      hadDisconnect: (map['had_disconnect'] as bool?) ?? false,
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
        if (item is Map) {
          out.add(
            BrewHistoryRecord.fromJson(<String, Object?>{
              for (final MapEntry<Object?, Object?> e in item.entries)
                if (e.key is String) e.key! as String: e.value,
            }),
          );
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
