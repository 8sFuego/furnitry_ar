import 'package:flutter/material.dart';
import '../services/custom_design_service.dart';
import '../utils/date_time_utils.dart';
import 'custom_design_detail_screen.dart';
import 'custom_design_form_screen.dart';

class CustomDesignsListScreen extends StatefulWidget {
  const CustomDesignsListScreen({super.key});

  @override
  State<CustomDesignsListScreen> createState() => _CustomDesignsListScreenState();
}

class _CustomDesignsListScreenState extends State<CustomDesignsListScreen> {
  final _customDesignService = CustomDesignService();
  List<Map<String, dynamic>> _designs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDesigns();
  }

  Future<void> _loadDesigns() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final designs = await _customDesignService.getUserCustomDesigns();
      setState(() {
        _designs = designs;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading designs: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Custom Designs'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CustomDesignFormScreen(),
                ),
              );
              if (result == true) {
                _loadDesigns();
              }
            },
            tooltip: 'Submit New Design',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _designs.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.design_services,
                        size: 100,
                        color: Colors.grey.shade300,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'No custom designs yet',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Submit your custom furniture design',
                        style: TextStyle(
                          color: Colors.grey.shade500,
                        ),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        onPressed: () async {
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const CustomDesignFormScreen(),
                            ),
                          );
                          if (result == true) {
                            _loadDesigns();
                          }
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Submit New Design'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.brown.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadDesigns,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _designs.length,
                    itemBuilder: (context, index) {
                      final design = _designs[index];
                      return _buildDesignCard(design);
                    },
                  ),
                ),
    );
  }

  Widget _buildDesignCard(Map<String, dynamic> design) {
    final designId = design['id'] as String;
    final title = design['title'] as String? ?? 'Untitled Design';
    final status = design['status'] as String? ?? 'pending';
    final createdAt = design['created_at'] as String?;
    final estimatedPrice = design['estimated_price'] as num?;
    final designFiles = design['design_files'] as List?;
    final firstImage = designFiles != null && designFiles.isNotEmpty ? designFiles[0] as String : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => CustomDesignDetailScreen(designId: designId),
            ),
          ).then((_) => _loadDesigns());
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Design Image
              if (firstImage != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    firstImage,
                    width: 80,
                    height: 80,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: 80,
                      height: 80,
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.image_not_supported),
                    ),
                  ),
                )
              else
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.design_services),
                ),
              const SizedBox(width: 16),
              // Design Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    if (estimatedPrice != null) ...[
                      Text(
                        'Est. Price: ₱${estimatedPrice.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.brown.shade700,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                    if (createdAt != null)
                      Text(
                        'Submitted: ${_formatDate(createdAt)}',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade500,
                        ),
                      ),
                  ],
                ),
              ),
              // Status Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _getStatusColor(status).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  status.toUpperCase(),
                  style: TextStyle(
                    color: _getStatusColor(status),
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(String? dateString) {
    return DateTimeUtils.formatToPhilippineTime(dateString);
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'reviewing':
        return Colors.blue;
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'cancelled':
        return Colors.grey;
      case 'in_production':
        return Colors.purple;
      case 'completed':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }
}

