import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/cart_repository.dart';
import '../data/cart_state.dart';
import '../data/models/cart_item.dart';

final cartNotifierProvider = AsyncNotifierProvider<CartNotifier, CartState>(
  CartNotifier.new,
);

class CartNotifier extends AsyncNotifier<CartState> {
  late CartRepository _cartRepository;
  // Serializes mutations to avoid race conditions when multiple callers
  // invoke mutating methods in rapid succession.
  Future<void> _pending = Future.value();

  @override
  Future<CartState> build() async {
    _cartRepository = ref.read(cartRepositoryProvider);
    return _cartRepository.loadCart();
  }

  Future<void> addItem(CartItem item) async {
    _pending = _pending.then((_) async {
      final current = state.requireValue;
      final existingIndex = current.items.indexWhere(
        (i) => i.productId == item.productId,
      );

      final List<CartItem> updatedItems;
      if (existingIndex >= 0) {
        updatedItems = [...current.items];
        updatedItems[existingIndex] = updatedItems[existingIndex].copyWith(
          quantity: updatedItems[existingIndex].quantity + 1,
        );
      } else {
        updatedItems = [...current.items, item];
      }

      final nextTotal = updatedItems.fold<double>(
        0.0,
        (s, i) => s + i.price * i.quantity,
      );
      final next = current.copyWith(items: updatedItems, total: nextTotal);

      state = AsyncData(next);
      await _cartRepository.persistCart(next);
    });
    await _pending;
  }

  Future<void> removeItem(String productId) async {
    _pending = _pending.then((_) async {
      final current = state.requireValue;
      final item = current.items.firstWhere((i) => i.productId == productId);
      final updatedItems =
          current.items.where((i) => i.productId != productId).toList();
      final nextTotal = updatedItems.fold<double>(
        0.0,
        (s, i) => s + i.price * i.quantity,
      );
      final next = current.copyWith(items: updatedItems, total: nextTotal);

      state = AsyncData(next);
      await _cartRepository.persistCart(next);
    });
    await _pending;
  }

  Future<void> incrementQuantity(String productId) async {
    _pending = _pending.then((_) async {
      final current = state.requireValue;
      final item = current.items.firstWhere((i) => i.productId == productId);

      final updatedItems =
          current.items
              .map(
                (i) =>
                    i.productId == productId
                        ? i.copyWith(quantity: i.quantity + 1)
                        : i,
              )
              .toList();
      final nextTotal = updatedItems.fold<double>(
        0.0,
        (s, i) => s + i.price * i.quantity,
      );

      final next = current.copyWith(items: updatedItems, total: nextTotal);
      state = AsyncData(next);
      await _cartRepository.persistCart(next);
    });
    await _pending;
  }

  Future<void> decrementQuantity(String productId) async {
    _pending = _pending.then((_) async {
      final current = state.requireValue;
      final item = current.items.firstWhere((i) => i.productId == productId);

      if (item.quantity <= 1) {
        // reuse removeItem which handles persistence
        await removeItem(productId);
        return;
      }

      final updatedItems =
          current.items
              .map(
                (i) =>
                    i.productId == productId
                        ? i.copyWith(quantity: i.quantity - 1)
                        : i,
              )
              .toList();
      final nextTotal = updatedItems.fold<double>(
        0.0,
        (s, i) => s + i.price * i.quantity,
      );

      final next = current.copyWith(items: updatedItems, total: nextTotal);
      state = AsyncData(next);
      await _cartRepository.persistCart(next);
    });
    await _pending;
  }
}
