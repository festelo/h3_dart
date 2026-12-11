@TestOn('vm')
library;

import 'package:h3_dart/h3_dart.dart';
import 'package:test/test.dart';

// Test cases and reference values are ported from uber/geojson2h3
// (test/geojson2h3.spec.js, Apache License 2.0).

const _polygon = [
  [
    [-122.26184837431902, 37.8346695948541],
    [-122.26299146613795, 37.8315769200876],
    [-122.26690391101923, 37.830681442651134],
    [-122.2696734085486, 37.83287856171719],
    [-122.26853055028259, 37.835971208076515],
    [-122.26461796082103, 37.83686676365336],
    [-122.26184837431902, 37.8346695948541],
  ],
];

const _polygonContiguous = [
  [
    [-122.25793560913665, 37.835564941293676],
    [-122.26184837431902, 37.8346695948541],
    [-122.26299146613795, 37.8315769200876],
    [-122.26022202614566, 37.82937956347423],
    [-122.25630940542779, 37.830274831952494],
    [-122.25516608024519, 37.83336753500189],
    [-122.25793560913665, 37.835564941293676],
  ],
];

const _polygonNonContiguous = [
  [
    [-122.23511849129424, 37.829458676659385],
    [-122.23788784659696, 37.831656795184344],
    [-122.24180113856318, 37.83076207598435],
    [-122.24294493056115, 37.827669316312495],
    [-122.24017566397347, 37.825471247577006],
    [-122.2362625166653, 37.82636588872747],
    [-122.23511849129424, 37.829458676659385],
  ],
];

const _hexOutline1 = [
  [
    [-122.47485823276713, 37.85878356045377],
    [-122.47378734444064, 37.860465621984154],
    [-122.47504834087829, 37.86196795698972],
    [-122.47738022442019, 37.861788207189115],
    [-122.47845104316997, 37.86010614563313],
    [-122.4771900479571, 37.85860383390307],
    [-122.47485823276713, 37.85878356045377],
  ],
];

const _hexOutline2 = [
  [
    [-122.48147295617736, 37.85187534491365],
    [-122.48040229236011, 37.85355749750206],
    [-122.48166324644575, 37.85505983954851],
    [-122.48399486310532, 37.85488000572598],
    [-122.48506545734224, 37.85319785312151],
    [-122.48380450450253, 37.851695534355315],
    [-122.48147295617736, 37.85187534491365],
  ],
];

const _twoHexagonsOutline = [
  [
    [-122.42778275313196, 37.775989518837726],
    [-122.42652309807923, 37.77448508566524],
    [-122.42419231791126, 37.7746633251758],
    [-122.42312112449315, 37.776346021077586],
    [-122.42438078060647, 37.77785047757876],
    [-122.42671162907993, 37.777672214849176],
    [-122.42797132395157, 37.7791765946462],
    [-122.4303021418057, 37.778998255103545],
    [-122.4313731964829, 37.77731555898803],
    [-122.43011350268344, 37.77581120251896],
    [-122.42778275313196, 37.775989518837726],
  ],
];

const _smallPolygon = {
  'type': 'Feature',
  'properties': {},
  'geometry': {
    'type': 'Polygon',
    'coordinates': [
      [
        [-122.26985598997341, 37.83598006884068],
        [-122.26836960154117, 37.83702107154188],
        [-122.26741606933939, 37.835426338014386],
        [-122.26985598997341, 37.83598006884068],
      ],
    ],
  },
};

const _point = [-122.3876435, 37.79025884];
const _multiPoint = [
  [-122.3876435, 37.79025884],
  [-122.3912349, 37.79158595],
  [-122.4672099, 37.76976547],
];

Map<String, dynamic> _feature(String type, Object coordinates) => {
      'type': 'Feature',
      'properties': {},
      'geometry': {'type': type, 'coordinates': coordinates},
    };

List<String> _sorted(List<BigInt> cells) =>
    cells.map((e) => e.toRadixString(16)).toList()..sort();

List<BigInt> _cells(List<String> hexagons) =>
    [for (final h in hexagons) BigInt.parse(h, radix: 16)];

