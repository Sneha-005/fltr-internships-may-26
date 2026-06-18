import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:flutter_shop/features/cart/data/cart_repository.dart';
import 'package:flutter_shop/features/cart/data/cart_state.dart';
import 'package:flutter_shop/features/cart/data/models/cart_item.dart';
import 'package:flutter_shop/features/cart/providers/cart_providers.dart';

class MockCartRepository extends Mock implements CartRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(const CartState());
  });

  late ProviderContainer container;
  late MockCartRepository mockRepo;

  const testItem = CartItem(
    productId: 'p1',
    name: 'Test Headphones',
    price: 10.00,
    imageUrl: 'https://example.com/img.jpg',
  );

  const testItem2 = CartItem(
    productId: 'p2',
    name: 'Test Keyboard',
    price: 20.00,
    imageUrl: 'https://example.com/img2.jpg',
  );

  setUp(() {
    mockRepo = MockCartRepository();
    when(() => mockRepo.loadCart()).thenReturn(const CartState());
    when(() => mockRepo.persistCart(any())).thenAnswer((_) async {});

    container = ProviderContainer(
      overrides: [cartRepositoryProvider.overrideWithValue(mockRepo)],
    );
  });

  tearDown(() => container.dispose());

  group('CartNotifier', () {
    test('initial state is empty', () async {
      final state = await container.read(cartNotifierProvider.future);
      expect(state.items, isEmpty);
      expect(state.total, 0.0);
    });

    test('addItem adds a new product to the cart', () async {
      await container.read(cartNotifierProvider.future);
      await container.read(cartNotifierProvider.notifier).addItem(testItem);

      final state = container.read(cartNotifierProvider).requireValue;
      expect(state.items.length, 1);
      expect(state.items.first.productId, 'p1');
      expect(state.items.first.quantity, 1);
    });

    test(
      'addItem with an existing productId increases quantity, not count',
      () async {
        await container.read(cartNotifierProvider.future);
        await container.read(cartNotifierProvider.notifier).addItem(testItem);
        await container.read(cartNotifierProvider.notifier).addItem(testItem);

        final state = container.read(cartNotifierProvider).requireValue;
        expect(state.items.length, 1);
        expect(state.items.first.quantity, 2);
      },
    );

    test('removeItem removes the item from the cart', () async {
      await container.read(cartNotifierProvider.future);
      await container.read(cartNotifierProvider.notifier).addItem(testItem);
      await container.read(cartNotifierProvider.notifier).removeItem('p1');

      final state = container.read(cartNotifierProvider).requireValue;
      expect(state.items, isEmpty);
    });

    test('addItem updates total correctly for new items', () async {
      await container.read(cartNotifierProvider.future);
      await container.read(cartNotifierProvider.notifier).addItem(testItem);
      await container.read(cartNotifierProvider.notifier).addItem(testItem2);

      final state = container.read(cartNotifierProvider).requireValue;
      expect(state.total, closeTo(30.0, 0.01));
    });

    test(
      'rapid incrementQuantity calls should result in the correct quantity',
      () async {
        await container.read(cartNotifierProvider.future);
        final notifier = container.read(cartNotifierProvider.notifier);
        await notifier.addItem(testItem);

        // Call three increments concurrently to simulate rapid taps.
        await Future.wait([
          notifier.incrementQuantity('p1'),
          notifier.incrementQuantity('p1'),
          notifier.incrementQuantity('p1'),
        ]);

        final state = container.read(cartNotifierProvider).requireValue;
        expect(state.items.first.quantity, 4);
      },
    );

    test(
      'TODO: total should reflect quantity after incrementQuantity',
      () async {
        await container.read(cartNotifierProvider.future);

        final notifier = container.read(cartNotifierProvider.notifier);

        await notifier.addItem(testItem);
        await notifier.incrementQuantity('p1');
        await notifier.incrementQuantity('p1');

        final state = container.read(cartNotifierProvider).requireValue;

        expect(state.items.first.quantity, 3);
        expect(state.total, closeTo(30.0, 0.01));
      },
    );

    test(
      'TODO: total should not go negative after incrementing then removing',
      () async {
        await container.read(cartNotifierProvider.future);

        final notifier = container.read(cartNotifierProvider.notifier);

        await notifier.addItem(testItem);
        await notifier.incrementQuantity('p1');
        await notifier.incrementQuantity('p1');

        await notifier.removeItem('p1');

        final state = container.read(cartNotifierProvider).requireValue;

        expect(state.items, isEmpty);
        expect(state.total, 0.0);
      },
    );

   test(
      'incrementQuantity persists updated cart',
      () async {
        await container.read(cartNotifierProvider.future);

        final notifier = container.read(cartNotifierProvider.notifier);

        await notifier.addItem(testItem);
        await notifier.incrementQuantity('p1');

        verify(
          () => mockRepo.persistCart(
            any(
              that: predicate<CartState>(
                (cart) =>
                    cart.items.length == 1 &&
                    cart.items.first.productId == 'p1' &&
                    cart.items.first.quantity == 2,
              ),
            ),
          ),
        ).called(greaterThanOrEqualTo(1));
      },
    );
  });
}
