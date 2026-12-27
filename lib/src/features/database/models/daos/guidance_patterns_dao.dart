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

import 'package:autosteering/src/features/common/common.dart';
import 'package:autosteering/src/features/database/database.dart';
import 'package:autosteering/src/features/database/models/tables/tables.dart';
import 'package:collection/collection.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

part 'guidance_patterns_dao.drift.dart';

@DriftAccessor(tables: [GuidancePatternLineStrings, GuidancePatterns, Links])
/// A database accessor object for [GuidancePatterns] related interactions.
class GuidancePatternsDao extends DatabaseAccessor<Database>
    with _$GuidancePatternsDaoMixin {
  /// A database accessor object for [GuidancePatterns] related interactions.
  GuidancePatternsDao(super.attachedDatabase);

  /// Insert [guidancePattern] into the database.
  Future<int> insertGuidancePattern(
    GuidancePatternWithRefs guidancePattern, {
    bool updateLineStrings = false,
  }) async {
    final existingLineStrings = guidancePattern.lineStrings.entries.where(
      (l) => l.value.id > 0,
    );

    final newLineStrings = await Future.wait(
      guidancePattern.lineStrings.entries
          .where(
            (l) => l.value.id < 0,
          )
          .map(
            (relation) => attachedDatabase.lineStringsDao
                .insertLineString(relation.value)
                .then(
                  (id) {
                    return GuidancePatternLineString(
                      guidancePattern: -1,
                      lineString: id,
                      swath: relation.key,
                    );
                  },
                ),
          ),
    );

    await managers.guidancePatternLineStrings
        .filter((f) => f.guidancePattern.id.equals(guidancePattern.id))
        .delete();

    if (updateLineStrings && existingLineStrings.isNotEmpty) {
      await Future.wait(
        existingLineStrings.map(
          (lineString) => attachedDatabase.lineStringsDao.updateLineString(
            lineString.value,
            updatePoints: true,
          ),
        ),
      );

      Logger.instance.i(
        '''Updated guidance pattern line strings ${guidancePattern.id}: ${existingLineStrings.length}.''',
      );
    }

    var borderPolygonId = guidancePattern.borderPolygon;
    if (guidancePattern.borderPolygonObj case final polygon?
        when polygon.id < 0) {
      borderPolygonId = await attachedDatabase.polygonsDao.insertPolygon(
        polygon,
      );
    }

    final id = await managers.guidancePatterns.create(
      (o) => guidancePattern
          .toCompanion(true)
          .copyWith(
            id: const Value.absent(),
            borderPolygon: Value.absentIfNull(borderPolygonId),
          ),
    );

    final lineStrings = [
      existingLineStrings.map(
        (relation) => GuidancePatternLineString(
          guidancePattern: id,
          lineString: relation.value.id,
          swath: relation.key,
        ),
      ),
      newLineStrings,
    ].flattened;

    await managers.guidancePatternLineStrings.bulkCreate(
      (o) => lineStrings.map(
        (entry) => o(
          guidancePattern: id,
          lineString: entry.lineString,
          swath: entry.swath,
        ),
      ),
    );

    await managers.links.create(
      (l) => l(
        refId: id,
        tableRef: .guidancePatterns,
        name: Value.absentIfNull(guidancePattern.name),
        linkValue: Value(guidancePattern.link?.linkValue ?? const Uuid().v4()),
      ),
      onConflict: DoNothing(),
    );

    Logger.instance.i(
      '''Inserted guidance pattern $id: ${guidancePattern.name}, ${guidancePattern.type}.''',
    );

    return id;
  }

  /// Update [guidancePattern] in the database.
  Future<void> updateGuidancePattern(
    GuidancePatternWithRefs guidancePattern, {
    bool updateLineStrings = false,
  }) async {
    final existingLineStrings = guidancePattern.lineStrings.entries.where(
      (l) => l.value.id > 0,
    );

    final newLineStrings = await Future.wait(
      guidancePattern.lineStrings.entries
          .where(
            (l) => l.value.id < 0,
          )
          .map(
            (relation) => attachedDatabase.lineStringsDao
                .insertLineString(relation.value)
                .then(
                  (id) {
                    return GuidancePatternLineString(
                      guidancePattern: -1,
                      lineString: id,
                      swath: relation.key,
                    );
                  },
                ),
          ),
    );

    await managers.guidancePatternLineStrings
        .filter((f) => f.guidancePattern.id.equals(guidancePattern.id))
        .delete();

    final lineStrings = [
      existingLineStrings.map(
        (relation) => GuidancePatternLineString(
          guidancePattern: -1,
          lineString: relation.value.id,
          swath: relation.key,
        ),
      ),
      newLineStrings,
    ].flattened;

    await managers.guidancePatternLineStrings.bulkCreate(
      (o) => lineStrings.map(
        (entry) => o(
          guidancePattern: guidancePattern.id,
          lineString: entry.lineString,
          swath: entry.swath,
        ),
      ),
    );

    if (updateLineStrings && existingLineStrings.isNotEmpty) {
      await Future.wait(
        existingLineStrings.map(
          (lineString) => attachedDatabase.lineStringsDao.updateLineString(
            lineString.value,
            updatePoints: true,
          ),
        ),
      );

      Logger.instance.i(
        '''Updated guidance pattern line strings ${guidancePattern.id}: ${existingLineStrings.length}.''',
      );
    }

    var borderPolygonId = guidancePattern.borderPolygon;
    if (guidancePattern.borderPolygonObj case final polygon?
        when polygon.id < 0) {
      borderPolygonId = await attachedDatabase.polygonsDao.insertPolygon(
        polygon,
      );
    }

    await managers.guidancePatterns.replace(
      guidancePattern
          .toCompanion(true)
          .copyWith(
            id: const Value.absent(),
            borderPolygon: Value.absentIfNull(borderPolygonId),
            lastUpdatedAt: Value(DateTime.now()),
          ),
    );
    Logger.instance.i(
      '''Updated guidance pattern ${guidancePattern.id}: ${guidancePattern.name}, ${guidancePattern.type}.''',
    );
  }

  /// Get the object with [id] from the database. Child objects/refs will also
  /// be loaded.
  Future<GuidancePatternWithRefs> getGuidancePattern(int id) async {
    final guidancePattern = await managers.guidancePatterns
        .filter((p) => p.id.equals(id))
        .getSingle();

    PolygonWithRefs? borderPolygonObj;
    if (guidancePattern.borderPolygon != null) {
      borderPolygonObj = await attachedDatabase.polygonsDao.getPolygon(
        guidancePattern.borderPolygon!,
      );
    }

    final lineStrings = Map.fromEntries(
      await Future.wait(
        await managers.guidancePatternLineStrings
            .filter((g) => g.guidancePattern.id.equals(id))
            .orderBy((o) => o.swath.asc())
            .get()
            .then(
              (relations) async => relations.map(
                (relation) async => MapEntry(
                  relation.swath,
                  await attachedDatabase.lineStringsDao.getLineString(
                    relation.lineString,
                  ),
                ),
              ),
            ),
      ),
    );

    final link = await managers.links
        .filter(
          (l) => l.tableRef.equals(.guidancePatterns) & l.refId.equals(id),
        )
        .getSingleOrNull();

    return GuidancePatternWithRefs(
      guidancePattern: guidancePattern,
      borderPolygonObj: borderPolygonObj,
      lineStrings: lineStrings,
      link: link,
    );
  }

  /// Get objects from the database. [limit], [offset] and [orderBy] can be
  /// set to alter the query.
  Future<List<GuidancePatternWithRefs>> list({
    int limit = 10,
    int? offset,
    ComposableOrdering Function($$GuidancePatternsTableOrderingComposer)?
    orderBy,
  }) async => Future.wait(
    await managers.guidancePatterns
        .orderBy(
          orderBy ??
              (g) => g.lastUpdatedAt.desc(nulls: .first) & g.createdAt.desc(),
        )
        .limit(limit, offset: offset)
        .map((row) => getGuidancePattern(row.id))
        .get(),
  );
}