/// Deep equality where coordinates may differ in the last digits,
/// like toLowPrecision in uber/geojson2h3 tests.
Matcher _equalsFeature(Object? expected) => equals(_lowPrecision(expected));

/// Rotates every closed loop of a `Polygon` feature to start at its
/// smallest vertex: a loop may start at any vertex, and H3 4.x
/// (and h3-js 4.5.0) starts outlines at a different vertex than the
/// reference values in uber/geojson2h3.
Map _withCanonicalLoops(Map feature) {
  final geometry = feature['geometry'] as Map;
  final coordinates = geometry['coordinates'] as List;
  return {
    ...feature,
    'geometry': {
      ...geometry,
      'coordinates': [
        for (final loop in coordinates) _canonicalLoop(loop as List),
      ],
    },
  };
}

List _canonicalLoop(List loop) {
  final open = loop.sublist(0, loop.length - 1);
  var start = 0;
  for (var i = 1; i < open.length; i++) {
    final a = open[i] as List;
    final b = open[start] as List;
    if ((a[0] as num) < (b[0] as num) ||
        (a[0] == b[0] && (a[1] as num) < (b[1] as num))) {
      start = i;
    }
  }
  final rotated = [...open.sublist(start), ...open.sublist(0, start)];
  return [...rotated, rotated.first];
}

Object? _lowPrecision(Object? value) {
  if (value is num) return closeTo(value, 1e-9);
  if (value is List) return [for (final v in value) _lowPrecision(v)];
  if (value is Map) {
    return {for (final e in value.entries) e.key: _lowPrecision(e.value)};
  }
  return value;
}

