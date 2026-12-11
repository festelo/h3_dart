import 'package:h3_common/h3_common.dart';

const _featureCollection = 'FeatureCollection';
const _feature = 'Feature';
const _polygon = 'Polygon';
const _multiPolygon = 'MultiPolygon';
const _point = 'Point';
const _multiPoint = 'MultiPoint';

/// Provides access to Geojson2H3 functions.
///
/// You should not construct the class directly, use [geojson2H3] singletone instead.
class Geojson2H3 {
  const Geojson2H3(H3 h3) : _h3 = h3;

  final H3 _h3;

  /// Convert a GeoJSON feature to a set of hexagons. *Only hexagons whose centers
  /// fall within the feature will be included.* Note that conversion from GeoJSON
  /// is lossy; the resulting hexagon set only approximately describes the original
  /// shape, at a level of precision determined by the hexagon [resolution].
  ///
  /// [feature] type must be either `Feature` or `FeatureCollection`, and
  /// geometry type must be either `Polygon`, `MultiPolygon`, `Point`,
  /// or `MultiPoint`.
  ///
  /// If the polygon is small in comparison with the chosen resolution, there may be
  /// no cell whose center lies within it, resulting in an empty set. To fall back
  /// to a single H3 cell representing the centroid of the polygon in this case,
  /// set [ensureOutput] to `true`.
  ///
  /// Throws [ArgumentError] if the feature or geometry type is not supported.
  List<BigInt> featureToH3Set(
    Map feature,
    int resolution, {
    bool ensureOutput = false,
  }) {
    return _featureToH3Set(feature, resolution, ensureOutput).toList();
  }

  Set<BigInt> _featureToH3Set(
    Map feature,
    int resolution,
    bool ensureOutput,
  ) {
    final type = feature['type'];

    if (type == _featureCollection) {
      final features = feature['features'];
      if (features is! List) {
        throw ArgumentError.value(feature, 'feature', 'No features found');
      }
      return {
        for (final f in features)
          ..._featureToH3Set(f as Map, resolution, ensureOutput),
      };
    }

    if (type != _feature) {
      throw ArgumentError.value(feature, 'feature', 'Unhandled type: $type');
    }

    final geometry = feature['geometry'] as Map?;
    final geometryType = geometry?['type'];
    final coordinates = geometry?['coordinates'] as List?;

    if (geometryType == _point) {
      return {_h3.geoToCell(_toGeoCoord(coordinates!), resolution)};
    }
    if (geometryType == _multiPoint) {
      return {
        for (final point in coordinates!)
          _h3.geoToCell(_toGeoCoord(point as List), resolution),
      };
    }

    if (geometryType != _polygon && geometryType != _multiPolygon) {
      throw ArgumentError.value(
        feature,
        'feature',
        'Unhandled geometry type: $geometryType',
      );
    }

    // Normalize to MultiPolygon
    final polygons = geometryType == _polygon ? [coordinates!] : coordinates!;

    return {
      for (final polygon in polygons)
        ..._polygonToH3Set(polygon as List, resolution, ensureOutput),
    };
  }

  List<BigInt> _polygonToH3Set(
    List polygon,
    int resolution,
    bool ensureOutput,
  ) {
    final loops = [
      for (final loop in polygon)
        [for (final point in loop as List) _toGeoCoord(point as List)],
    ];
    if (loops.isEmpty) {
      return [];
    }
    final result = _h3.polygonToCells(
      perimeter: loops.first,
      holes: loops.skip(1).toList(),
      resolution: resolution,
    );
    if (result.isNotEmpty || !ensureOutput) {
      return result;
    }
    // If we got no results, index the centroid
    return [_h3.geoToCell(_centroid(loops.first), resolution)];
  }

  GeoCoord _toGeoCoord(List point) {
    return GeoCoord(
      lon: (point[0] as num).toDouble(),
      lat: (point[1] as num).toDouble(),
    );
  }

  GeoCoord _centroid(List<GeoCoord> loop) {
    var lonSum = 0.0;
    var latSum = 0.0;
    for (final point in loop) {
      lonSum += point.lon;
      latSum += point.lat;
    }
    return GeoCoord(lon: lonSum / loop.length, lat: latSum / loop.length);
  }

  /// Converts a single H3 hexagon with index [h3Index] to a `Polygon` feature
  ///
  /// The feature `id` is the H3 index as a lowercase hex string,
  /// e.g. `89283082837ffff`
  ///
  /// It's possible to add optional feature [properties]
  Map h3ToFeature(BigInt h3Index, {Map? properties}) {
    final boundary = _h3.cellToBoundary(h3Index);
    // Wrap in an array for a single-loop polygon
    final coordinates = [
      [
        for (final b in boundary) [b.lon, b.lat],
        [boundary.first.lon, boundary.first.lat],
      ],
    ];
    return {
      'type': _feature,
      'id': h3Index.toRadixString(16),
      'geometry': {
        'type': _polygon,
        'coordinates': coordinates,
      },
      'properties': properties ?? {},
    };
  }

  /// Convert a list of [hexagons] to a GeoJSON `FeatureCollection` with each hexagon
  /// in a separate `Polygon` feature with optional [properties].
  Map<String, dynamic> h3SetToFeatureCollection(List<BigInt> hexagons,
      {Map? Function(BigInt h3Index)? properties}) {
    final features = hexagons
        .map(
          (e) => h3ToFeature(e, properties: properties?.call(e)),
        )
        .toList();
    return {
      'type': _featureCollection,
      'features': features,
    };
  }

  /// Convert a list of [hexagons] to a GeoJSON `Feature` with the set outline(s).
  /// The feature's geometry type will be either `Polygon` or `MultiPolygon`
  /// depending on the number of outlines required for the set.
  ///
  /// It's possible to add optional feature [properties]
  Map<String, dynamic> h3SetToFeature(List<BigInt> hexagons,
      {Map? properties}) {
    final polygons = [
      for (final polygon in _h3.cellsToMultiPolygon(hexagons))
        [for (final loop in polygon) _toGeoJsonLoop(loop)],
    ];
    // See if we can unwrap to a simple Polygon.
    final isMultiPolygon = polygons.length > 1;
    return {
      'type': _feature,
      'properties': properties ?? {},
      'geometry': {
        'type': isMultiPolygon ? _multiPolygon : _polygon,
        // MultiPolygon, single polygon, or empty list for an empty hex set
        'coordinates': isMultiPolygon
            ? polygons
            : polygons.isEmpty
                ? []
                : polygons.first,
      },
    };
  }

  /// Convert a list of [hexagons] to a GeoJSON `MultiPolygon` feature with the
  /// outlines of each individual hexagon.
  ///
  /// It's possible to add optional feature [properties]
  Map<String, dynamic> h3SetToMultiPolygonFeature(
    List<BigInt> hexagons, {
    Map? properties,
  }) {
    return {
      'type': _feature,
      'properties': properties ?? {},
      'geometry': {
        'type': _multiPolygon,
        'coordinates': [
          // Wrap in a list for a single-loop polygon
          for (final h3Index in hexagons)
            [_toGeoJsonLoop(_h3.cellToBoundary(h3Index))],
        ],
      },
    };
  }

  List<List<double>> _toGeoJsonLoop(List<GeoCoord> loop) {
    return [
      for (final point in loop) [point.lon, point.lat],
      // GeoJSON loops are closed
      if (loop.isNotEmpty) [loop.first.lon, loop.first.lat],
    ];
  }
}
