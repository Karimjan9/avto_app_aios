import 'package:material_ui/material_ui.dart';

import '../cart/cart_controller.dart';
import '../l10n/app_strings.dart';
import '../widgets/chat_photo.dart';
import '../widgets/glass_surface.dart';

const _ink = Color(0xFF171C22);
const _muted = Color(0xFF666B76);

class CartSection extends StatefulWidget {
  const CartSection({
    super.key,
    required this.controller,
    required this.onBrowse,
    required this.onProductChat,
    required this.onCarChat,
  });

  final CartController controller;
  final VoidCallback onBrowse;
  final ValueChanged<CartLine> onProductChat;
  final ValueChanged<CartSavedCar> onCarChat;

  @override
  State<CartSection> createState() => _CartSectionState();
}

class _CartSectionState extends State<CartSection> {
  final _scroll = ScrollController();
  bool _cars = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _tab(bool cars) {
    if (_cars == cars) return;
    setState(() => _cars = cars);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _remove(CartRemoval removal) {
    if (removal.isEmpty) return;
    _notice(AppText.cartRemoved, () => widget.controller.undo(removal));
  }

  void _notice(AppText label, VoidCallback undo) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(context.tr(label)),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: context.tr(AppText.undo),
          onPressed: undo,
        ),
      ),
    );
  }

  void _checkout() {
    if (!widget.controller.anySelected) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CartReviewPage(
          controller: widget.controller,
          onProductChat: widget.onProductChat,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final cart = widget.controller;
      if (!cart.loaded) {
        return const Center(child: CircularProgressIndicator(color: _muted));
      }
      final header = <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 14, 6, 14),
          child: Text(
            context.tr(AppText.basket),
            style: const TextStyle(
              fontSize: 34,
              height: 1.12,
              letterSpacing: -1.1,
              color: _ink,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        _CartTabs(
          cars: _cars,
          partCount: cart.activeLines.length,
          carCount: cart.savedCars.length,
          onChanged: _tab,
        ),
        const SizedBox(height: 12),
      ];
      final body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (cart.storageError) ...[
            GlassSurface(
              radius: 16,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: _muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr(AppText.cartStorageError),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    TextButton(
                      onPressed: cart.retrySave,
                      child: Text(context.tr(AppText.retry)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_cars) ..._vehicles(context, cart) else ..._parts(context, cart),
        ],
      );
      final summary = !_cars && cart.activeLines.isNotEmpty
          ? Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 10),
              child: _CartSummary(cart: cart, onCheckout: _checkout),
            )
          : null;
      return LayoutBuilder(
        builder: (context, bounds) {
          // Large text on short displays needs one scrollable page rather than
          // a fixed header/footer consuming the entire content viewport.
          final scrollEverything =
              bounds.maxHeight < 500 ||
              (bounds.maxHeight < 650 &&
                  MediaQuery.textScalerOf(context).scale(14) > 18);
          final scroll = SingleChildScrollView(
            key: ValueKey(_cars ? 'cart-cars-scroll' : 'cart-parts-scroll'),
            controller: _scroll,
            padding: const EdgeInsets.only(bottom: 12),
            child: scrollEverything
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [...header, body, ?summary],
                  )
                : body,
          );
          if (scrollEverything) return scroll;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...header,
              Expanded(child: scroll),
              ?summary,
            ],
          );
        },
      );
    },
  );

  List<Widget> _parts(BuildContext context, CartController cart) => [
    if (cart.activeLines.isNotEmpty) ...[
      GlassSurface(
        radius: 17,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(2, 2, 6, 2),
          child: Row(
            children: [
              _CartCheck(
                key: const ValueKey('cart-select-all'),
                value: cart.allSelected
                    ? true
                    : cart.anySelected
                    ? null
                    : false,
                label: context.tr(AppText.selectAll),
                onChanged: () => cart.selectAll(!cart.allSelected),
              ),
              Expanded(
                child: Text(
                  context.tr(AppText.selectAll),
                  style: const TextStyle(fontSize: 13, color: _ink),
                ),
              ),
              IconButton(
                key: const ValueKey('cart-remove-selected'),
                tooltip: context.tr(AppText.deleteSelected),
                onPressed: cart.anySelected
                    ? () => _remove(cart.removeSelected())
                    : null,
                icon: const Icon(Icons.delete_outline_rounded, size: 22),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      for (final group in cart.groups) ...[
        _SellerCard(
          group: group,
          cart: cart,
          onChat: () => widget.onProductChat(group.lines.first),
          onRemove: (line) => _remove(cart.removeItem(line.id)),
          onSave: (line) {
            cart.saveForLater(line.id);
            _notice(AppText.cartSaved, () => cart.restore(line.id));
          },
        ),
        const SizedBox(height: 12),
      ],
    ] else
      _CartEmpty(
        title: AppText.emptyBasket,
        subtitle: AppText.selectedItems,
        onBrowse: widget.onBrowse,
      ),
    if (cart.savedLines.isNotEmpty) ...[
      _SavedParts(
        cart: cart,
        onRemove: (line) => _remove(cart.removeItem(line.id)),
      ),
      const SizedBox(height: 12),
    ],
    GlassSurface(
      radius: 17,
      child: InkWell(
        key: const ValueKey('cart-saved-cars'),
        borderRadius: BorderRadius.circular(17),
        onTap: () => _tab(true),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              const Icon(Icons.directions_car_outlined, size: 25, color: _ink),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${context.tr(AppText.savedCars)} · ${cart.savedCars.length}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right_rounded, color: _ink),
            ],
          ),
        ),
      ),
    ),
  ];

  List<Widget> _vehicles(BuildContext context, CartController cart) => [
    if (cart.savedCars.isEmpty)
      _CartEmpty(
        title: AppText.emptySavedCars,
        subtitle: AppText.savedCarsHint,
        onBrowse: widget.onBrowse,
      ),
    for (final car in cart.savedCars) ...[
      GlassSurface(
        radius: 22,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, bounds) => ChatPhoto(
                  source: car.image,
                  width: bounds.maxWidth,
                  height: bounds.maxWidth * .57,
                  radius: 15,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr(car.title),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                  ),
                  IconButton(
                    key: ValueKey('cart-remove-car-${car.id}'),
                    tooltip: context.tr(AppText.deleteItem),
                    onPressed: () {
                      cart.removeCar(car.id);
                      _notice(AppText.cartRemoved, () => cart.restoreCar(car));
                    },
                    icon: const Icon(
                      Icons.bookmark_remove_outlined,
                      color: _muted,
                    ),
                  ),
                ],
              ),
              Text(
                cartMoney(car.price, context.appLanguage),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${context.tr(AppText.seller)}: ${car.seller}',
                style: const TextStyle(fontSize: 13, color: _muted),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: ValueKey('cart-car-chat-${car.id}'),
                onPressed: () => widget.onCarChat(car),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 19),
                label: Text(context.tr(AppText.writeSeller)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _ink,
                  minimumSize: const Size(0, 46),
                  side: const BorderSide(color: Color(0xFFCFD3DD)),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),
    ],
  ];
}

