# Example: How to Update Screens for Real-Time Updates

## Example 1: OrderTrackingScreen (Customer View)

### Before:
```dart
class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  final _orderService = OrderService();
  Map<String, dynamic>? _order;
  
  @override
  void initState() {
    super.initState();
    _loadOrder();
  }
  
  Future<void> _loadOrder() async {
    final order = await _orderService.getOrderById(widget.orderId);
    setState(() {
      _order = order;
    });
  }
}
```

### After:
```dart
import '../mixins/realtime_order_mixin.dart';

class _OrderTrackingScreenState extends State<OrderTrackingScreen> 
    with RealtimeOrderMixin {
  final _orderService = OrderService();
  Map<String, dynamic>? _order;
  
  @override
  void initState() {
    super.initState();
    _loadOrder();
    // Initialize real-time for this specific order
    initializeRealtime(specificOrderId: widget.orderId);
  }
  
  @override
  void dispose() {
    disposeRealtime();
    super.dispose();
  }
  
  @override
  void onOrderUpdated(Map<String, dynamic> order) {
    if (mounted) {
      setState(() {
        _order = order;
      });
      // Also reload delivery assignment if needed
      if (order['status'] == 'delivered' || order['status'] == 'completed') {
        _loadDeliveryAssignment();
      }
    }
  }
  
  @override
  void onDeliveryUpdated(Map<String, dynamic> delivery) {
    // Reload order to get updated delivery info
    _loadOrder();
  }
  
  Future<void> _loadOrder() async {
    final order = await _orderService.getOrderById(widget.orderId);
    setState(() {
      _order = order;
    });
  }
}
```

## Example 2: OrdersManagementScreen (Admin View)

### Before:
```dart
class _OrdersManagementScreenState extends State<OrdersManagementScreen> {
  List<Map<String, dynamic>> _orders = [];
  
  @override
  void initState() {
    super.initState();
    _loadData();
  }
  
  Future<void> _loadData() async {
    final orders = await _adminOrderService.getAllOrders();
    setState(() {
      _orders = orders;
    });
  }
}
```

### After:
```dart
import '../../mixins/realtime_order_mixin.dart';

class _OrdersManagementScreenState extends State<OrdersManagementScreen> 
    with RealtimeOrderMixin {
  List<Map<String, dynamic>> _orders = [];
  
  @override
  void initState() {
    super.initState();
    _loadData();
    // Initialize real-time for all orders
    initializeRealtime();
  }
  
  @override
  void dispose() {
    disposeRealtime();
    super.dispose();
  }
  
  @override
  void onOrderUpdated(Map<String, dynamic> order) {
    // Find and update the order in the list
    final index = _orders.indexWhere((o) => o['id'] == order['id']);
    if (index != -1) {
      setState(() {
        _orders[index] = order;
      });
    } else {
      // Order might be new or filtered out, reload all
      _loadData();
    }
  }
  
  Future<void> _loadData() async {
    final orders = await _adminOrderService.getAllOrders();
    setState(() {
      _orders = orders;
    });
  }
}
```

## Example 3: ProductionOrdersScreen (Production Team View)

### Before:
```dart
class _ProductionOrdersScreenState extends State<ProductionOrdersScreen> {
  List<Map<String, dynamic>> _orders = [];
  
  @override
  void initState() {
    super.initState();
    _loadOrders();
  }
  
  Future<void> _loadOrders() async {
    final orders = await _productionService.getProductionOrders();
    setState(() {
      _orders = orders;
    });
  }
}
```

### After:
```dart
import '../../mixins/realtime_order_mixin.dart';

class _ProductionOrdersScreenState extends State<ProductionOrdersScreen> 
    with RealtimeOrderMixin {
  List<Map<String, dynamic>> _orders = [];
  
  @override
  void initState() {
    super.initState();
    _loadOrders();
    initializeRealtime();
  }
  
  @override
  void dispose() {
    disposeRealtime();
    super.dispose();
  }
  
  @override
  void onOrderUpdated(Map<String, dynamic> order) {
    // Reload orders to get updated workflow data
    _loadOrders();
  }
  
  @override
  void onWorkflowUpdated(Map<String, dynamic> workflow) {
    // Workflow changed, reload orders
    _loadOrders();
  }
  
  Future<void> _loadOrders() async {
    final orders = await _productionService.getProductionOrders();
    setState(() {
      _orders = orders;
    });
  }
}
```

## Example 4: DeliveryAssignmentsScreen (Driver View)

### Before:
```dart
class _DeliveryAssignmentsScreenState extends State<DeliveryAssignmentsScreen> {
  List<Map<String, dynamic>> _assignments = [];
  
  @override
  void initState() {
    super.initState();
    _loadAssignments();
  }
  
  Future<void> _loadAssignments() async {
    final assignments = await _deliveryService.getAssignments();
    setState(() {
      _assignments = assignments;
    });
  }
}
```

### After:
```dart
import '../../mixins/realtime_order_mixin.dart';

class _DeliveryAssignmentsScreenState extends State<DeliveryAssignmentsScreen> 
    with RealtimeOrderMixin {
  List<Map<String, dynamic>> _assignments = [];
  
  @override
  void initState() {
    super.initState();
    _loadAssignments();
    initializeRealtime();
  }
  
  @override
  void dispose() {
    disposeRealtime();
    super.dispose();
  }
  
  @override
  void onDeliveryUpdated(Map<String, dynamic> delivery) {
    // Find and update the assignment in the list
    final index = _assignments.indexWhere((a) => a['id'] == delivery['id']);
    if (index != -1) {
      setState(() {
        _assignments[index] = delivery;
      });
    } else {
      // Assignment might be new or filtered out, reload all
      _loadAssignments();
    }
  }
  
  @override
  void onOrderUpdated(Map<String, dynamic> order) {
    // Order status changed, reload assignments to get updated order data
    _loadAssignments();
  }
  
  Future<void> _loadAssignments() async {
    final assignments = await _deliveryService.getAssignments();
    setState(() {
      _assignments = assignments;
    });
  }
}
```

## Key Points:

1. **Import the mixin**: `import '../mixins/realtime_order_mixin.dart';`

2. **Add mixin to State class**: `with RealtimeOrderMixin`

3. **Initialize in initState()**: `initializeRealtime(specificOrderId: orderId)` for single order, or `initializeRealtime()` for lists

4. **Dispose in dispose()**: `disposeRealtime()`

5. **Override callbacks**: 
   - `onOrderUpdated()` - When any order changes
   - `onWorkflowUpdated()` - When workflow changes
   - `onDeliveryUpdated()` - When delivery changes

6. **Update UI in callbacks**: Use `setState()` to update your local state when real-time updates arrive

7. **Handle mounted check**: Always check `if (mounted)` before calling `setState()` in callbacks

## Benefits:

- ✅ Automatic real-time updates
- ✅ No manual refresh needed
- ✅ All users see changes immediately
- ✅ Minimal code changes required
- ✅ Easy to integrate
































