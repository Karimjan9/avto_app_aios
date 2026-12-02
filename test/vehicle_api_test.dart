import 'dart:convert';

import 'package:avto_market/data/public_cache.dart';
import 'package:avto_market/garage/vehicle_api.dart';
import 'package:avto_market/garage/vehicle_models.dart';
import 'package:avto_market/marketplace_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'marketplace_cache_test.dart' show MemoryPublicStore;

Map<String, dynamic> _variant() => {
  'id': 30,
  'vehicle_generation_id': 20,
  'name': 'LT',
  'engine_cc': 1200,
  'fuel_type': 'gasoline',
  'engine_code': 'B12',
  'generation': {
    'id': 20,
    'vehicle_model_id': 10,
    'name': 'II',
    'year_from': 2020,
    'year_to': 2025,
    'model': {
      'id': 10,
      'vehicle_make_id': 1,
      'section': 'cars',
      'name': 'Onix',
      'make': {'id': 1, 'name': 'Chevrolet'},
    },
  },
};
Map<String, dynamic> _page(List<Object> values, {int page = 1, int last = 1}) =>
    {'data': values, 'current_page': page, 'last_page': last};
http.Response _json(Object value) => http.Response(
  jsonEncode(value),
  200,
  headers: {'content-type': 'application/json'},
);

void main() {
  test(
    'catalog traverses pages with car scope and exact parent filters',
    () async {
      final requests = <Uri>[];
      final publicApi = MarketplaceApi(
        cache: PublicCache(store: MemoryPublicStore()),
        client: MockClient((request) async {
          final uri = request.url;
          requests.add(uri);
          expect(uri.queryParameters['section'], 'cars');
          expect(uri.queryParameters['per_page'], '100');
          expect(request.headers.containsKey('Authorization'), isFalse);
          final page = int.parse(uri.queryParameters['page']!);
          if (uri.path.endsWith('/makes')) {
            return _json(
              _page(
                [
                  {'id': page, 'name': 'Make $page'},
                ],
                page: page,
                last: 2,
              ),
            );
          }
          if (uri.path.endsWith('/models')) {
            expect(uri.queryParameters['vehicle_make_id'], '1');
            return _json(
              _page([
                {
                  'id': 10,
                  'name': 'Onix',
                  'vehicle_make_id': 1,
                  'section': 'cars',
                },
              ]),
            );
          }
          if (uri.path.endsWith('/generations')) {
            expect(uri.queryParameters['vehicle_model_id'], '10');
            return _json(
              _page([
                {
                  'id': 20,
                  'name': 'II',
                  'vehicle_model_id': 10,
                  'year_from': 2020,
                  'year_to': 2025,
                },
              ]),
            );
          }
          expect(uri.queryParameters['vehicle_generation_id'], '20');
          return _json(_page([_variant()]));
        }),
      );
      addTearDown(publicApi.close);
      final api = VehicleCatalogApi(api: publicApi);
      expect((await api.makes()).map((v) => v.id), [1, 2]);
      expect((await api.models(1)).single.id, 10);
      expect((await api.generations(10)).single.yearFrom, 2020);
      final engine = (await api.variants(20)).single;
      expect(engine.makeId, 1);
      expect(engine.engineLabel, contains('1.2 л'));
      expect(engine.engineLabel, contains('B12'));
      expect(requests.length, 5);
    },
  );

  test(
    'catalog rejects records from another parent or nonadvancing pagination',
    () async {
      var wrongParent = true;
      final publicApi = MarketplaceApi(
        cache: PublicCache(store: MemoryPublicStore()),
        client: MockClient(
          (request) async => _json(
            wrongParent
                ? _page([
                    {
                      'id': 10,
                      'name': 'Onix',
                      'vehicle_make_id': 2,
                      'section': 'cars',
                    },
                  ])
                : _page([
                    {'id': 1, 'name': 'Chevrolet'},
                  ], last: 2),
          ),
        ),
      );
      addTearDown(publicApi.close);
      final api = VehicleCatalogApi(api: publicApi);
      await expectLater(api.models(1), throwsFormatException);
      wrongParent = false;
      await expectLater(api.makes(), throwsFormatException);
      expect(() => publicApi.vehicleCatalog('models'), throwsArgumentError);
      expect(() => publicApi.vehicleParts(0, 2024), throwsArgumentError);
    },
  );

  test('fitment requests include exact variant and year and never fall back to cache', () async {
    var offline = false;
    var calls = 0;
    final publicApi = MarketplaceApi(
      cache: PublicCache(store: MemoryPublicStore()),
      client: MockClient((request) async {
        calls++;
        expect(request.url.path.endsWith('/parts'), isTrue);
        expect(request.url.queryParameters['vehicle_variant_id'], '30');
        expect(request.url.queryParameters['year'], '2024');
        if (offline) throw StateError('offline');
        return _json({
          'data': [
            {
              'id': 50,
              'title': 'Headlight',
              'manufacturer': 'GM',
              'status': 'active',
            },
          ],
          'meta': {'current_page': 1, 'last_page': 2},
        });
      }),
    );
    addTearDown(publicApi.close);
    final api = VehicleCatalogApi(api: publicApi);
    final vehicle = SavedVehicle.fromVariant(
      VehicleVariant.fromJson(_variant()),
      2024,
    );
    final page = await api.parts(vehicle);
    expect(page.items.single.id, 50);
    expect(page.lastPage, 2);
    offline = true;
    await expectLater(api.parts(vehicle), throwsStateError);
    expect(calls, 2);
  });

  test(
    'offers validate product linkage and use requested pagination',
    () async {
      var wrongProduct = false;
      final publicApi = MarketplaceApi(
        cache: PublicCache(store: MemoryPublicStore()),
        client: MockClient((request) async {
          expect(request.url.path.endsWith('/parts/50/offers'), isTrue);
          expect(request.url.queryParameters['page'], '2');
          return _json({
            'data': [
              {
                'id': 100,
                'part_product_id': wrongProduct ? 99 : 50,
                'title': 'Headlight',
                'section': 'parts',
                'price': '100',
                'currency': 'UZS',
                'images': [],
              },
            ],
            'meta': {'current_page': 2, 'last_page': 2},
          });
        }),
      );
      addTearDown(publicApi.close);
      final api = VehicleCatalogApi(api: publicApi);
      expect((await api.offers(50, page: 2)).stale, isFalse);
      wrongProduct = true;
      await expectLater(api.offers(50, page: 2), throwsFormatException);
    },
  );
}
