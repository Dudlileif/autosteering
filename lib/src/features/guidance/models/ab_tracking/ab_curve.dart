// Copyright (C) 2024 Gaute Hagen
//
// This file is part of Autosteering.
//
// Autosteering is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// Autosteering is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with Autosteering.  If not, see <https://www.gnu.org/licenses/>.

part of 'ab_tracking.dart';

/// A class for creating and tracking parallel curved lines from point A to
/// point B.
class ABCurve extends ABTracking {
  /// A class for creating and tracking parallel curved lines from point A
  /// [start] to point B [end].
  ///
  /// The parallel lines are spaced by [width].
  ABCurve({
    required super.baseLine,
    required super.width,
    super.boundary,
    super.boundaryString,
    super.turningRadius,
    super.turnOffsetMinSkips,
    super.limitMode,
    super.snapToClosestLine,
    super.calculateLinesOnCreation,
    super.baseLineSidewaysOffset,
    super.correctedBaseLine,
    super.name,
    super.link,
    super.id,
  }) : assert(
         baseLine.length >= 2,
         'Base curve has to have at least two points',
       ),
       super(type: ABTrackingType.abCurve);

  /// Creates an ABCurve
  ABCurve.preCalculated({
    required super.baseLine,
    required super.width,
    super.boundary,
    super.turningRadius,
    super.turnOffsetMinSkips,
    super.limitMode,
    super.snapToClosestLine,
    Map<int, List<WayPoint>>? lines,
    Iterable<int>? finishedOffsets,
    Iterable<int>? offsetsInsideBoundary,
    super.calculateLinesOnCreation = false,
    super.baseLineSidewaysOffset,
    super.correctedBaseLine,
    super.name,
    super.link,
  }) : super(type: ABTrackingType.abCurve) {
    this.lines.addAll(lines ?? {});
    this.finishedOffsets.addAll(finishedOffsets ?? []);
    if (boundary != null && offsetsInsideBoundary != null) {
      this.offsetsInsideBoundary = SplayTreeSet.from(offsetsInsideBoundary);
    }
  }

  /// Creates an [ABCurve] from the [json] object.
  factory ABCurve.fromJson(Map<String, dynamic> json) {
    final baseLine = List<Map<String, dynamic>>.from(
      json['base_line'] as List,
    ).map(WayPoint.fromJson).toList();

    final correctedBaseLine = json['corrected_base_line'] != null
        ? List<Map<String, dynamic>>.from(
            json['corrected_base_line'] as List,
          ).map(WayPoint.fromJson).toList()
        : null;

    final boundary = json['boundary'] != null
        ? Polygon.parse(json['boundary'] as String)
        : null;

    Map<int, List<WayPoint>> getLinesFromMap(Map<String, dynamic> map) {
      final offsets = List<int>.from(map['offsets'] as List);
      final rawPaths = List<List<dynamic>>.from(map['paths'] as List);
      final paths = rawPaths
          .map(
            (path) => path
                .map(
                  (e) => WayPoint.fromJson(
                    Map<String, dynamic>.from(e as Map),
                  ),
                )
                .toList(),
          )
          .toList();
      return Map.fromIterables(offsets, paths);
    }

    final lines = json['lines'] != null
        ? getLinesFromMap(Map<String, dynamic>.from(json['lines'] as Map))
        : null;

    final finishedOffsets = json['finished_offsets'] != null
        ? Set<int>.from(json['finished_offsets'] as Iterable)
        : null;

    final offsetsInsideBoundary = json['offsets_inside_boundary'] != null
        ? Set<int>.from(json['offsets_inside_boundary'] as Iterable)
        : null;

    return ABCurve.preCalculated(
      baseLine: baseLine,
      boundary: boundary,
      width: json['width'] as double,
      turningRadius: json['turning_radius'] as double? ?? 10,
      turnOffsetMinSkips: json['turn_offset_skips'] as int? ?? 1,
      lines: lines,
      finishedOffsets: finishedOffsets,
      offsetsInsideBoundary: offsetsInsideBoundary,
      calculateLinesOnCreation: json['calculate_lines'] as bool,
      correctedBaseLine: correctedBaseLine,
      baseLineSidewaysOffset: json['base_line_sideways_offset'] as double?,
      name: json['name'] as String?,
      link: Link(
        tableRef: .guidancePatterns,
        refId: -1,
        linkValue: json['uuid'] as String? ?? const Uuid().v4(),
        name: json['name'] as String?,
      ),
    );
  }
}
