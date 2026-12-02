import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../commerce/order_controller.dart';
import '../commerce/order_models.dart';
import '../commerce/order_text.dart';
import '../marketplace_api.dart';
import '../widgets/glass_surface.dart';

const _ink = Color(0xFF171C22);
const _muted = Color(0xFF666B76);
const _background = Color(0xFFF0F1F6);

class LiveCartSection extends StatefulWidget {
  const LiveCartSection({
    super.key,
    required this.controller,
    required this.ensureAuthenticated,
    required this.onBrowse,
    required this.onProductChat,
  });
  final LiveCartController controller;
  final Future<bool> Function() ensureAuthenticated;
  final VoidCallback onBrowse;
  final ValueChanged<Listing> onProductChat;
  @override
  State<LiveCartSection> createState() => _LiveCartSectionState();
}

class _LiveCartSectionState extends State<LiveCartSection> {
  Object? _error;
  bool _opening = false;
  Future<void> _checkout(LiveCartGroup group) async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      if (!await widget.ensureAuthenticated() || !mounted) return;
      await widget.controller.restorePending();
      if (!mounted) return;
      if (widget.controller.hasPending) {
        setState(() {});
        return;
      }
      final review = await widget.controller.review(group.key);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => LiveCheckoutPage(
            controller: widget.controller,
            review: review,
            ensureAuthenticated: widget.ensureAuthenticated,
          ),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _orders() async {
    if (!await widget.ensureAuthenticated() || !mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => LiveOrdersPage(
          controller: widget.controller,
          ensureAuthenticated: widget.ensureAuthenticated,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final cart = widget.controller;
      if (!cart.loaded) return const Center(child: CircularProgressIndicator());
      return ListView(
        key: const ValueKey('live-cart-scroll'),
        padding: const EdgeInsets.fromLTRB(2, 12, 2, 24),
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                context.ot(OrderText.cart),
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
              TextButton.icon(
                onPressed: _orders,
                icon: const Icon(Icons.receipt_long_outlined),
                label: Text(context.ot(OrderText.orders)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (cart.storageError)
            _Notice(
              text: context.ot(OrderText.storage),
              action: context.ot(OrderText.retry),
              onAction: cart.retrySave,
            ),
          if (_error != null)
            _Notice(
              text: context.orderError(_error!),
              action: context.ot(OrderText.refresh),
              onAction: () => setState(() => _error = null),
            ),
          if (cart.hasPending)
            _PendingOrder(
              controller: cart,
              onOrder: (order) => _showOrder(context, cart, order),
            ),
          if (cart.lines.isEmpty)
            _EmptyState(
              icon: Icons.shopping_cart_outlined,
              title: context.ot(OrderText.empty),
              text: context.ot(OrderText.emptyHint),
              button: context.ot(OrderText.browse),
              onPressed: widget.onBrowse,
            ),
          if (cart.groups.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                context.ot(OrderText.eachSeller),
                style: const TextStyle(color: _muted),
              ),
            ),
          for (final group in cart.groups)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: GlassSurface(
                radius: 24,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.storefront_outlined,
                            size: 23,
                            color: _ink,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              group.sellerName?.trim().isNotEmpty == true
                                  ? group.sellerName!
                                  : '${context.ot(OrderText.seller)} #${group.lines.first.listing.businessId}',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      for (final line in group.lines)
                        _CartItem(
                          line: line,
                          controller: cart,
                          onChat: () => widget.onProductChat(line.listing),
                        ),
                      const Divider(height: 22),
                      Text(
                        '${context.ot(OrderText.selected)}: ${group.selected.length}',
                        style: const TextStyle(color: _muted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        orderMoney(group.selectedTotal, group.currency),
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _PrimaryButton(
                        key: ValueKey('checkout-${group.key}'),
                        label: context.ot(OrderText.checkout),
                        busy: _opening || cart.checking,
                        onPressed:
                            group.selected.isEmpty ||
                                cart.submitting ||
                                cart.hasPending ||
                                _opening
                            ? null
                            : () => _checkout(group),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _CartItem extends StatelessWidget {
  const _CartItem({
    required this.line,
    required this.controller,
    required this.onChat,
  });
  final LiveCartLine line;
  final LiveCartController controller;
  final VoidCallback onChat;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 32,
              height: 44,
              child: Checkbox(
                value: line.selected,
                onChanged: (value) => controller.select(line.id, value == true),
              ),
            ),
            _ProductImage(listing: line.listing, size: 64),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.listing.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    orderMoney(
                      moneyMinor(line.listing.price),
                      line.listing.currency,
                    ),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (line.listing.city.isNotEmpty)
                    Text(
                      line.listing.city,
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  if (line.listing.stockQuantity != null)
                    Text(
                      '${context.ot(OrderText.stock)}: ${line.listing.stockQuantity}',
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: context.ot(OrderText.decrease),
                  onPressed: line.quantity <= 1
                      ? null
                      : () => controller.quantity(line.id, line.quantity - 1),
                  icon: const Icon(Icons.remove, size: 19),
                ),
                Text(
                  '${line.quantity}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                IconButton(
                  tooltip: context.ot(OrderText.increase),
                  onPressed:
                      line.quantity >= 1000 ||
                          line.quantity >= (line.listing.stockQuantity ?? 0)
                      ? null
                      : () => controller.quantity(line.id, line.quantity + 1),
                  icon: const Icon(Icons.add, size: 19),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: context.ot(OrderText.contactSeller),
                  onPressed: onChat,
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 21),
                ),
                IconButton(
                  tooltip: context.ot(OrderText.remove),
                  onPressed: () => controller.remove(line.id),
                  icon: const Icon(Icons.delete_outline_rounded, size: 22),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  );
}

class LiveCheckoutPage extends StatefulWidget {
  const LiveCheckoutPage({
    super.key,
    required this.controller,
    required this.review,
    required this.ensureAuthenticated,
  });
  final LiveCartController controller;
  final OrderReview review;
  final Future<bool> Function() ensureAuthenticated;
  @override
  State<LiveCheckoutPage> createState() => _LiveCheckoutPageState();
}

class _LiveCheckoutPageState extends State<LiveCheckoutPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  late OrderReview _review = widget.review;
  late String _fulfillment = _review.deliveryAvailable ? 'delivery' : 'pickup';
  late final int? _userId = widget.controller.api.userId;
  Object? _error;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _name.text = widget.controller.api.userName ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await widget.ensureAuthenticated() || !mounted) return;
      if (widget.controller.api.userId != _userId) {
        throw const OrderFlowException('session');
      }
      final order = await widget.controller.submit(
        _review,
        OrderDelivery(
          fulfillment: _fulfillment,
          recipientName: _name.text,
          contactPhone: _phone.text,
          address: _address.text,
        ),
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement<void, void>(
        MaterialPageRoute(
          builder: (_) => LiveOrderPage(
            controller: widget.controller,
            order: order,
            justCreated: true,
          ),
        ),
      );
    } on OrderReviewChanged catch (error) {
      if (mounted) {
        setState(() {
          _review = error.review;
          if (_fulfillment == 'delivery' && !_review.deliveryAvailable) {
            _fulfillment = 'pickup';
          }
          if (_fulfillment == 'pickup' &&
              !_review.pickupAvailable &&
              _review.deliveryAvailable) {
            _fulfillment = 'delivery';
          }
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      final sameUser =
          controller.api.isAuthenticated && controller.api.userId == _userId;
      return Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: _background,
          title: Text(context.ot(OrderText.review)),
        ),
        body: !sameUser
            ? _LoginState(
                onLogin: () async {
                  Navigator.of(context).pop();
                },
              )
            : SafeArea(
                child: Form(
                  key: _form,
                  child: ListView(
                    key: const ValueKey('order-checkout-scroll'),
                    padding: const EdgeInsets.all(18),
                    children: [
                      if (_review.changed)
                        _Notice(text: context.ot(OrderText.changed)),
                      if (_error != null)
                        _Notice(text: context.orderError(_error!)),
                      if (controller.hasPending)
                        _PendingOrder(
                          controller: controller,
                          onOrder: (order) =>
                              Navigator.of(context).pushReplacement<void, void>(
                                MaterialPageRoute(
                                  builder: (_) => LiveOrderPage(
                                    controller: controller,
                                    order: order,
                                    justCreated: true,
                                  ),
                                ),
                              ),
                        ),
                      GlassSurface(
                        radius: 22,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final line in _review.lines)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          _ProductImage(
                                            listing: line.listing,
                                            size: 58,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  line.listing.title,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  '${line.quantity} × ${orderMoney(moneyMinor(line.listing.price), line.listing.currency)}',
                                                ),
                                                if (line
                                                        .listing
                                                        .stockQuantity !=
                                                    null)
                                                  Text(
                                                    '${context.ot(OrderText.stock)}: ${line.listing.stockQuantity}',
                                                    style: const TextStyle(
                                                      color: _muted,
                                                      fontSize: 12,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (_review.issues[line.id] != null)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 8,
                                          ),
                                          child: Text(
                                            context.orderIssue(
                                              _review.issues[line.id]!,
                                            ),
                                            style: const TextStyle(
                                              color: Color(0xFF9C3C32),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              Text(
                                context.ot(OrderText.total),
                                style: const TextStyle(color: _muted),
                              ),
                              Text(
                                orderMoney(_review.total, _review.currency),
                                style: const TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        context.ot(OrderText.fulfillment),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (!_review.deliveryAvailable &&
                          !_review.pickupAvailable)
                        _Notice(text: context.ot(OrderText.fulfillmentIssue)),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          if (_review.deliveryAvailable)
                            ChoiceChip(
                              label: Text(context.ot(OrderText.delivery)),
                              selected: _fulfillment == 'delivery',
                              onSelected: _busy || controller.hasPending
                                  ? null
                                  : (_) => setState(
                                      () => _fulfillment = 'delivery',
                                    ),
                            ),
                          if (_review.pickupAvailable)
                            ChoiceChip(
                              label: Text(context.ot(OrderText.pickup)),
                              selected: _fulfillment == 'pickup',
                              onSelected: _busy || controller.hasPending
                                  ? null
                                  : (_) =>
                                        setState(() => _fulfillment = 'pickup'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      TextFormField(
                        key: const ValueKey('order-recipient'),
                        controller: _name,
                        enabled: !_busy && !controller.hasPending,
                        maxLength: 100,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.name],
                        decoration: _input(context.ot(OrderText.recipient)),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? context.ot(OrderText.required)
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const ValueKey('order-phone'),
                        controller: _phone,
                        enabled: !_busy && !controller.hasPending,
                        maxLength: 16,
                        keyboardType: TextInputType.phone,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        decoration: _input(
                          context.ot(OrderText.phone),
                          hint: context.ot(OrderText.phoneHint),
                        ),
                        validator: (value) =>
                            !RegExp(r'^\+[1-9][0-9]{7,14}$')
                                .hasMatch(value?.trim() ?? '')
                            ? context.ot(OrderText.phoneInvalid)
                            : null,
                      ),
                      if (_fulfillment == 'delivery') ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const ValueKey('order-address'),
                          controller: _address,
                          enabled: !_busy && !controller.hasPending,
                          minLines: 2,
                          maxLines: 4,
                          maxLength: 1000,
                          keyboardType: TextInputType.streetAddress,
                          autofillHints: const [
                            AutofillHints.fullStreetAddress,
                          ],
                          decoration: _input(context.ot(OrderText.address)),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? context.ot(OrderText.required)
                              : null,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.ot(OrderText.deliveryTerms),
                          style: const TextStyle(color: _muted, fontSize: 13),
                        ),
                      ],
                      const SizedBox(height: 22),
                      _PrimaryButton(
                        key: const ValueKey('order-confirm'),
                        label: context.ot(OrderText.confirm),
                        busy: _busy,
                        onPressed:
                            _busy || !_review.canSubmit || controller.hasPending
                            ? null
                            : _submit,
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: Text(context.ot(OrderText.backCart)),
                      ),
                    ],
                  ),
                ),
              ),
      );
    },
  );
  InputDecoration _input(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    counterText: '',
    filled: true,
    fillColor: Colors.white.withValues(alpha: .65),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: Colors.white),
    ),
  );
}

class LiveOrdersPage extends StatefulWidget {
  const LiveOrdersPage({
    super.key,
    required this.controller,
    required this.ensureAuthenticated,
  });
  final LiveCartController controller;
  final Future<bool> Function() ensureAuthenticated;
  @override
  State<LiveOrdersPage> createState() => _LiveOrdersPageState();
}

class _LiveOrdersPageState extends State<LiveOrdersPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.controller.refreshOrders());
    });
  }

  Future<void> _login() async {
    if (await widget.ensureAuthenticated() && mounted) {
      await widget.controller.refreshOrders();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      return Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: _background,
          title: Text(context.ot(OrderText.orders)),
          actions: [
            IconButton(
              tooltip: context.ot(OrderText.refresh),
              onPressed: controller.loadingOrders
                  ? null
                  : () => controller.refreshOrders(),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: !controller.api.isAuthenticated
            ? _LoginState(onLogin: _login)
            : RefreshIndicator(
                onRefresh: controller.refreshOrders,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(18),
                  children: [
                    if (controller.hasPending)
                      _PendingOrder(
                        controller: controller,
                        onOrder: (order) =>
                            _showOrder(context, controller, order),
                      ),
                    if (controller.ordersError != null)
                      _Notice(
                        text: context.orderError(controller.ordersError!),
                        action: context.ot(OrderText.retry),
                        onAction: () => controller.refreshOrders(),
                      ),
                    if (controller.loadingOrders)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    if (!controller.loadingOrders &&
                        controller.orders.isEmpty &&
                        controller.ordersError == null)
                      _EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: context.ot(OrderText.noOrders),
                        text: context.ot(OrderText.noOrdersHint),
                      ),
                    for (final order in controller.orders)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: GlassSurface(
                          radius: 22,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(22),
                            onTap: () => _showOrder(context, controller, order),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${context.ot(OrderText.order)} #${order.id}',
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const Icon(Icons.chevron_right),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    context.orderStatus(order.status),
                                    style: TextStyle(
                                      color: order.status == 'cancelled'
                                          ? _muted
                                          : const Color(0xFF326957),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    order.items
                                        .map((item) => item.title)
                                        .join(', '),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    orderMoney(
                                      moneyMinor(order.total),
                                      order.currency,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (controller.hasMoreOrders &&
                        controller.orders.isNotEmpty)
                      TextButton(
                        onPressed: controller.loadingOrders
                            ? null
                            : () => controller.refreshOrders(more: true),
                        child: Text(context.ot(OrderText.more)),
                      ),
                  ],
                ),
              ),
      );
    },
  );
}

class LiveOrderPage extends StatefulWidget {
  const LiveOrderPage({
    super.key,
    required this.controller,
    required this.order,
    this.justCreated = false,
  });
  final LiveCartController controller;
  final LiveOrder order;
  final bool justCreated;
  @override
  State<LiveOrderPage> createState() => _LiveOrderPageState();
}

class _LiveOrderPageState extends State<LiveOrderPage> {
  late LiveOrder _order = widget.order;
  late final int? _user = widget.controller.api.userId;
  bool _busy = false;
  Object? _error;
  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    if (_busy) return;
    if (!widget.controller.api.isAuthenticated ||
        widget.controller.api.userId != _user) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final order = await widget.controller.refreshOrder(_order.id);
      if (mounted) setState(() => _order = order);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.ot(OrderText.cancelQuestion)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.ot(OrderText.keep)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.ot(OrderText.cancel)),
          ),
        ],
      ),
    );
    if (confirmed != true ||
        !mounted ||
        !widget.controller.api.isAuthenticated ||
        widget.controller.api.userId != _user) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final order = await widget.controller.cancelOrder(_order.id);
      if (mounted) setState(() => _order = order);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) => Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        title: Text('${context.ot(OrderText.order)} #${_order.id}'),
        actions: [
          IconButton(
            tooltip: context.ot(OrderText.refresh),
            onPressed: _busy ? null : _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body:
          !widget.controller.api.isAuthenticated ||
              _user != widget.controller.api.userId
          ? _LoginState(
              onLogin: () async {
                Navigator.of(context).pop();
              },
            )
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(18),
                children: [
                  if (widget.justCreated)
                    _Notice(text: context.ot(OrderText.created)),
                  if (_error != null)
                    _Notice(
                      text: context.orderError(_error!),
                      action: context.ot(OrderText.retry),
                      onAction: _refresh,
                    ),
                  if (_busy) const LinearProgressIndicator(),
                  GlassSurface(
                    radius: 22,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.orderStatus(_order.status),
                            style: const TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 18),
                          for (final item in _order.items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${item.quantity} × ${orderMoney(moneyMinor(item.unitPrice), _order.currency)}',
                                  ),
                                ],
                              ),
                            ),
                          const Divider(),
                          Text(
                            context.ot(OrderText.total),
                            style: const TextStyle(color: _muted),
                          ),
                          Text(
                            orderMoney(
                              moneyMinor(_order.total),
                              _order.currency,
                            ),
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  GlassSurface(
                    radius: 22,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            context.ot(
                              _order.fulfillment == 'delivery'
                                  ? OrderText.delivery
                                  : OrderText.pickup,
                            ),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(_order.recipientName),
                          Text(_order.contactPhone),
                          if (_order.deliveryAddress.isNotEmpty)
                            Text(_order.deliveryAddress),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (_order.canCancel)
                    OutlinedButton(
                      onPressed: _busy ? null : _cancel,
                      child: Text(context.ot(OrderText.cancel)),
                    ),
                ],
              ),
            ),
    ),
  );
}

