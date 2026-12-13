import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:clicks_business_frontend/data/account_provider.dart';
import 'package:clicks_business_frontend/features/billing/inventory_categories/providers/categories_state_provider.dart';
import 'package:clicks_business_frontend/features/billing/inventory_categories/repositories/category_repository.dart';
import 'package:clicks_business_frontend/features/billing/inventory_categories/services/category_api_service.dart';
import 'package:clicks_business_frontend/features/billing/pages/categories_page.dart';
import 'package:clicks_business_frontend/features/navigation/widgets/macos_showroom_menu_card.dart';
import 'package:clicks_business_frontend/models/account_model.dart';

void main() {
  group('Inventory Categories API Integration & State Tests', () {
    test('Normalizes GET /products/categories without duplicates and supports CRUD', () async {
      final calls = <String>[];
      final repo = CategoryRepository(
        api: CategoryApiService(
          tokenResolver: (_) async => 'jwt-cat-token',
          client: MockClient((req) async {
            calls.add('${req.method} ${req.url.path}');
            if (req.method == 'GET' && req.url.path.endsWith('/products/categories')) {
              expect(req.headers['Authorization'], 'Bearer jwt-cat-token');
              expect(req.headers['x-branch-id'], '4');
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'categories': [
                      {
                        'id': 3,
                        'category_name': 'Beverages',
                        'parent_id': null,
                        'description': 'Cold drinks, water & juices',
                        'image_url': 'https://example.com/bev.jpg',
                        'is_active': 1,
                      },
                      {
                        'id': 7,
                        'category_name': 'Water',
                        'parent_id': 3,
                        'is_active': 1,
                      },
                    ],
                    'groups': [
                      {
                        'id': 3,
                        'category_name': 'Beverages',
                        'subcategories': [
                          {
                            'id': 7,
                            'category_name': 'Water',
                            'parent_id': 3,
                            'is_active': 1,
                          },
                        ],
                      },
                    ],
                  },
                }),
                200,
              );
            }
            if (req.method == 'POST' && req.url.path.endsWith('/products/categories')) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {'id': 11, ...body},
                }),
                201,
              );
            }
            if (req.method == 'PUT' && req.url.path.endsWith('/products/categories/11')) {
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {'id': 11, ...body},
                }),
                200,
              );
            }
            if (req.method == 'DELETE' && req.url.path.endsWith('/products/categories/11')) {
              return http.Response(
                jsonEncode({'success': true, 'message': 'Category removed'}),
                200,
              );
            }
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }),
        ),
      );

      final list = await repo.fetchCategories(branchId: '4');
      // Must deduplicate categories + groups cleanly (exact 2 records, not 4)
      expect(list.length, 2);
      expect(list.where((c) => c.isMainCategory).length, 1);
      expect(list.where((c) => !c.isMainCategory).length, 1);

      final createdSub = await repo.createCategory({
        'category_name': 'Tea',
        'parent_id': 3,
        'is_active': 1,
        'product_ids': [45, 46],
      });
      expect(createdSub.id, '11');
      expect(createdSub.parentId, '3');

      final updated = await repo.updateCategory('11', {
        'category_name': 'Herbal Tea',
        'parent_id': 3,
        'is_active': 0,
      });
      expect(updated.categoryName, 'Herbal Tea');
      expect(updated.isActive, isFalse);

      await repo.deleteCategory('11');
      expect(calls, contains('DELETE /api/v1/products/categories/11'));
    });

    test('Account & branch switching clears stale categories and reloads new context', () async {
      final seenTokens = <String?>[];
      final seenBranches = <String?>[];

      final repo = CategoryRepository(
        api: CategoryApiService(
          tokenResolver: (email) async => 'token-${email ?? "none"}',
          client: MockClient((req) async {
            seenTokens.add(req.headers['Authorization']);
            seenBranches.add(req.headers['x-branch-id']);
            final isB = req.headers['Authorization'] == 'Bearer token-b@cliks.in';
            if (req.url.path.endsWith('/products/categories')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'categories': [
                      {
                        'id': isB ? 20 : 10,
                        'category_name': isB ? 'Account B Cat' : 'Account A Cat',
                        'parent_id': null,
                        'is_active': 1,
                      },
                    ],
                  },
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/products')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [],
                  'meta': {'total': isB ? 50 : 12, 'page': 1, 'limit': 100},
                }),
                200,
              );
            }
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }),
        ),
      );

      final testAccountProvider = StateProvider<AccountModel>(
        (ref) => const AccountModel(
          id: 'acc-a',
          name: 'Account A',
          email: 'a@cliks.in',
          avatarColor: Colors.blue,
        ),
      );

      final container = ProviderContainer(
        overrides: [
          categoriesRepositoryProvider.overrideWithValue(repo),
          activeAccountProvider.overrideWith((ref) => ref.watch(testAccountProvider)),
          selectedShowroomScopeProvider.overrideWith((ref) => 'All Showrooms'),
        ],
      );
      addTearDown(container.dispose);

      container.read(categoriesStateProvider);
      await Future.delayed(const Duration(milliseconds: 50));
      var state = container.read(categoriesStateProvider);
      expect(state.categories.first.categoryName, 'Account A Cat');
      expect(state.totalCatalogProducts, 12);
      expect(seenBranches.contains(null), isTrue);

      container.read(selectedShowroomScopeProvider.notifier).state = '8';
      await Future.delayed(const Duration(milliseconds: 50));
      expect(seenBranches.contains('8'), isTrue);

      container.read(testAccountProvider.notifier).state = const AccountModel(
        id: 'acc-b',
        name: 'Account B',
        email: 'b@cliks.in',
        avatarColor: Colors.green,
      );
      await Future.delayed(const Duration(milliseconds: 50));
      state = container.read(categoriesStateProvider);
      expect(state.categories.first.categoryName, 'Account B Cat');
      expect(state.totalCatalogProducts, 50);
      expect(seenTokens.contains('Bearer token-b@cliks.in'), isTrue);
    });
  });

  group('CategoriesPage Widget & Overflow Tests', () {
    CategoryRepository buildWidgetRepo() {
      return CategoryRepository(
        api: CategoryApiService(
          tokenResolver: (_) async => 'test.jwt.token',
          client: MockClient((req) async {
            if (req.url.path.endsWith('/products/categories')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'categories': [
                      {
                        'id': 3,
                        'category_name': 'Beverages',
                        'parent_id': null,
                        'description': 'Cold drinks & water',
                        'is_active': 1,
                      },
                      {
                        'id': 7,
                        'category_name': 'Mineral Water',
                        'parent_id': 3,
                        'is_active': 1,
                      },
                      {
                        'id': 8,
                        'category_name': 'Snacks',
                        'parent_id': null,
                        'description': 'Packaged snacks',
                        'is_active': 0,
                      },
                    ],
                  },
                }),
                200,
              );
            }
            if (req.url.path.endsWith('/products')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': [
                    {
                      'id': 45,
                      'name': 'Water Can 20L',
                      'sku': 'WC-20L',
                      'selling_price': 100,
                      'stock_quantity': 120,
                      'unit': 'PCS',
                      'category_id': 3,
                      'category': 'Beverages',
                    },
                    {
                      'id': 99,
                      'name': 'Loose Almond 500g',
                      'sku': 'ALM-500',
                      'selling_price': 450,
                      'stock_quantity': 25,
                      'unit': 'PCS',
                      'category_id': null,
                      'category': '',
                    },
                  ],
                  'meta': {'total': 250, 'page': 1, 'limit': 100},
                }),
                200,
              );
            }
            return http.Response(jsonEncode({'success': true, 'data': []}), 200);
          }),
        ),
      );
    }

    testWidgets('Desktop 1280x900: renders KPIs, Card Grid, Tree View, View Products & Add Category with zero overflow', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            categoriesRepositoryProvider.overrideWithValue(buildWidgetRepo()),
          ],
          child: const MaterialApp(
            home: Scaffold(body: CategoriesPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Product Categories & Subcategories'), findsOneWidget);
      expect(find.text('250'), findsOneWidget); // Catalog Products from meta.total
      expect(find.text('Beverages'), findsWidgets);
      expect(find.text('Mineral Water'), findsOneWidget);

      // View Products modal
      await tester.ensureVisible(find.text('View Products').first);
      await tester.tap(find.text('View Products').first);
      await tester.pumpAndSettle();
      expect(find.text('Water Can 20L'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(LucideIcons.x));
      await tester.pumpAndSettle();

      // Switch to Tree View
      await tester.tap(find.text('Tree View'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Mineral Water (0 products)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Open Create New Category modal and verify uncategorized product appears
      await tester.tap(find.text('Add Category'));
      await tester.pumpAndSettle();
      expect(find.text('Create New Category'), findsOneWidget);
      expect(find.text('Loose Almond 500g'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Mobile 360x800: renders category cards and Tree View with zero overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            categoriesRepositoryProvider.overrideWithValue(buildWidgetRepo()),
          ],
          child: const MaterialApp(
            home: Scaffold(body: CategoriesPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Beverages'), findsWidgets);
      await tester.tap(find.text('Tree View'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
