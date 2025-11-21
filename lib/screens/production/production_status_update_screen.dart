import 'package:flutter/material.dart';

class ProductionStatusUpdateScreen extends StatefulWidget {
  const ProductionStatusUpdateScreen({super.key});

  @override
  State<ProductionStatusUpdateScreen> createState() => _ProductionStatusUpdateScreenState();
}

class _ProductionStatusUpdateScreenState extends State<ProductionStatusUpdateScreen> {
  List<Map<String, dynamic>> _orders = [];
  String? _selectedOrderId;
  String? _selectedStatus;
  final TextEditingController _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    // TODO: Load orders from database
    await Future.delayed(const Duration(seconds: 1));
    setState(() {
      _orders = [
        {
          'id': '1',
          'order_number': 'ORD-001',
          'customer_name': 'John Doe',
          'current_status': 'assigned',
        },
        {
          'id': '2',
          'order_number': 'ORD-002',
          'customer_name': 'Jane Smith',
          'current_status': 'in_progress',
        },
      ];
    });
  }

  Future<void> _updateStatus() async {
    if (_selectedOrderId == null || _selectedStatus == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an order and status')),
      );
      return;
    }

    // TODO: Update status in database
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Production status updated successfully')),
    );

    // Reset form
    setState(() {
      _selectedOrderId = null;
      _selectedStatus = null;
      _notesController.clear();
    });
    _loadOrders();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Update Production Status'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Text(
                'Update Production Status',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Select an order and update its production status',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 32),

              // Form Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Order Selection
                      Text(
                        'Select Order',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _selectedOrderId,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Choose an order',
                        ),
                        items: _orders.map<DropdownMenuItem<String>>((order) {
                          return DropdownMenuItem<String>(
                            value: order['id'] as String,
                            child: Text('${order['order_number']} - ${order['customer_name']}'),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedOrderId = value;
                            final selectedOrder = _orders.firstWhere((order) => order['id'] == value);
                            // Pre-select current status
                            _selectedStatus = selectedOrder['current_status'];
                          });
                        },
                      ),
                      const SizedBox(height: 24),

                      // Status Selection
                      Text(
                        'Production Status',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _selectedStatus,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Select status',
                        ),
                        items: const [
                          DropdownMenuItem(value: 'assigned', child: Text('Assigned')),
                          DropdownMenuItem(value: 'in_progress', child: Text('In Progress')),
                          DropdownMenuItem(value: 'on_hold', child: Text('On Hold')),
                          DropdownMenuItem(value: 'completed', child: Text('Completed')),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _selectedStatus = value;
                          });
                        },
                      ),
                      const SizedBox(height: 24),

                      // Notes
                      Text(
                        'Notes (Optional)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _notesController,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Add any notes or comments about the production status...',
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Submit Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _updateStatus,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            backgroundColor: Colors.orange.shade600,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text(
                            'Update Status',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                          ),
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
    );
  }
}

