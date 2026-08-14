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

import 'package:autosteering/src/features/common/common.dart';
import 'package:autosteering/src/features/database/database.dart' show Link;
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as map;
import 'package:geobase/geobase.dart';
import 'package:uuid/uuid.dart';

/// A base class for a field.
class Field {
  /// A class for representing a field in the real world.
  ///
  /// The field needs a [name] for identifying purposes.
  Field({
    required this.name,
    required this.polygon,
    required this.boundingBox,
    DateTime? createdAt,
    DateTime? lastUpdatedAt,
    int? id,
    Link? link,
    this.parentFieldId,
    FeatureCollection? geometry,
  }) : id = id ?? -1,
       createdAt = createdAt ?? DateTime.now(),
       lastUpdatedAt = lastUpdatedAt ?? DateTime.now(),
       link =
           link ??
           Link(
             tableRef: .partfields,
             refId: -1,
             linkValue: const Uuid().v4(),
             name: name,
           ),
       geometry = geometry ?? FeatureCollection([Feature(geometry: polygon)]);

  /// Creates a [Field] from a json map object.
  ///
  /// Expects a json map of this format:
  ///
  ///```json
  /// {
  ///   "name": "some name",
  ///   "polygon": "{\"type\":\"Polygon\",\"coordinates\":[[[10, 60], [11, 60], [11, 61], [10, 61]]]
  /// }
  /// ```
  ///
  /// Caution, the "polygon" field stores a *string* of a GeoJson polygon, not
  /// the GeoJson polygon itself.
  factory Field.fromJson(Map<String, dynamic> json) {
    final name = json['name'] as String;
    final polygon = Polygon.parse(json['polygon'] as String);
    final boundingBox = polygon.exterior != null
        ? GeoBox.from(polygon.exterior!.toGeographicPositions)
        : null;

    return Field(
      name: name,
      link: Link(
        tableRef: .partfields,
        refId: -1,
        linkValue: json['uuid'] as String? ?? const Uuid().v4(),
        name: name,
      ),
      polygon: polygon,
      boundingBox: boundingBox,
    );
  }

  /// Constructor for use with the local database.
  factory Field.fromDatabase({
    required int id,
    required String? name,
    required FeatureCollection? geometry,
    int? parentFieldId,
    DateTime? createdAt,
    DateTime? lastUpdatedAt,
  }) {
    final polygon =
        geometry?.features
                .firstWhereOrNull((feature) => feature.geometry is Polygon)
                ?.geometry
            as Polygon? ??
        Polygon.build(const []);

    return Field(
      id: id,
      parentFieldId: parentFieldId,
      name: name!,
      geometry: geometry,
      polygon: polygon,
      boundingBox: switch (geometry?.getBounds()) {
        final box? => GeoBox.fromBox(box),
        _ => null,
      },
      lastUpdatedAt: lastUpdatedAt,
      createdAt: createdAt,
    );
  }

  /// Local database id. If this value is negative, then this object is not
  /// stored in the database yet.
  final int id;

  /// Id for optional parent field.
  final int? parentFieldId;

  /// The external identifier for this.
  final Link link;

  /// The name of the field.
  final String name;

  /// The polygon that contains the exterior boundary and interior boundaries
  /// if there are any.
  final Polygon polygon;

  /// The bounding box of the field.
  ///
  /// The box has parameters for the min and max for both longitude and
  /// latitude.
  final GeoBox? boundingBox;

  /// The creation time of this field.
  DateTime createdAt;

  /// The last time this field was updated.
  DateTime lastUpdatedAt;

  /// The geometry feature collection of this field.
  FeatureCollection geometry;

  /// A map-ready polygon for the field
  map.Polygon get mapPolygon => map.Polygon(
    points: polygon.exterior != null
        ? polygon.exterior!.toGeographicPositions
              .map((point) => point.latLng)
              .toList()
        : [],
    holePointsList: polygon.interior
        .map(
          (hole) =>
              hole.toGeographicPositions.map((point) => point.latLng).toList(),
        )
        .toList(),
    borderStrokeWidth: 1,
    color: Colors.transparent,
  );

  /// Map the [polygon]'s exterior ring points with [map].
  Iterable<T> mapExteriorPoints<T>(T Function(Geographic point) map) =>
      polygon.exterior != null
      ? polygon.exterior!.toGeographicPositions.map((point) => map(point))
      : [];

  /// Map the [polygon]'s interior rings' points with [map].
  Iterable<Iterable<T>> mapInteriorPoints<T>(
    T Function(Geographic point) map,
  ) => polygon.interior.map(
    (interior) => interior.toGeographicPositions.map((point) => map(point)),
  );

