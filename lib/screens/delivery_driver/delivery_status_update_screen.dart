import 'package:flutter/material.dart';

class DeliveryStatusUpdateScreen extends StatefulWidget {
  const DeliveryStatusUpdateScreen({super.key});

  @override
  State<DeliveryStatusUpdateScreen> createState() => _DeliveryStatusUpdateScreenState();
}

class _DeliveryStatusUpdateScreenState extends State<DeliveryStatusUpdateScreen> {
  List<Map<String, dynamic>> _assignments = [];
  String? _selectedAssignmentId;
  String? _selectedStatus;
  final TextEditingController _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAssignments();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadAssignments() async {
    // TODO: Load assignments from database
    await Future.delayed(const Duration(seconds: 1));
    setState(() {
      _assignments = [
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
          'current_status': 'in_transit',
        },
      ];
    });
  }

  Future<void> _updateStatus() async {
    if (_selectedAssignmentId == null || _selectedStatus == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a delivery and status')),
      );
      return;
    }

    // TODO: Update status in database
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Delivery status updated successfully')),
    );

    // Reset form
    setState(() {
      _selectedAssignmentId = null;
      _selectedStatus = null;
      _notesController.clear();
    });
    _loadAssignments();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Update Delivery Status'),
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
                'Update Delivery Status',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Select a delivery assignment and update its status',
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
                      // Assignment Selection
                      Text(
                        'Select Delivery Assignment',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade900,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: _selectedAssignmentId,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Choose a delivery',
                        ),
                        items: _assignments.map<DropdownMenuItem<String>>((assignment) {
                          return DropdownMenuItem<String>(
                            value: assignment['id'] as String,
                            child: Text('${assignment['order_number']} - ${assignment['customer_name']}'),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedAssignmentId = value;
                            final selectedAssignment = _assignments.firstWhere((assignment) => assignment['id'] == value);
                            // Pre-select current status
                            _selectedStatus = selectedAssignment['current_status'];
                          });
                        },
                      ),
                      const SizedBox(height: 24),

                      // Status Selection
                      Text(
                        'Delivery Status',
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
                          DropdownMenuItem(value: 'in_transit', child: Text('In Transit')),
                          DropdownMenuItem(value: 'out_for_delivery', child: Text('Out for Delivery')),
                          DropdownMenuItem(value: 'delivered', child: Text('Delivered')),
                          DropdownMenuItem(value: 'failed', child: Text('Failed')),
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
                          hintText: 'Add any notes or comments about the delivery status...',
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
                            backgroundColor: Colors.blue.shade600,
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

