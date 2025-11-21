import 'package:flutter/material.dart';

class QualityStatusUpdateScreen extends StatefulWidget {
  const QualityStatusUpdateScreen({super.key});

  @override
  State<QualityStatusUpdateScreen> createState() => _QualityStatusUpdateScreenState();
}

class _QualityStatusUpdateScreenState extends State<QualityStatusUpdateScreen> {
  List<Map<String, dynamic>> _items = [];
  String? _selectedItemId;
  String? _selectedStatus;
  final TextEditingController _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    // TODO: Load items from database
    await Future.delayed(const Duration(seconds: 1));
    setState(() {
      _items = [
        {
          'id': '1',
          'item_name': 'Modern Sofa Set',
          'order_id': 'ORD-001',
          'current_status': 'pending',
        },
        {
          'id': '2',
          'item_name': 'Wooden Dining Table',
          'order_id': 'ORD-002',
          'current_status': 'in_progress',
        },
      ];
    });
  }

  Future<void> _updateStatus() async {
    if (_selectedItemId == null || _selectedStatus == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an item and status')),
      );
      return;
    }

    // TODO: Update status in database
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Quality status updated successfully')),
    );

    // Reset form
    setState(() {
      _selectedItemId = null;
      _selectedStatus = null;
      _notesController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Update Quality Status'),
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
                'Update Quality Status',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Select an item and update its quality check status',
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
                      // Item Selection
                      Text(
                        'Select Item',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _selectedItemId,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Choose an item',
                        ),
                        items: _items.map<DropdownMenuItem<String>>((item) {
                          return DropdownMenuItem<String>(
                            value: item['id'] as String,
                            child: Text('${item['item_name']} (${item['order_id']})'),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedItemId = value;
                            final selectedItem = _items.firstWhere((item) => item['id'] == value);
                            // Pre-select current status
                            _selectedStatus = selectedItem['current_status'];
                          });
                        },
                      ),
                      const SizedBox(height: 24),

                      // Status Selection
                      Text(
                        'Quality Status',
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
                          DropdownMenuItem(value: 'pass', child: Text('PASS')),
                          DropdownMenuItem(value: 'fail', child: Text('FAIL')),
                          DropdownMenuItem(value: 'pending', child: Text('PENDING')),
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
                          hintText: 'Add any notes or comments about the quality check...',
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
                            backgroundColor: Colors.green.shade600,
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

