// Copyright (C) 2026 Gaute Hagen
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

import 'package:autosteering/src/features/database/database.dart';
import 'package:autosteering/src/features/database/models/tables/tables.dart';
import 'package:drift/drift.dart';

/// A connection table for binding [LineStrings] to [GuidancePatterns].
class GuidancePatternLineStrings extends Table {
  /// Reference to a [GuidancePattern].
  @ReferenceName('guidancePatternLineStringsPattern')
  late final Column<int> guidancePattern = integer().references(
    GuidancePatterns,
    #id,
  )();

  /// Reference to a [LineString].
  @ReferenceName('guidancePatternLineString')
  late final Column<int> lineString = integer().references(
    LineStrings,
    #id,
  )();

  /// Which swath number the line string is.
  late final Column<int> swath = integer()();

  @override
  Set<Column<Object>>? get primaryKey => {guidancePattern, lineString};

  @override
  List<Set<Column<Object>>>? get uniqueKeys => [
    {guidancePattern, lineString, swath},
  ];

  @override
  bool get withoutRowId => true;
}

/// A [GuidancePatternLineStrings] extended with all children/refs loaded.
class GuidancePatternLineStringWithRefs extends GuidancePatternLineString {
  /// A [GuidancePatternLineString] extended with all children/refs loaded.
  factory GuidancePatternLineStringWithRefs({
    required GuidancePatternLineString guidancePatternLineString,
    required LineString lineString,
  }) => GuidancePatternLineStringWithRefs._(
    guidancePattern: guidancePatternLineString.guidancePattern,
    lineString: guidancePatternLineString.guidancePattern,
    swath: guidancePatternLineString.swath,
    lineStringObj: lineString,
  );

  GuidancePatternLineStringWithRefs._({
    required super.guidancePattern,
    required super.lineString,
    required super.swath,
    required this.lineStringObj,
  });

  /// The loaded line string object for this.
  final LineString lineStringObj;
}