class _CartTabs extends StatelessWidget {
  const _CartTabs({
    required this.cars,
    required this.partCount,
    required this.carCount,
    required this.onChanged,
  });
  final bool cars;
  final int partCount, carCount;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => GlassSurface(
    radius: 21,
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (final car in [false, true])
            Expanded(
              child: Semantics(
                selected: car == cars,
                child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  decoration: BoxDecoration(
                    color: car == cars
                        ? Colors.white.withValues(alpha: .78)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: car == cars ? Colors.white : Colors.transparent,
                    ),
                    boxShadow: car == cars
                        ? const [
                            BoxShadow(
                              color: Color(0x12636B7E),
                              blurRadius: 9,
                              offset: Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: TextButton(
                    key: ValueKey(car ? 'cart-tab-cars' : 'cart-tab-parts'),
                    onPressed: () => onChanged(car),
                    style: TextButton.styleFrom(
                      foregroundColor: _ink,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 12,
                      ),
                      minimumSize: const Size(0, 46),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            context.tr(car ? AppText.cars : AppText.parts),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.2,
                              fontWeight: car == cars
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE4E6ED),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${car ? carCount : partCount}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _SellerCard extends StatelessWidget {
  const _SellerCard({
    required this.group,
    required this.cart,
    required this.onChat,
    required this.onRemove,
    required this.onSave,
  });
  final CartGroup group;
  final CartController cart;
  final VoidCallback onChat;
  final ValueChanged<CartLine> onRemove, onSave;

  @override
  Widget build(BuildContext context) => GlassSurface(
    radius: 22,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(4, 5, 7, 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: Row(
              children: [
                _CartCheck(
                  key: ValueKey('cart-seller-${group.seller.id}'),
                  value: group.allSelected
                      ? true
                      : group.anySelected
                      ? null
                      : false,
                  label: _sellerName(context, group.seller),
                  onChanged: () =>
                      cart.selectSeller(group.seller.id, !group.allSelected),
                ),
                Icon(
                  group.seller.isPrivate
                      ? Icons.person_outline_rounded
                      : Icons.storefront_outlined,
                  size: 20,
                  color: _ink,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: _sellerName(context, group.seller),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if (group.seller.isPrivate)
                          TextSpan(
                            text: ' · ${context.tr(AppText.privateSeller)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w400,
                              color: _muted,
                            ),
                          ),
                      ],
                    ),
                    style: const TextStyle(
                      fontSize: 14,
                      color: _ink,
                      height: 1.25,
                    ),
                  ),
                ),
                const SizedBox(width: 3),
                if (MediaQuery.sizeOf(context).width >= 360 &&
                    MediaQuery.textScalerOf(context).scale(14) < 18)
                  GlassSurface(
                    radius: 12,
                    child: TextButton.icon(
                      key: ValueKey('cart-seller-chat-${group.seller.id}'),
                      onPressed: onChat,
                      style: TextButton.styleFrom(
                        foregroundColor: _ink,
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 7,
                        ),
                      ),
                      icon: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 18,
                      ),
                      label: Text(
                        context.tr(AppText.chat),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  )
                else
                  IconButton(
                    key: ValueKey('cart-seller-chat-${group.seller.id}'),
                    tooltip:
                        '${context.tr(AppText.chat)} · ${_sellerName(context, group.seller)}',
                    onPressed: onChat,
                    icon: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 21,
                      color: _ink,
                    ),
                  ),
              ],
            ),
          ),
          for (var index = 0; index < group.lines.length; index++) ...[
            if (index != 0)
              const Padding(
                padding: EdgeInsets.only(left: 14, right: 7),
                child: Divider(height: 1, color: Color(0xFFD8DCE5)),
              ),
            _CartProductTile(
              line: group.lines[index],
              seller: group.seller,
              cart: cart,
              onRemove: () => onRemove(group.lines[index]),
              onSave: () => onSave(group.lines[index]),
            ),
          ],
        ],
      ),
    ),
  );
}

