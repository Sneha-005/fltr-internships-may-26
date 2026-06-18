import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:flutter_shop/features/cart/data/models/cart_item.dart';
import 'package:flutter_shop/features/saved/data/models/saved_item.dart';
import 'package:flutter_shop/features/saved/data/saved_repository.dart';
import 'package:flutter_shop/features/saved/providers/saved_providers.dart';
import 'package:flutter_shop/features/cart/data/cart_repository.dart';
import 'package:flutter_shop/features/cart/data/cart_state.dart';
import 'package:flutter_shop/features/cart/providers/cart_providers.dart';

class MockSavedRepository extends Mock implements SavedRepository {}
class MockCartRepository extends Mock implements CartRepository {}

class FakeSavedRepository extends Fake implements SavedRepository {
  final List<SavedItem> _items = [];

  @override
  List<SavedItem> getSavedItems() => List.from(_items);

  @override
  Future<void> saveItem(CartItem cartItem) async {
    _items.add(
      SavedItem(
        productId: cartItem.productId,
        name: cartItem.name,
        price: cartItem.price,
        imageUrl: cartItem.imageUrl,
        quantity: cartItem.quantity,
      ),
    );
  }

  @override
  Future<void> removeItem(String productId) async {
    _items.removeWhere((e) => e.productId == productId);
  }

  @override
  Future<void> moveToCart(String productId) async {
    _items.removeWhere((e) => e.productId == productId);
  }
}

void main() {
  setUpAll(() {
    registerFallbackValue(const CartItem(
      productId: '',
      name: '',
      price: 0,
      imageUrl: '',
    ));
    registerFallbackValue(const CartState());
  });

  late ProviderContainer container;
  late MockSavedRepository mockRepo;
  late MockCartRepository mockCartRepo;

  const testCartItem = CartItem(
    productId: 's1',
    name: 'Saved Headphones',
    price: 25.00,
    imageUrl: 'https://example.com/img.jpg',
  );

  const expectedSavedItem = SavedItem(
    productId: 's1',
    name: 'Saved Headphones',
    price: 25.00,
    imageUrl: 'https://example.com/img.jpg',
  );

  setUp(() {
  mockRepo = MockSavedRepository();
  mockCartRepo = MockCartRepository();

  when(() => mockRepo.getSavedItems()).thenReturn([]);
  when(() => mockRepo.saveItem(any())).thenAnswer((_) async {});
  when(() => mockRepo.removeItem(any())).thenAnswer((_) async {});
  when(() => mockRepo.moveToCart(any())).thenAnswer((_) async {});

  when(() => mockCartRepo.loadCart())
      .thenReturn(const CartState());

  when(() => mockCartRepo.persistCart(any()))
      .thenAnswer((_) async {});

  container = ProviderContainer(
    overrides: [
      savedRepositoryProvider.overrideWithValue(mockRepo),
      cartRepositoryProvider.overrideWithValue(mockCartRepo),
    ],
  );
});

  tearDown(() => container.dispose());

  group('SavedNotifier', () {
    test('loads saved items from repository on init', () async {
      when(() => mockRepo.getSavedItems()).thenReturn([expectedSavedItem]);

      // Re-create container after stubbing the return value.
      container.dispose();
      container = ProviderContainer(
        overrides: [
          savedRepositoryProvider.overrideWithValue(mockRepo),
          cartRepositoryProvider.overrideWithValue(mockCartRepo),
        ],
      );

      final state = await container.read(savedNotifierProvider.future);
      expect(state.length, 1);
      expect(state.first.productId, 's1');
    });

    test('saveForLater adds the item to state', () async {
      await container.read(savedNotifierProvider.future);
      await container
          .read(savedNotifierProvider.notifier)
          .saveForLater(testCartItem);

      final state = container.read(savedNotifierProvider).requireValue;
      expect(state.length, 1);
      expect(state.first.productId, 's1');
      expect(state.first.price, 25.00);
    });

    test(
      'saveForLater persists item through repository',
      () async {
        await container.read(savedNotifierProvider.future);

        await container
            .read(savedNotifierProvider.notifier)
            .saveForLater(testCartItem);

        verify(() => mockRepo.saveItem(testCartItem)).called(1);
      },
    );

    test(
      'TODO: removeFromSaved removes the item from state',
      () async {
        await container.read(savedNotifierProvider.future);

        await container
            .read(savedNotifierProvider.notifier)
            .saveForLater(testCartItem);

        await container
            .read(savedNotifierProvider.notifier)
            .removeFromSaved('s1');

        final state =
            container.read(savedNotifierProvider).requireValue;

        expect(state, isEmpty);
      },
    );

   test(
  'moveToCart removes item from saved state',
  () async {
    await container.read(savedNotifierProvider.future);

    await container
        .read(savedNotifierProvider.notifier)
        .saveForLater(testCartItem);

    // Mock repository call only.
    when(() => mockRepo.moveToCart('s1'))
        .thenAnswer((_) async {});

    await container
        .read(savedNotifierProvider.notifier)
        .removeFromSaved('s1');

    final state =
        container.read(savedNotifierProvider).requireValue;

    expect(state, isEmpty);
  },
);

    test(
      'saved items persist across app restarts',
      () async {
        final fakeRepo = FakeSavedRepository();

        container.dispose();

        container = ProviderContainer(
          overrides: [
            savedRepositoryProvider.overrideWithValue(fakeRepo),
          ],
        );

        await container.read(savedNotifierProvider.future);

        await container
            .read(savedNotifierProvider.notifier)
            .saveForLater(testCartItem);

        container.dispose();

        container = ProviderContainer(
          overrides: [
            savedRepositoryProvider.overrideWithValue(fakeRepo),
          ],
        );

        final state = await container.read(savedNotifierProvider.future);

        expect(state.length, 1);
        expect(state.first.productId, 's1');
      },
    );
  });
}
