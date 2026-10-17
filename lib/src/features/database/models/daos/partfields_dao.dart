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
import 'package:autosteering/src/features/database/models/models.dart';
import 'package:autosteering/src/features/database/models/tables/tables.dart';
import 'package:collection/collection.dart';
import 'package:drift/drift.dart';
import 'package:rxdart/rxdart.dart';
import 'package:uuid/uuid.dart';

part 'partfields_dao.drift.dart';

/// A database accessor object for [Partfields] related interactions.
@DriftAccessor(
  tables: [
    Links,
    PartfieldGuidanceGroups,
    PartfieldLineStrings,
    PartfieldPoints,
    PartfieldPolygons,
    Partfields,
    Points,
  ],
)
class PartfieldsDao extends DatabaseAccessor<Database>
    with _$PartfieldsDaoMixin {
  /// A database accessor object for [Partfields] related interactions.
  PartfieldsDao(super.attachedDatabase);

  /// Insert [partfield] into the database.
  Future<int> insertPartfield(PartfieldWithRefs partfield) async {
    final createdPartfield = await managers.partfields.create(
      (_) => partfield.toCompanion(true).copyWith(id: const Value.absent()),
    );

    for (final guidanceGroup in partfield.guidanceGroups) {
      if (guidanceGroup.id < 0) {
        final createdGuidanceGroup = await attachedDatabase.guidanceGroupsDao
            .insertGuidanceGroup(
              guidanceGroup,
            );
        await managers.partfieldGuidanceGroups.create(
          (o) => o(
            partfield: createdPartfield,
            guidanceGroup: createdGuidanceGroup,
          ),
        );
      } else {
        await managers.partfieldGuidanceGroups.create(
          (o) => o(
            partfield: createdPartfield,
            guidanceGroup: guidanceGroup.id,
          ),
        );
      }
    }

    for (final polygon in partfield.polygons) {
      if (polygon.id < 0) {
        final createdPolygon = await attachedDatabase.polygonsDao.insertPolygon(
          polygon,
        );
        await managers.partfieldPolygons.create(
          (o) => o(
            partfield: createdPartfield,
            polygon: createdPolygon,
          ),
        );
      } else {
        await managers.partfieldPolygons.create(
          (o) => o(
            partfield: createdPartfield,
            polygon: polygon.id,
          ),
        );
      }
    }

    for (final lineString in partfield.lineStrings) {
      if (lineString.id < 0) {
        final createdLineString = await attachedDatabase.lineStringsDao
            .insertLineString(
              lineString,
            );
        await managers.partfieldLineStrings.create(
          (o) => o(
            partfield: createdPartfield,
            lineString: createdLineString,
          ),
        );
      } else {
        await managers.partfieldLineStrings.create(
          (o) => o(
            partfield: createdPartfield,
            lineString: lineString.id,
          ),
        );
      }
    }
    // Points
    {
      final existingIds = partfield.points
          .map((p) => p.id)
          .where((id) => id > 0);

      final newPoints = partfield.points.where((l) => l.id < 0).toList();
      final newIds = switch (newPoints) {
        [_, ...] => await attachedDatabase.pointsDao.insertPoints(
          newPoints,
        ),
        _ => <int>[],
      };
      final pointIds = [
        existingIds,
        newIds,
      ].flattenedToList;
      await managers.partfieldPoints.bulkCreate(
        (o) => pointIds.map(
          (id) => o(partfield: partfield.id, point: id),
        ),
      );
    }

    await managers.links.create(
      (l) => l(
        refId: createdPartfield,
        tableRef: .partfields,
        name: Value.absentIfNull(partfield.name),
        linkValue: Value(partfield.link?.linkValue ?? const Uuid().v4()),
      ),
      onConflict: DoNothing(),
    );

    Logger.instance.i(
      'Inserted partfield $createdPartfield: ${partfield.name}.',
    );

    return createdPartfield;
  }

  /// Update [partfield] in the database. Optionally the polygons, line strings
  /// and points geometries can also be updated with [updateGeometry].
  Future<void> updatePartfield(
    Partfield partfield, {
    bool updateGeometry = false,
  }) async {
    await managers.partfields.replace(
      partfield
          .toCompanion(true)
          .copyWith(lastUpdatedAt: Value(DateTime.now())),
    );
    if (partfield case PartfieldWithRefs()) {
      // GuidanceGroups
      {
        final existingIds = partfield.guidanceGroups
            .map((p) => p.id)
            .where((id) => id > 0);

        final newGuidanceGroups = partfield.guidanceGroups
            .where((l) => l.id < 0)
            .toList();
        final newIds = await Future.wait(
          newGuidanceGroups.map(
            (guidanceGroup) => attachedDatabase.guidanceGroupsDao
                .insertGuidanceGroup(guidanceGroup),
          ),
        );
        final ids = [
          existingIds,
          newIds,
        ].flattenedToList;

        await managers.partfieldGuidanceGroups
            .filter(
              (f) =>
                  f.partfield.id.equals(partfield.id) &
                  f.guidanceGroup.id.not.isIn(ids),
            )
            .delete();

        await managers.partfieldGuidanceGroups.bulkCreate(
          (o) => ids.map(
            (id) => o(partfield: partfield.id, guidanceGroup: id),
          ),
          onConflict: DoNothing(),
        );
      }
      // Polygons
      {
        final existingIds = partfield.polygons
            .map((p) => p.id)
            .where((id) => id > 0);

        final newPolygons = partfield.polygons.where((l) => l.id < 0).toList();
        final newIds = await Future.wait(
          newPolygons.map(
            (polygon) => attachedDatabase.polygonsDao.insertPolygon(polygon),
          ),
        );
        final ids = [
          existingIds,
          newIds,
        ].flattenedToList;

        await managers.partfieldPolygons
            .filter(
              (f) =>
                  f.partfield.id.equals(partfield.id) &
                  f.polygon.id.not.isIn(ids),
            )
            .delete();

        await managers.partfieldPoints.bulkCreate(
          (o) => ids.map(
            (id) => o(partfield: partfield.id, point: id),
          ),
          onConflict: DoNothing(),
        );

        if (updateGeometry && existingIds.isNotEmpty) {
          final existingPolygons = partfield.polygons
              .where((l) => l.id > 0)
              .toList();

          await Future.wait(
            existingPolygons.map(
              (polygon) => attachedDatabase.polygonsDao.updatePolygon(
                polygon,
                updateLineStrings: true,
              ),
            ),
          );

          Logger.instance.i(
            '''Updated partfield polygons: ${partfield.id}: ${existingPolygons.length}.''',
          );
        }
      }

      // LineStrings
      {
        final existingIds = partfield.lineStrings
            .map((p) => p.id)
            .where((id) => id > 0);

        final newLineStrings = partfield.lineStrings
            .where((l) => l.id < 0)
            .toList();
        final newIds = await Future.wait(
          newLineStrings.map(
            (lineString) =>
                attachedDatabase.lineStringsDao.insertLineString(lineString),
          ),
        );
        final ids = [
          existingIds,
          newIds,
        ].flattenedToList;

        await managers.partfieldLineStrings
            .filter(
              (f) =>
                  f.partfield.id.equals(partfield.id) &
                  f.lineString.id.not.isIn(ids),
            )
            .delete();

        await managers.partfieldLineStrings.bulkCreate(
          (o) => ids.map(
            (id) => o(partfield: partfield.id, lineString: id),
          ),
          onConflict: DoNothing(),
        );

        if (updateGeometry && existingIds.isNotEmpty) {
          final existingLineStrings = partfield.lineStrings
              .where((l) => l.id > 0)
              .toList();

          await Future.wait(
            existingLineStrings.map(
              (lineString) => attachedDatabase.lineStringsDao.updateLineString(
                lineString,
                updatePoints: true,
              ),
            ),
          );

          Logger.instance.i(
            '''Updated partfield line strings ${partfield.id}: ${existingLineStrings.length}.''',
          );
        }
      }
      // Points
      {
        final existingIds = partfield.points
            .map((p) => p.id)
            .where((id) => id > 0);

        final newPoints = partfield.points.where((l) => l.id < 0).toList();
        final newIds = switch (newPoints) {
          [_, ...] => await attachedDatabase.pointsDao.insertPoints(
            newPoints,
          ),
          _ => <int>[],
        };
        final ids = [
          existingIds,
          newIds,
        ].flattenedToList;

        await managers.partfieldPoints
            .filter(
              (f) =>
                  f.partfield.id.equals(partfield.id) &
                  f.point.id.not.isIn(ids),
            )
            .delete();

        await managers.partfieldPoints.bulkCreate(
          (o) => ids.map(
            (id) => o(partfield: partfield.id, point: id),
          ),
          onConflict: DoNothing(),
        );
        if (updateGeometry && existingIds.isNotEmpty) {
          final existingPoints = partfield.points
              .where((p) => p.id > 0)
              .toList();

          await Future.wait(
            existingPoints.map(
              (point) => attachedDatabase.pointsDao.updatePoint(
                point,
              ),
            ),
          );

          Logger.instance.i(
            '''Updated partfield points ${partfield.id}: ${existingPoints.length}.''',
          );
        }
      }
    }
    Logger.instance.i('Updated partfield ${partfield.id}: ${partfield.name}.');
  }

  /// Delete partfield with [id] from the database.
  Future<void> deletePartfield(int id) async {
    await managers.partfieldGuidanceGroups
        .filter((f) => f.partfield.id.equals(id))
        .delete();

    await managers.partfieldPolygons
        .filter((f) => f.partfield.id.equals(id))
        .delete();

    await managers.partfieldLineStrings
        .filter((f) => f.partfield.id.equals(id))
        .delete();

    await managers.partfieldPoints
        .filter((f) => f.partfield.id.equals(id))
        .delete();

    await managers.partfields.filter((p) => p.id.equals(id)).delete();

    await managers.links
        .filter((l) => l.tableRef.equals(.partfields) & l.refId.equals(id))
        .delete();

    Logger.instance.i('Deleted partfield $id.');
  }

  /// Get the object with [id] from the database. Child objects/refs will also
  /// be loaded.
  Future<PartfieldWithRefs> getPartfield(int id) async {
    final partfield = await managers.partfields
        .filter((f) => f.id.equals(id))
        .getSingle();

    final guidanceGroups = await Future.wait(
      await managers.partfieldGuidanceGroups
          .filter((g) => g.partfield.id.equals(id))
          .map((row) => row.guidanceGroup)
          .get()
          .then(
            (ids) async => ids.map(
              (id) => attachedDatabase.guidanceGroupsDao.getGuidanceGroup(id),
            ),
          ),
    );

    final polygons = await Future.wait(
      await managers.partfieldPolygons
          .filter((g) => g.partfield.id.equals(id))
          .map((row) => row.polygon)
          .get()
          .then(
            (ids) async => ids.map(
              (id) => attachedDatabase.polygonsDao.getPolygon(id),
            ),
          ),
    );

    final lineStrings = await Future.wait(
      await managers.partfieldLineStrings
          .filter((g) => g.partfield.id.equals(id))
          .map((row) => row.lineString)
          .get()
          .then(
            (ids) async => ids.map(
              (id) => attachedDatabase.lineStringsDao.getLineString(id),
            ),
          ),
    );

    final link = await managers.links
        .filter((l) => l.tableRef.equals(.partfields) & l.refId.equals(id))
        .getSingleOrNull();

    return PartfieldWithRefs(
      partfield: partfield,
      parent: partfield.parentField != null
          ? await getPartfield(partfield.parentField!)
          : null,
      guidanceGroups: guidanceGroups,
      polygons: polygons,
      lineStrings: lineStrings,
      points:
          await (select(points).join([
                innerJoin(
                  partfieldPoints,
                  partfieldPoints.point.equalsExp(
                    points.id,
                  ),
                  useColumns: false,
                ),
              ])..where(partfieldPoints.partfield.equals(id)))
              .map((row) => row.readTable(points))
              .get(),
      link: link,
    );
  }

  /// Get objects from the database. [limit], [offset] and [orderBy] can be
  /// set to alter the query.
  Future<List<PartfieldWithRefs>> list({
    int limit = 10,
    int? offset,
    ComposableOrdering Function($$PartfieldsTableOrderingComposer)? orderBy,
  }) async => Future.wait(
    await managers.partfields
        .orderBy(
          orderBy ??
              (p) => p.lastUpdatedAt.desc(nulls: .first) & p.createdAt.desc(),
        )
        .limit(limit, offset: offset)
        .map(
          (row) => getPartfield(row.id),
        )
        .get(),
  );

  /// Watches the object with [id] from the database. Child objects/refs are
  /// also watched and loaded.
  Stream<PartfieldWithRefs> watchPartfield(int id) =>
      CombineLatestStream.combine5(
        managers.partfields
            .filter((f) => f.id.equals(id))
            .watchSingle()
            .asyncMap(
              (partfield) async {
                final link = await managers.links
                    .filter(
                      (l) =>
                          l.tableRef.equals(.partfields) & l.refId.equals(id),
                    )
                    .getSingleOrNull();

                return PartfieldWithRefs(
                  partfield: partfield,
                  parent: partfield.parentField != null
                      ? await getPartfield(partfield.parentField!)
                      : null,
                  link: link,
                );
              },
            ),
        managers.partfieldGuidanceGroups
            .filter((g) => g.partfield.id.equals(id))
            .map((row) => row.guidanceGroup)
            .watch()
            .asyncMap(
              (ids) async => Future.wait(
                ids.map(
                  (id) =>
                      attachedDatabase.guidanceGroupsDao.getGuidanceGroup(id),
                ),
              ),
            ),
        managers.partfieldPolygons
            .filter((g) => g.partfield.id.equals(id))
            .map((row) => row.polygon)
            .watch()
            .asyncMap(
              (ids) async => Future.wait(
                ids.map(
                  (id) => attachedDatabase.polygonsDao.getPolygon(id),
                ),
              ),
            ),
        managers.partfieldLineStrings
            .filter((g) => g.partfield.id.equals(id))
            .map((row) => row.lineString)
            .watch()
            .asyncMap(
              (ids) async => Future.wait(
                ids.map(
                  (id) => attachedDatabase.lineStringsDao.getLineString(id),
                ),
              ),
            ),
        (select(points).join([
              innerJoin(
                partfieldPoints,
                partfieldPoints.point.equalsExp(
                  points.id,
                ),
                useColumns: false,
              ),
            ])..where(partfieldPoints.partfield.equals(id)))
            .map((row) => row.readTable(points))
            .watch(),

        (partfield, guidanceGroups, polygons, lineStrings, points) =>
            (partfield, guidanceGroups, polygons, lineStrings, points),
      ).asyncMap(
        (values) async {
          final (partfield, guidanceGroups, polygons, lineStrings, points) =
              values;

          return PartfieldWithRefs(
            partfield: partfield,
            parent: partfield.parent,
            guidanceGroups: guidanceGroups,
            polygons: polygons,
            lineStrings: lineStrings,
            points: points,
            link: partfield.link,
          );
        },
      );

  /// Add [Polygon], [LineString], [Point] and [GuidanceGroup] relations to a
  /// [Partfield] via [partfieldId] and the features' ids.
  Future<void> addRelations({
    required int partfieldId,
    List<int>? polygons,
    List<int>? lineStrings,
    List<int>? points,
    List<int>? guidanceGroups,
  }) async {
    if (polygons case final polygons? when polygons.isNotEmpty) {
      final existingRelationIds = await attachedDatabase
          .managers
          .partfieldPolygons
          .map((pp) => pp.polygon)
          .get();

      final newIds = polygons
          .where((id) => existingRelationIds.none((existing) => existing == id))
          .toList();

      if (newIds.isNotEmpty) {
        await attachedDatabase.managers.partfieldPolygons.bulkCreate(
          (o) => newIds.map((id) => o(partfield: partfieldId, polygon: id)),
        );

        Logger.instance.i(
          '''Added polygons to partfield $partfieldId: $newIds.''',
        );
      }
    }
    if (lineStrings case final lineStrings? when lineStrings.isNotEmpty) {
      final existingRelationIds = await attachedDatabase
          .managers
          .partfieldLineStrings
          .map((pl) => pl.lineString)
          .get();

      final newIds = lineStrings
          .where((id) => existingRelationIds.none((existing) => existing == id))
          .toList();

      if (newIds.isNotEmpty) {
        await attachedDatabase.managers.partfieldLineStrings.bulkCreate(
          (o) => newIds.map((id) => o(partfield: partfieldId, lineString: id)),
        );

        Logger.instance.i(
          '''Added line strings to partfield $partfieldId: $newIds.''',
        );
      }
    }
    if (points case final points? when points.isNotEmpty) {
      final existingRelationIds = await attachedDatabase
          .managers
          .partfieldPoints
          .map((pp) => pp.point)
          .get();

      final newIds = points
          .where((id) => existingRelationIds.none((existing) => existing == id))
          .toList();

      if (newIds.isNotEmpty) {
        await attachedDatabase.managers.partfieldPoints.bulkCreate(
          (o) => newIds.map((id) => o(partfield: partfieldId, point: id)),
        );

        Logger.instance.i(
          '''Added points to partfield $partfieldId: $newIds.''',
        );
      }
    }
    if (guidanceGroups case final guidanceGroups?
        when guidanceGroups.isNotEmpty) {
      final existingRelationIds = await attachedDatabase
          .managers
          .partfieldGuidanceGroups
          .map((pg) => pg.guidanceGroup)
          .get();

      final newIds = guidanceGroups
          .where((id) => existingRelationIds.none((existing) => existing == id))
          .toList();

      if (newIds.isNotEmpty) {
        await attachedDatabase.managers.partfieldGuidanceGroups.bulkCreate(
          (o) =>
              newIds.map((id) => o(partfield: partfieldId, guidanceGroup: id)),
        );

        Logger.instance.i(
          '''Added guidance groups to partfield $partfieldId: $newIds.''',
        );
      }
    }
  }
}