String _sellerName(BuildContext context, CartSeller seller) =>
    seller.id == 'aziz' ? context.tr(AppText.azizName) : seller.name;

class _CartProductTile extends StatelessWidget {
  const _CartProductTile({
    required this.line,
    required this.seller,
    required this.cart,
    required this.onRemove,
    required this.onSave,
  });
  final CartLine line;
  final CartSeller seller;
  final CartController cart;
  final VoidCallback onRemove, onSave;

  @override
  Widget build(BuildContext context) => Padding(
    key: ValueKey('cart-item-${line.id}'),
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: LayoutBuilder(
      builder: (context, bounds) {
        final compact = bounds.maxWidth < 330;
        final photoSize = compact
            ? 68.0
            : bounds.maxWidth < 370
            ? 76.0
            : 86.0;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _CartCheck(
              key: ValueKey('cart-select-${line.id}'),
              value: line.selected,
              label: context.tr(line.product.title),
              onChanged: () => cart.selectItem(line.id, !line.selected),
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ChatPhoto(
                    source: line.product.image,
                    width: photoSize,
                    height: photoSize + 10,
                    radius: 12,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              context.tr(line.product.title),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: _ink,
                                height: 1.2,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE6E8EF),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                context.tr(line.product.condition),
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF333842),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          context.tr(line.product.subtitle),
                          style: const TextStyle(
                            fontSize: 11,
                            color: _muted,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${context.tr(AppText.seller)}: ${_sellerName(context, seller)}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: _muted,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Wrap(
                          spacing: 8,
                          runSpacing: 5,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              cartMoney(line.total, context.appLanguage),
                              style: const TextStyle(
                                fontSize: 15,
                                height: 1.2,
                                fontWeight: FontWeight.w800,
                                color: _ink,
                              ),
                            ),
                            if (line.product.maxQuantity > 1)
                              _QuantityControl(line: line, cart: cart)
                            else
                              Text(
                                '${line.quantity} ${context.tr(AppText.cartUnit)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: _muted,
                                ),
                              ),
                          ],
                        ),
                        if (line.product.isSet)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '${line.quantity} ${context.tr(AppText.cartSet)}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: _muted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: compact ? 32 : 36,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: ValueKey('cart-save-${line.id}'),
                    tooltip: context.tr(AppText.saveForLater),
                    onPressed: onSave,
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.bookmark_border_rounded,
                      size: 21,
                      color: _ink,
                    ),
                  ),
                  IconButton(
                    key: ValueKey('cart-remove-${line.id}'),
                    tooltip: context.tr(AppText.deleteItem),
                    onPressed: onRemove,
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 21,
                      color: _ink,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _QuantityControl extends StatelessWidget {
  const _QuantityControl({required this.line, required this.cart});
  final CartLine line;
  final CartController cart;

  @override
  Widget build(BuildContext context) => GlassSurface(
    radius: 12,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 34,
          height: 36,
          child: IconButton(
            key: ValueKey('cart-minus-${line.id}'),
            tooltip: context.tr(AppText.decreaseQuantity),
            onPressed: line.quantity > 1 ? () => cart.decrement(line.id) : null,
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.remove_rounded, size: 18),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Text(
            '${line.quantity}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
        ),
        SizedBox(
          width: 34,
          height: 36,
          child: IconButton(
            key: ValueKey('cart-plus-${line.id}'),
            tooltip: context.tr(AppText.increaseQuantity),
            onPressed: line.quantity < line.product.maxQuantity
                ? () => cart.increment(line.id)
                : null,
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.add_rounded, size: 18),
          ),
        ),
      ],
    ),
  );
}

