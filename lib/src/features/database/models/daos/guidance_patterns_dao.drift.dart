// dart format width=80
// ignore_for_file: type=lint
part of 'guidance_patterns_dao.dart';

mixin _$GuidancePatternsDaoMixin on DatabaseAccessor<Database> {
  $PolygonsTable get polygons => attachedDatabase.polygons;
  $GuidancePatternsTable get guidancePatterns =>
      attachedDatabase.guidancePatterns;
  $LineStringsTable get lineStrings => attachedDatabase.lineStrings;
  $GuidancePatternLineStringsTable get guidancePatternLineStrings =>
      attachedDatabase.guidancePatternLineStrings;
  $LinksTable get links => attachedDatabase.links;
  GuidancePatternsDaoManager get managers => GuidancePatternsDaoManager(this);
}

class GuidancePatternsDaoManager {
  final _$GuidancePatternsDaoMixin _db;
  GuidancePatternsDaoManager(this._db);
  $$PolygonsTableTableManager get polygons =>
      $$PolygonsTableTableManager(_db.attachedDatabase, _db.polygons);
  $$GuidancePatternsTableTableManager get guidancePatterns =>
      $$GuidancePatternsTableTableManager(
        _db.attachedDatabase,
        _db.guidancePatterns,
      );
  $$LineStringsTableTableManager get lineStrings =>
      $$LineStringsTableTableManager(_db.attachedDatabase, _db.lineStrings);
  $$GuidancePatternLineStringsTableTableManager
  get guidancePatternLineStrings =>
      $$GuidancePatternLineStringsTableTableManager(
        _db.attachedDatabase,
        _db.guidancePatternLineStrings,
      );
  $$LinksTableTableManager get links =>
      $$LinksTableTableManager(_db.attachedDatabase, _db.links);
}