void _showOrder(
  BuildContext context,
  LiveCartController controller,
  LiveOrder order,
) {
  Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => LiveOrderPage(controller: controller, order: order),
    ),
  );
}

class _PendingOrder extends StatefulWidget {
  const _PendingOrder({required this.controller, required this.onOrder});
  final LiveCartController controller;
  final ValueChanged<LiveOrder> onOrder;
  @override
  State<_PendingOrder> createState() => _PendingOrderState();
}

class _PendingOrderState extends State<_PendingOrder> {
  bool _busy = false;
  Object? _error;
  Future<void> _retry() async {
    if (_busy) return;
    final session = widget.controller.api.sessionRevision;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.controller.refreshOrders();
      if (!mounted || session != widget.controller.api.sessionRevision) return;
      if (!widget.controller.hasPending) return;
      final order = await widget.controller.retryPending();
      if (mounted) widget.onOrder(order);
    } catch (error) {
      if (mounted) {
        setState(() => _error = error);
        if (!widget.controller.hasPending) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(context.orderError(error))));
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _Notice(
    text:
        '${context.ot(OrderText.pending)}\n${_error == null ? context.ot(OrderText.pendingHint) : context.orderError(_error!)}',
    action: _busy || widget.controller.submitting
        ? context.ot(OrderText.busy)
        : context.ot(OrderText.retryPending),
    onAction: _busy || widget.controller.submitting ? null : _retry,
  );
}