void main() {
  final h3 = const H3Factory().byPath('../h3_ffi/c/h3/build/test.common');
  final geojson2h3 = Geojson2H3(h3);
  const resolution = 9;

  test('featureToH3Set - one contained hex', () {
    expect(
      _sorted(geojson2h3.featureToH3Set(
        _feature('Polygon', _hexOutline1),
        resolution,
      )),
      ['89283085507ffff'],
    );
  });

  test('featureToH3Set - no contained hex centers', () {
    expect(geojson2h3.featureToH3Set(_smallPolygon, 8), isEmpty);
  });

  test('featureToH3Set - no contained hex centers, ensureOutput', () {
    expect(
      _sorted(geojson2h3.featureToH3Set(_smallPolygon, 8, ensureOutput: true)),
      ['8828308137fffff'],
    );
  });

  test('featureToH3Set - FeatureCollection, ensureOutput', () {
    const collection = {
      'type': 'FeatureCollection',
      'features': [_smallPolygon, _smallPolygon],
    };
    expect(
      geojson2h3.featureToH3Set(collection, 8),
      isEmpty,
      reason: 'default behavior is unchanged',
    );
    expect(
      _sorted(geojson2h3.featureToH3Set(collection, 8, ensureOutput: true)),
      ['8828308137fffff'],
      reason: 'collection forwards options and deduplicates fallback cells',
    );
    expect(
      geojson2h3.featureToH3Set(
        {'type': 'FeatureCollection', 'features': []},
        8,
        ensureOutput: true,
      ),
      isEmpty,
      reason: 'an empty collection has no fallback cells',
    );
  });

  test('featureToH3Set - Polygon', () {
    expect(
      geojson2h3.featureToH3Set(_feature('Polygon', []), resolution),
      isEmpty,
      reason: 'empty Polygon has no cells',
    );
    expect(
      _sorted(geojson2h3.featureToH3Set(
        _feature('Polygon', _polygon),
        resolution,
      )),
      [
        '89283081343ffff',
        '89283081347ffff',
        '8928308134fffff',
        '8928308137bffff'
      ],
    );
  });

  test('featureToH3Set - MultiPolygon, duplicates', () {
    expect(
      _sorted(geojson2h3.featureToH3Set(
        _feature('MultiPolygon', [_polygon, _polygon]),
        resolution,
      )),
      [
        '89283081343ffff',
        '89283081347ffff',
        '8928308134fffff',
        '8928308137bffff'
      ],
    );
  });

  test('featureToH3Set - MultiPolygon, contiguous', () {
    expect(
      _sorted(geojson2h3.featureToH3Set(
        _feature('MultiPolygon', [_polygon, _polygonContiguous]),
        resolution,
      )),
      [
        '89283081343ffff',
        '89283081347ffff',
        '8928308134bffff',
        '8928308134fffff',
        '8928308135bffff',
        '8928308137bffff',
        '8928308ac97ffff',
      ],
    );
  });

  test('featureToH3Set - MultiPolygon, non-contiguous', () {
    expect(
      _sorted(geojson2h3.featureToH3Set(
        _feature('MultiPolygon', [_polygon, _polygonNonContiguous]),
        resolution,
      )),
      [
        '89283081343ffff',
        '89283081347ffff',
        '8928308134fffff',
        '8928308137bffff',
        '8928308a1b7ffff',
      ],
    );
  });

  test('featureToH3Set - FeatureCollection', () {
    final collection = {
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'geometry': {'type': 'Polygon', 'coordinates': _polygon},
        },
        {
          'type': 'Feature',
          'geometry': {'type': 'Polygon', 'coordinates': _polygonContiguous},
        },
      ],
    };
    expect(
      _sorted(geojson2h3.featureToH3Set(collection, resolution)),
      [
        '89283081343ffff',
        '89283081347ffff',
        '8928308134bffff',
        '8928308134fffff',
        '8928308135bffff',
        '8928308137bffff',
        '8928308ac97ffff',
      ],
    );
  });

  test('featureToH3Set - resolution 10', () {
    final parent = BigInt.parse('89283082837ffff', radix: 16);
    final vertices = [
      for (final v in h3.cellToBoundary(parent)) [v.lon, v.lat],
    ];
    final feature = _feature('Polygon', [
      [
        vertices[2],
        vertices[3],
        vertices[4],
        vertices[5],
        vertices[0],
        vertices[1],
        vertices[2],
      ],
    ]);
    final expected = _sorted(h3.cellToChildren(parent, 10));
    expect(expected, hasLength(7));
    expect(_sorted(geojson2h3.featureToH3Set(feature, 10)), expected);
  });

  test('featureToH3Set - point', () {
    expect(
      _sorted(geojson2h3.featureToH3Set(_feature('Point', _point), resolution)),
      ['89283082a47ffff'],
    );
  });

  test('featureToH3Set - point duplicates', () {
    expect(
      _sorted(geojson2h3.featureToH3Set(
        _feature('MultiPoint', [_point, _point]),
        resolution,
      )),
      ['89283082a47ffff'],
    );
  });

  test('featureToH3Set - multipoint', () {
    expect(
      geojson2h3
          .featureToH3Set(_feature('MultiPoint', _multiPoint), resolution)
          .map((e) => e.toRadixString(16)),
      ['89283082a47ffff', '89283082a73ffff', '89283095a03ffff'],
    );
  });

  test('featureToH3Set - errors', () {
    expect(
      () => geojson2h3.featureToH3Set({}, resolution),
      throwsA(isA<ArgumentError>().having(
        (e) => e.message,
        'message',
        contains('Unhandled type'),
      )),
      reason: 'got expected error for empty object',
    );
    expect(
      () => geojson2h3.featureToH3Set(
        {'type': 'LineString', 'coordinates': []},
        resolution,
      ),
      throwsA(isA<ArgumentError>().having(
        (e) => e.message,
        'message',
        contains('Unhandled type'),
      )),
      reason: 'got expected error for non-feature',
    );
    expect(
      () => geojson2h3.featureToH3Set(_feature('LineString', []), resolution),
      throwsA(isA<ArgumentError>().having(
        (e) => e.message,
        'message',
        contains('Unhandled geometry type'),
      )),
      reason: 'got expected error for unknown geometry type',
    );
    expect(
      () =>
          geojson2h3.featureToH3Set({'type': 'FeatureCollection'}, resolution),
      throwsA(isA<ArgumentError>().having(
        (e) => e.message,
        'message',
        contains('No features'),
      )),
      reason: 'got expected error for missing features',
    );
  });

  void assertSymmetrical(Map feature, List<String> hexagons) {
    final cells = _cells(hexagons);
    expect(
      _sorted(geojson2h3.featureToH3Set(feature, resolution)),
      [...hexagons]..sort(),
      reason: 'featureToH3Set matches expected',
    );
    expect(
      _withCanonicalLoops(geojson2h3.h3SetToFeature(cells)),
      _equalsFeature(_withCanonicalLoops(feature)),
      reason: 'h3SetToFeature matches expected',
    );
    expect(
      _sorted(geojson2h3.featureToH3Set(
        geojson2h3.h3SetToFeature(cells),
        resolution,
      )),
      [...hexagons]..sort(),
      reason: 'featureToH3Set round-trip matches expected',
    );
    final roundTrip = geojson2h3.featureToH3Set(feature, resolution)
      ..sort((a, b) => a.compareTo(b));
    expect(
      _withCanonicalLoops(geojson2h3.h3SetToFeature(roundTrip)),
      _equalsFeature(_withCanonicalLoops(feature)),
      reason: 'h3SetToFeature round-trip matches expected',
    );
  }

  test('Symmetrical - Empty', () {
    assertSymmetrical(_feature('Polygon', []), []);
  });

  test('Symmetrical - One hexagon', () {
    final vertices =
        h3.cellToBoundary(BigInt.parse('89283082837ffff', radix: 16));
    assertSymmetrical(
      _feature('Polygon', [
        [
          for (final v in vertices) [v.lon, v.lat],
          [vertices.first.lon, vertices.first.lat],
        ],
      ]),
      ['89283082837ffff'],
    );
  });

  test('Symmetrical - Two hexagons', () {
    assertSymmetrical(
      _feature('Polygon', _twoHexagonsOutline),
      ['89283082833ffff', '89283082837ffff'],
    );
  });

  test('h3SetToFeature - MultiPolygon', () {
    final feature = geojson2h3.h3SetToFeature(
      _cells(['8928308137bffff', '8928308a1b7ffff']),
    );
    final geometry = feature['geometry'] as Map;
    final coordinates = geometry['coordinates'] as List;

    expect(
      geometry['type'],
      'MultiPolygon',
      reason: 'MultiPolygon generated for two non-contiguous hexagons',
    );
    expect(coordinates, hasLength(2), reason: 'Generated polygon for each hex');
    expect(
      coordinates[0][0][0][0],
      isA<double>(),
      reason: 'Generated MultiPolygon coordinate structure for first loop',
    );
    expect(
      coordinates[1][0][0][0],
      isA<double>(),
      reason: 'Generated MultiPolygon coordinate structure second loop',
    );
  });

  test('h3SetToFeature - Polygon hole', () {
    final feature = geojson2h3.h3SetToFeature(_cells([
      '89283082877ffff',
      '89283082863ffff',
      '8928308287bffff',
      '89283082847ffff',
      '8928308280bffff',
      '8928308280fffff',
    ]));
    final geometry = feature['geometry'] as Map;
    final coordinates = geometry['coordinates'] as List;

    expect(
      geometry['type'],
      'Polygon',
      reason: 'Polygon generated for cluster with a hole',
    );
    expect(coordinates, hasLength(2), reason: 'Generated expected loop count');
    expect(
      (coordinates[0] as List).length,
      greaterThan((coordinates[1] as List).length),
      reason: 'Outer loop is first',
    );
    expect(
      coordinates[1],
      hasLength(7),
      reason: 'Hole has expected coord count',
    );
  });

  test('h3SetToFeature - two-hole Polygon', () {
    final feature = geojson2h3.h3SetToFeature(_cells([
      '89283081357ffff',
      '89283081343ffff',
      '8928308134fffff',
      '8928308137bffff',
      '89283081373ffff',
      '8928308130bffff',
      '892830813c3ffff',
      '892830813cbffff',
      '89283081353ffff',
      '8928308131bffff',
      '892830813c7ffff',
    ]));
    final geometry = feature['geometry'] as Map;
    final coordinates = geometry['coordinates'] as List;

    expect(
      geometry['type'],
      'Polygon',
      reason: 'Polygon generated for cluster with a hole',
    );
    expect(coordinates, hasLength(3), reason: 'Generated expected loop count');
    expect(
      (coordinates[0] as List).length,
      greaterThan((coordinates[1] as List).length),
      reason: 'Outer loop is first',
    );
    expect(
      coordinates[1],
      hasLength(7),
      reason: 'Hole has expected coord count',
    );
    expect(
      coordinates[2],
      hasLength(7),
      reason: 'Hole has expected coord count',
    );
  });

  test('h3SetToFeature - multi donut', () {
    final feature = geojson2h3.h3SetToFeature(_cells([
      // donut one
      '89283082877ffff',
      '89283082863ffff',
      '8928308287bffff',
      '89283082847ffff',
      '8928308280bffff',
      '8928308280fffff',
      // donut two
      '892830829b3ffff',
      '892830829bbffff',
      '8928308298fffff',
      '89283082983ffff',
      '89283082997ffff',
      '89283095a4bffff',
    ]));
    final coords = (feature['geometry'] as Map)['coordinates'] as List;

    expect(coords, hasLength(2), reason: 'expected polygon count');
    expect(coords[0], hasLength(2), reason: 'expected loop count for p1');
    expect(coords[1], hasLength(2), reason: 'expected loop count for p2');
    expect(coords[0][0], hasLength(19),
        reason: 'expected outer coord count p1');
    expect(coords[0][1], hasLength(7), reason: 'expected inner coord count p1');
    expect(coords[1][0], hasLength(19),
        reason: 'expected outer coord count p2');
    expect(coords[1][1], hasLength(7), reason: 'expected inner coord count p2');
  });

  test('h3SetToFeature - nested donut', () {
    final middle = BigInt.parse('89283082877ffff', radix: 16);
    final feature = geojson2h3.h3SetToFeature([
      ...h3.gridRing(middle, 1),
      ...h3.gridRing(middle, 3),
    ]);
    // The polygon order is not defined: H3 4.x (and h3-js 4.5.0) returns
    // the larger polygon first, so sort by the outer loop size.
    final coords = ((feature['geometry'] as Map)['coordinates'] as List)
        .cast<List>()
      ..sort((a, b) => (a[0] as List).length.compareTo((b[0] as List).length));

    expect(coords, hasLength(2), reason: 'expected polygon count');
    expect(coords[0], hasLength(2), reason: 'expected loop count for p1');
    expect(coords[1], hasLength(2), reason: 'expected loop count for p2');
    expect(
      coords[0][0],
      hasLength(6 * 3 + 1),
      reason: 'expected outer coord count p1',
    );
    expect(coords[0][1], hasLength(7), reason: 'expected inner coord count p1');
    expect(
      coords[1][0],
      hasLength(6 * 7 + 1),
      reason: 'expected outer coord count p2',
    );
    expect(
      coords[1][1],
      hasLength(6 * 5 + 1),
      reason: 'expected inner coord count p2',
    );
  });

  test('h3SetToFeature - properties', () {
    const properties = {'foo': 1, 'bar': 'baz'};
    // uber/geojson2h3 uses '500428f003a9f' here, which H3 4.x rejects.
    final feature = geojson2h3.h3SetToFeature(
      _cells(['89283085507ffff']),
      properties: properties,
    );

    expect(
      feature['properties'],
      properties,
      reason: 'Properties included in feature',
    );
    expect(
      () => geojson2h3.h3SetToFeature(_cells(['500428f003a9f'])),
      throwsA(isA<H3Exception>()),
      reason: 'invalid cell throws, as in h3-js 4.5.0',
    );
  });

  test('h3SetToMultiPolygonFeature', () {
    const hexagons = ['89283085507ffff', '892830855b3ffff'];
    final result = geojson2h3.h3SetToMultiPolygonFeature(_cells(hexagons));

    expect(
      result,
      _equalsFeature(_feature('MultiPolygon', [_hexOutline1, _hexOutline2])),
    );
    expect(
      [
        for (final cell in geojson2h3.featureToH3Set(result, resolution))
          cell.toRadixString(16),
      ],
      hexagons,
      reason: 'featureToH3Set round-trip matches expected',
    );
  });

  test('h3SetToMultiPolygonFeature - properties', () {
    const properties = {'foo': 1, 'bar': 'baz'};
    final feature = geojson2h3.h3SetToMultiPolygonFeature(
      _cells(['89283085507ffff']),
      properties: properties,
    );

    expect(
      feature['properties'],
      properties,
      reason: 'Properties included in feature',
    );
  });
}