  /// Map the [boundingBox] corner points with [map].
  Iterable<T> mapBoundingBox<T>(T Function(Geographic point) map) =>
      boundingBox != null
      ? boundingBox!.corners2D.map((point) => map(point))
      : [];

  /// Map the [polygon]'s exterior ring points and their index with [map].
  Iterable<T> mapIndexedExteriorPoints<T>(
    T Function(int index, Geographic point) map,
  ) => polygon.exterior != null
      ? polygon.exterior!.toGeographicPositions.mapIndexed(
          (index, point) => map(index, point),
        )
      : [];

  /// Map the [polygon]'s interior rings' points and their index with [map].
  Iterable<Iterable<T>> mapIndexedInteriorPoints<T>(
    T Function(int index, Geographic point) map,
  ) => polygon.interior.map(
    (interior) => interior.toGeographicPositions.mapIndexed(
      (index, point) => map(index, point),
    ),
  );

  /// Map the [boundingBox] corner points and their index with [map].
  Iterable<T> mapIndexedBoundingBox<T>(
    T Function(int index, Geographic point) map,
  ) => boundingBox != null
      ? boundingBox!.corners2D.mapIndexed(
          (index, point) => map(index, point),
        )
      : [];

  /// The area of the whole field.
  ///
  /// Unit: square meters
  double get area => polygon.area;

  /// The area of the field with the area of the holes deducted.
  ///
  /// Unit: square meters
  double get areaWithoutHoles => polygon.areaWithoutHoles;

  /// The area of the holes in the field.
  ///
  /// Unit: square meters
  double get holesArea => polygon.holesArea;

  /// A bounding box for the field that is sized large enough by extending to
  /// the smallest square that contains the field. This bounding box can be
  /// rotated without cutting off any parts of the field.
  GeoBox? get squaredByDiagonalBoundingBox {
    if (boundingBox != null) {
      final center = boundingBox!.min.spherical.intermediatePointTo(
        boundingBox!.max,
        fraction: 0.5,
      );

      final diagonal = boundingBox!.min.rhumb.distanceTo(boundingBox!.max) / 2;

      return GeoBox.from([
        center.rhumb.destinationPoint(distance: diagonal, bearing: 45),
        center.rhumb.destinationPoint(distance: diagonal, bearing: 135),
        center.rhumb.destinationPoint(distance: diagonal, bearing: 225),
        center.rhumb.destinationPoint(distance: diagonal, bearing: 315),
      ]);
    }
    return null;
  }

  /// A bounding box for the field that is sized large enough to keep the field
  /// inside while rotating the field in place.
  GeoBox? get rotationCenteredSquaredByDiagonalBoundingBox {
    if (boundingBox != null) {
      final center = boundingBox!.min.spherical.intermediatePointTo(
        boundingBox!.max,
        fraction: 0.5,
      );

      final diagonal = boundingBox!.min.rhumb.distanceTo(boundingBox!.max) / 2;

      return GeoBox.from([
        center.rhumb.destinationPoint(distance: diagonal, bearing: 0),
        center.rhumb.destinationPoint(distance: diagonal, bearing: 90),
        center.rhumb.destinationPoint(distance: diagonal, bearing: 180),
        center.rhumb.destinationPoint(distance: diagonal, bearing: 270),
      ]);
    }
    return null;
  }

  /// Returns a new [Field] based on the this one, but with
  /// parameters/variables altered.
  Field copyWith({
    String? name,
    Polygon? polygon,
    GeoBox? boundingBox,
    Link? link,
    int? id,
  }) => Field(
    name: name ?? this.name,
    polygon: polygon ?? this.polygon,
    boundingBox: boundingBox ?? this.boundingBox,
    link: link ?? this.link,
    id: id ?? this.id,
  );

  /// Convert the model to a json compatible map.
  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['name'] = name;
    map['uuid'] = link.linkValue;
    map['polygon'] = polygon.toText();
    return map;
  }
}

/// An enumerator for which type of field buffer distance should be used when
/// creating a buffered version of a [Field].
enum FieldBufferDistanceType {
  /// The entered distance as is.
  distance(Icons.straighten, 'Distance in m'),

  /// A multiple of widths of the current equipment.
  equipmentWidths(Icons.handyman, 'Multiple of equipment widths');

  const FieldBufferDistanceType(this.icon, this.tooltip);

  /// The icon associated with this.
  final IconData icon;

  /// The tooltip for this.
  final String tooltip;
}
