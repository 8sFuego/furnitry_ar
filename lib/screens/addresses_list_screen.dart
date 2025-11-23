import 'package:flutter/material.dart';
import '../services/address_service.dart';

class AddressesListScreen extends StatefulWidget {
  final bool allowSelection;
  final String? selectedAddressId;

  const AddressesListScreen({
    super.key,
    this.allowSelection = false,
    this.selectedAddressId,
  });

  @override
  State<AddressesListScreen> createState() => _AddressesListScreenState();
}

class _AddressesListScreenState extends State<AddressesListScreen> {
  final AddressService _addressService = AddressService();
  List<Map<String, dynamic>> _addresses = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    setState(() => _isLoading = true);
    try {
      final addresses = await _addressService.getUserAddresses();
      setState(() {
        _addresses = addresses;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading addresses: $e')),
        );
      }
    }
  }

  Future<void> _deleteAddress(String addressId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Address'),
        content: const Text('Are you sure you want to delete this address?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _addressService.deleteAddress(addressId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Address deleted successfully')),
          );
          _loadAddresses();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error deleting address: $e')),
          );
        }
      }
    }
  }

  Future<void> _setDefaultAddress(String addressId) async {
    try {
      await _addressService.setDefaultAddress(addressId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Default address updated')),
        );
        _loadAddresses();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error setting default address: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Addresses'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _addresses.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 64,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No addresses yet',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: Colors.grey[600],
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Add your first address to get started',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Colors.grey[500],
                            ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadAddresses,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _addresses.length,
                    itemBuilder: (context, index) {
                      final address = _addresses[index];
                      final isDefault = address['is_default'] as bool? ?? false;

                      final isSelected = widget.allowSelection && 
                          address['id'] == widget.selectedAddressId;
                      
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        color: isSelected ? Colors.brown.shade50 : null,
                        elevation: isSelected ? 4 : 1,
                        child: InkWell(
                          onTap: widget.allowSelection
                              ? () {
                                  // Allow selection of any address, not just default
                                  Navigator.pop(context, address);
                                }
                              : null,
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                              Row(
                                children: [
                                  if (isDefault)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).primaryColor,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        'DEFAULT',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                    ),
                                  if (isDefault) const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      address['label'] ?? 'Address',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    itemBuilder: (context) {
                                      final items = <PopupMenuEntry<String>>[];
                                      
                                      if (widget.allowSelection) {
                                        items.add(
                                          const PopupMenuItem<String>(
                                            value: 'select',
                                            child: Row(
                                              children: [
                                                Icon(Icons.check_circle),
                                                SizedBox(width: 8),
                                                Text('Select This Address'),
                                              ],
                                            ),
                                          ),
                                        );
                                        if (!isDefault) {
                                          items.add(const PopupMenuDivider());
                                        }
                                      }
                                      
                                      if (!isDefault) {
                                        items.add(
                                          const PopupMenuItem<String>(
                                            value: 'set_default',
                                            child: Row(
                                              children: [
                                                Icon(Icons.star_outline),
                                                SizedBox(width: 8),
                                                Text('Set as Default'),
                                              ],
                                            ),
                                          ),
                                        );
                                      }
                                      
                                      items.addAll([
                                        const PopupMenuItem<String>(
                                          value: 'edit',
                                          child: Row(
                                            children: [
                                              Icon(Icons.edit),
                                              SizedBox(width: 8),
                                              Text('Edit'),
                                            ],
                                          ),
                                        ),
                                        const PopupMenuItem<String>(
                                          value: 'delete',
                                          child: Row(
                                            children: [
                                              Icon(Icons.delete, color: Colors.red),
                                              SizedBox(width: 8),
                                              Text('Delete',
                                                  style: TextStyle(color: Colors.red)),
                                            ],
                                          ),
                                        ),
                                      ]);
                                      
                                      return items;
                                    },
                                    onSelected: (value) {
                                      if (value == 'select' && widget.allowSelection) {
                                        Navigator.pop(context, address);
                                      } else if (value == 'set_default') {
                                        _setDefaultAddress(address['id']);
                                      } else if (value == 'edit') {
                                        Navigator.pushNamed(
                                          context,
                                          '/address/edit',
                                          arguments: address,
                                        ).then((_) => _loadAddresses());
                                      } else if (value == 'delete') {
                                        _deleteAddress(address['id']);
                                      }
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                address['full_name'] ?? '',
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                              if (address['phone_number'] != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  address['phone_number'],
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                              const SizedBox(height: 8),
                              Text(
                                address['address_line1'] ?? '',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              if (address['address_line2'] != null &&
                                  address['address_line2'].toString().isNotEmpty) ...[
                                Text(
                                  address['address_line2'],
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                              Text(
                                '${address['city'] ?? ''}, ${address['state'] ?? ''} ${address['postal_code'] ?? ''}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              Text(
                                address['country'] ?? 'US',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              if (widget.allowSelection && isSelected) ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Icon(Icons.check_circle, 
                                      color: Theme.of(context).primaryColor, 
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Selected',
                                      style: TextStyle(
                                        color: Theme.of(context).primaryColor,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      );
                    },
                  ),
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.pushNamed(context, '/address/add')
              .then((_) => _loadAddresses());
        },
        icon: const Icon(Icons.add),
        label: const Text('Add Address'),
      ),
    );
  }
}