class _CartCheck extends StatelessWidget {
  const _CartCheck({
    super.key,
    required this.value,
    required this.label,
    required this.onChanged,
  });
  final bool? value;
  final String label;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 38,
    height: 44,
    child: Checkbox(
      semanticLabel: label,
      value: value,
      tristate: true,
      onChanged: (_) => onChanged(),
      checkColor: Colors.white,
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? const Color(0xFF2B3038)
            : Colors.transparent,
      ),
      side: const BorderSide(color: Color(0xFF858C98), width: 1.3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
    ),
  );
}

class _CartSummary extends StatelessWidget {
  const _CartSummary({required this.cart, required this.onCheckout});
  final CartController cart;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) => GlassSurface(
    radius: 20,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, bounds) {
              final label = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${context.tr(AppText.cartItems)} · ${cart.selectedQuantity}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    context.tr(AppText.deliveryAtCheckout),
                    style: const TextStyle(fontSize: 10, color: _muted),
                  ),
                ],
              );
              final total = Text(
                cartMoney(cart.subtotal, context.appLanguage),
                key: const ValueKey('cart-subtotal'),
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                  letterSpacing: -.4,
                ),
              );
              if (bounds.maxWidth < 320 ||
                  MediaQuery.textScalerOf(context).scale(13) > 17) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [label, const SizedBox(height: 7), total],
                );
              }
              return Row(
                children: [
                  Expanded(child: label),
                  const SizedBox(width: 10),
                  Flexible(child: total),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          FilledButton(
            key: const ValueKey('cart-checkout'),
            onPressed: cart.anySelected ? onCheckout : null,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF292F37),
              foregroundColor: Colors.white,
              disabledBackgroundColor: const Color(0xFFD8DCE4),
              disabledForegroundColor: _muted,
              minimumSize: const Size(0, 46),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              context.tr(AppText.checkout),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          if (!cart.anySelected)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Text(
                context.tr(AppText.cartSelectHint),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: _muted),
              ),
            ),
        ],
      ),
    ),
  );
}

class _SavedParts extends StatelessWidget {
  const _SavedParts({required this.cart, required this.onRemove});
  final CartController cart;
  final ValueChanged<CartLine> onRemove;