class _ProductImage extends StatelessWidget {
  const _ProductImage({required this.listing, required this.size});
  final Listing listing;
  final double size;
  @override
  Widget build(BuildContext context) {
    final fallback = Center(
      child: Icon(Icons.settings_outlined, size: size * .42, color: _muted),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: size,
        height: size,
        color: const Color(0xFFE5E7EC),
        child: listing.imageUrl == null
            ? fallback
            : Image.network(
                listing.imageUrl!,
                fit: BoxFit.cover,
                cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                    .round(),
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: _ink,
      foregroundColor: Colors.white,
      minimumSize: const Size.fromHeight(50),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    onPressed: onPressed,
    child: busy
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
        : Text(label, textAlign: TextAlign.center),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: GlassSurface(
      radius: 16,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(text, style: const TextStyle(color: _muted)),
            if (action != null)
              TextButton(onPressed: onAction, child: Text(action!)),
          ],
        ),
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.text,
    this.button,
    this.onPressed,
  });
  final IconData icon;
  final String title, text;
  final String? button;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 34),
    child: Column(
      children: [
        Icon(icon, size: 58, color: _muted),
        const SizedBox(height: 18),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _muted),
        ),
        if (button != null) ...[
          const SizedBox(height: 22),
          _PrimaryButton(label: button!, onPressed: onPressed),
        ],
      ],
    ),
  );
}

class _LoginState extends StatelessWidget {
  const _LoginState({required this.onLogin});
  final Future<void> Function() onLogin;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: _EmptyState(
      icon: Icons.person_outline,
      title: context.ot(OrderText.login),
      text: context.ot(OrderText.loginHint),
      button: context.ot(OrderText.login),
      onPressed: onLogin,
    ),
  );
}
