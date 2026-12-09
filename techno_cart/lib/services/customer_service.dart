import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/services/api_service.dart';

class CustomerService {
  static Future<List<CustomerModel>> getCustomers() async {
    try {
      final List res = await ApiService.get('/customers');
      return res.map((c) => CustomerModel.fromMap(c)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<CustomerModel?> getCustomerById(String id) async {
    try {
      final List res = await ApiService.get('/customers');
      final match = res.firstWhere((c) => c['customerId'] == id, orElse: () => null);
      if (match != null) {
        return CustomerModel.fromMap(match);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> addCustomer(CustomerModel customer) async {
    try {
      await ApiService.post('/customers', {
        'code': customer.customerId,
        'name': customer.name,
        'contactPerson': customer.contactPerson,
        'phone': customer.mobile,
        'email': customer.email,
        'address': customer.address,
        'gstin': customer.gstNumber,
      });
    } catch (e) {
      throw Exception('Failed to add customer: $e');
    }
  }

  static Future<void> updateCustomer(CustomerModel customer) async {
    try {
      await ApiService.put('/customers/${customer.customerId}', {
        'name': customer.name,
        'contactPerson': customer.contactPerson,
        'phone': customer.mobile,
        'email': customer.email,
        'address': customer.address,
        'gstin': customer.gstNumber,
        'products': customer.products.map((p) => p.toMap()).toList(),
      });
    } catch (e) {
      throw Exception('Failed to update customer: $e');
    }
  }

  static Future<void> deleteCustomer(String id) async {
    try {
      await ApiService.delete('/customers/$id');
    } catch (e) {
      throw Exception('Failed to delete customer: $e');
    }
  }

  static Future<bool> addComponentPhoto({
    required String customerId,
    required String componentName,
    required String photoUrl,
    String? productName,
  }) async {
    try {
      await ApiService.post('/customers/$customerId/add-component-photo', {
        'componentName': componentName,
        'photoUrl': photoUrl,
        if (productName != null) 'productName': productName,
      });
      return true;
    } catch (e) {
      return false;
    }
  }

  static String generateId() =>
      'C${DateTime.now().millisecondsSinceEpoch.toString().substring(10)}';
}
