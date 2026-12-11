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
}
