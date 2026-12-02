import 'dart:async';
import 'dart:convert';

import 'package:avto_market/cart/cart_controller.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryCartStore implements CartStore {
  String? value;
  bool failWrites = false;
  Completer<void>? pendingWrite;
  Completer<String?>? pendingRead;
  final writes = <String>[];

  @override
  Future<String?> read() async =>
      pendingRead == null ? value : await pendingRead!.future;
  @override
  Future<void> write(String next) async {
    if (failWrites) throw StateError('Storage unavailable');
    await pendingWrite?.future;
    await Future<void>.delayed(Duration.zero);
    writes.add(next);
    value = next;
  }
}

void main() {
  CartController cart({CartStore? store}) {
    final controller = CartController(store: store);
    addTearDown(controller.dispose);
    return controller;
  }

  test('rapid cart edits persist one latest snapshot', () async {
    final store = MemoryCartStore();
    final controller = cart(store: store);
    for (var index = 0; index < 20; index++) {
      controller.increment('oil-filter');
    }
    await controller.flush();
    expect(store.writes.length, 1);
    final restored = cart(store: store);
    await restored.load();
    expect(restored.activeLines[1].quantity, 21);
    controller.retrySave();
    await controller.flush();
    expect(store.writes.length, 1);
  });

  test(
    'edits arriving during a write are coalesced and flush waits for them',
    () async {
      final store = MemoryCartStore()..pendingWrite = Completer<void>();
      final controller = cart(store: store);
      controller.increment('oil-filter');
      final pending = controller.flush();
      for (var index = 0; index < 10; index++) {
        controller.increment('oil-filter');
      }
      store.pendingWrite!.complete();
      await pending;
      await controller.flush();
      expect(store.writes.length, 2);
      final restored = cart(store: store);
      await restored.load();
      expect(restored.activeLines[1].quantity, 12);
    },
  );

  test('derived cart lists are reused until an edit and remain immutable', () {
    final controller = cart();
    final original = controller.activeLines;
    expect(identical(original, controller.activeLines), isTrue);
    expect(identical(controller.groups, controller.groups), isTrue);
    expect(() => original.clear(), throwsUnsupportedError);
    controller.increment('oil-filter');
    expect(identical(original, controller.activeLines), isFalse);
    expect(original[1].quantity, 1);
    expect(controller.activeLines[1].quantity, 2);
  });

  test(
    'disposing flushes a pending debounce without notifying listeners',
    () async {
      final store = MemoryCartStore();
      final controller = CartController(store: store);
      var notifications = 0;
      controller.addListener(() => notifications++);
      controller.increment('oil-filter');
      controller.dispose();
      await controller.flush();
      expect(notifications, 1);
      expect(store.writes.length, 1);
    },
  );

  test('seller selection and quantities affect only selected parts', () {
    final controller = cart();
    expect(controller.activeLines.length, 3);
    expect(controller.savedCars.length, 2);
    expect(controller.subtotal, 1255000);
    expect(controller.groups.map((group) => group.lines.length), [2, 1]);

    controller.selectSeller('autoparts', false);
    expect(controller.subtotal, 850000);
    expect(controller.allSelected, isFalse);
    controller.selectItem('oil-filter', true);
    controller.increment('oil-filter');
    expect(controller.subtotal, 1020000);
    expect(controller.selectedQuantity, 3);
    controller.increment('headlight');
    expect(controller.activeLines.last.quantity, 1);
    controller.selectAll(false);
    expect(controller.subtotal, 0);
    expect(controller.anySelected, isFalse);
    expect(controller.savedCars.length, 2);
  });

  test('saved parts keep quantities and are excluded until restored', () {
    final controller = cart();
    controller.increment('brake-pads');
    controller.saveForLater('brake-pads');
    expect(controller.activeLines.length, 2);
    expect(controller.savedLines.single.quantity, 2);
    expect(controller.subtotal, 935000);
    controller.selectAll(true);
    controller.increment('brake-pads');
    expect(controller.savedLines.single.quantity, 2);
    expect(controller.selectedLines.length, 2);
    controller.restore('brake-pads');
    expect(controller.savedLines, isEmpty);
    expect(controller.subtotal, 1575000);
  });

  test('undo removal restores only removed lines and retains later edits', () {
    final controller = cart();
    final removal = controller.removeItem('brake-pads');
    controller.increment('oil-filter');
    controller.selectItem('headlight', false);
    controller.undo(removal);
    expect(controller.activeLines.map((line) => line.id), [
      'brake-pads',
      'oil-filter',
      'headlight',
    ]);
    expect(controller.activeLines[1].quantity, 2);
    expect(controller.activeLines.last.selected, isFalse);
    expect(controller.subtotal, 490000);
    controller.undo(removal);
    expect(controller.activeLines.length, 3);
    final bulk = controller.removeSelected();
    expect(controller.activeLines.single.id, 'headlight');
    controller.undo(bulk);
    expect(controller.activeLines.length, 3);
    expect(controller.subtotal, 490000);
  });

  test('empty cart and removed vehicles survive relaunch', () async {
    final store = MemoryCartStore();
    final first = cart(store: store);
    await first.load();
    first.removeSelected();
    first.removeCar('cobalt');
    await first.flush();
    final second = cart(store: store);
    await second.load();
    expect(second.loaded, isTrue);
    expect(second.activeLines, isEmpty);
    expect(second.savedCars.single.id, 'kia-k5');
    expect(second.subtotal, 0);
  });

  test(
    'restoration validates quantities, duplicates, saved flags and vehicle ids',
    () async {
      final store = MemoryCartStore()
        ..value = jsonEncode({
          'version': 1,
          'items': [
            {'id': 'headlight', 'quantity': 400},
            {'id': 'headlight', 'quantity': 2},
            {
              'id': 'oil-filter',
              'quantity': -8,
              'saved': true,
              'selected': true,
            },
            {'id': 'unknown', 'quantity': 1},
          ],
          'cars': ['cobalt', 'unknown'],
        });
      final controller = cart(store: store);
      await controller.load();
      expect(controller.activeLines.single.quantity, 1);
      expect(controller.savedLines.single.quantity, 1);
      expect(controller.savedLines.single.selected, isFalse);
      expect(controller.subtotal, 850000);
      expect(controller.savedCars.single.id, 'cobalt');
    },
  );

  test('corrupt storage does not crash or discard default inventory', () async {
    final controller = cart(store: MemoryCartStore()..value = '{bad-json');
    await controller.load();
    expect(controller.loaded, isTrue);
    expect(controller.storageError, isTrue);
    expect(controller.subtotal, 1255000);
  });

  test('late loading cannot replace a newer user edit', () async {
    final store = MemoryCartStore()..pendingRead = Completer<String?>();
    final controller = cart(store: store);
    final load = controller.load();
    controller.increment('oil-filter');
    store.pendingRead!.complete(
      jsonEncode({'version': 1, 'items': [], 'cars': []}),
    );
    await load;
    await controller.flush();
    expect(controller.activeLines[1].quantity, 2);
    expect(controller.subtotal, 1340000);
  });

  test(
    'persistence reports failures and retry writes the current state',
    () async {
      final store = MemoryCartStore()..failWrites = true;
      final controller = cart(store: store);
      await controller.load();
      controller.increment('oil-filter');
      await controller.flush();
      expect(controller.storageError, isTrue);
      store.failWrites = false;
      controller.retrySave();
      controller.increment('brake-pads');
      await controller.flush();
      expect(controller.storageError, isFalse);
      final restored = cart(store: store);
      await restored.load();
      expect(restored.subtotal, 1660000);
    },
  );
}