  @override
  Widget build(BuildContext context) => GlassSurface(
    radius: 20,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${context.tr(AppText.savedForLater)} · ${cart.savedLines.length}',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          for (final line in cart.savedLines) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                ChatPhoto(
                  source: line.product.image,
                  width: 54,
                  height: 54,
                  radius: 10,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(line.product.title),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        cartMoney(line.total, context.appLanguage),
                        style: const TextStyle(fontSize: 12, color: _muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.tr(AppText.deleteItem),
                  onPressed: () => onRemove(line),
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: ValueKey('cart-restore-${line.id}'),
                onPressed: () => cart.restore(line.id),
                icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                label: Text(context.tr(AppText.moveToCart)),
                style: TextButton.styleFrom(foregroundColor: _ink),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _CartEmpty extends StatelessWidget {
  const _CartEmpty({
    required this.title,
    required this.subtitle,
    required this.onBrowse,
  });
  final AppText title, subtitle;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 18),
    child: Column(
      children: [
        const Icon(
          Icons.shopping_basket_outlined,
          size: 58,
          color: Color(0xFF9CA3B0),
        ),
        const SizedBox(height: 16),
        Text(
          context.tr(title),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
        const SizedBox(height: 9),
        Text(
          context.tr(subtitle),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, height: 1.4, color: _muted),
        ),
        const SizedBox(height: 18),
        OutlinedButton(
          onPressed: onBrowse,
          style: OutlinedButton.styleFrom(foregroundColor: _ink),
          child: Text(context.tr(AppText.continueShopping)),
        ),
      ],
    ),
  );
}

class CartReviewPage extends StatelessWidget {
  const CartReviewPage({
    super.key,
    required this.controller,
    required this.onProductChat,
  });
  final CartController controller;
  final ValueChanged<CartLine> onProductChat;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF0F2F7),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 8, 16, 10),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: context.tr(AppText.back),
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 22,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          context.tr(AppText.cartReview),
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            color: _ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          context.tr(AppText.cartReviewHint),
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: _muted,
                          ),
                        ),
                        const SizedBox(height: 18),
                        for (final group in controller.groups.where(
                          (group) => group.anySelected,
                        )) ...[
                          GlassSurface(
                            radius: 20,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    _sellerName(context, group.seller),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: _ink,
                                    ),
                                  ),
                                  for (final line in group.lines.where(
                                    (line) => line.selected,
                                  )) ...[
                                    const SizedBox(height: 14),
                                    InkWell(
                                      key: ValueKey(
                                        'cart-review-item-${line.id}',
                                      ),
                                      onTap: () => onProductChat(line),
                                      child: Row(
                                        children: [
                                          ChatPhoto(
                                            source: line.product.image,
                                            width: 56,
                                            height: 56,
                                            radius: 10,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  context.tr(
                                                    line.product.title,
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  '${line.quantity} × ${cartMoney(line.product.price, context.appLanguage)}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: _muted,
                                                  ),
                                                ),
                                                Text(
                                                  cartMoney(
                                                    line.total,
                                                    context.appLanguage,
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 14),
                                  OutlinedButton.icon(
                                    key: ValueKey(
                                      'cart-review-chat-${group.seller.id}',
                                    ),
                                    onPressed: () => onProductChat(
                                      group.lines.firstWhere(
                                        (line) => line.selected,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      context.tr(AppText.writeSeller),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: _ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        GlassSurface(
                          radius: 20,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  context.tr(AppText.cartMerchandiseTotal),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: _muted,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  cartMoney(
                                    controller.subtotal,
                                    context.appLanguage,
                                  ),
                                  key: const ValueKey('cart-review-subtotal'),
                                  style: const TextStyle(
                                    fontSize: 25,
                                    fontWeight: FontWeight.w800,
                                    color: _ink,
                                  ),
                                ),
                                const Divider(
                                  height: 22,
                                  color: Color(0xFFD8DCE5),
                                ),
                                Text(
                                  '${context.tr(AppText.cartDelivery)} · ${context.tr(AppText.cartDeliveryAgreed)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: _muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: _ink,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.all(14),
                    ),
                    child: Text(context.tr(AppText.cartReturn)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
