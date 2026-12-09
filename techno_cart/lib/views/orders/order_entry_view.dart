import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:techno_cart/responsive.dart';
import 'package:techno_cart/utils/web_stubs.dart' if (dart.library.html) 'dart:html' as html;
import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/bttnicon_widget.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/services/order_service.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/models/order_model.dart';
import 'package:techno_cart/utils/file_picker_helper.dart';
// ignore: avoid_web_libraries_in_flutter
import 'package:techno_cart/utils/web_stubs.dart';
import 'package:techno_cart/services/grade_master_service.dart';
import 'package:techno_cart/models/grade_master_model.dart';
import 'package:techno_cart/services/customer_service.dart';
import 'package:techno_cart/models/customer_model.dart';
import 'package:techno_cart/models/extracted_document_data.dart';
import 'package:techno_cart/widget/document_upload_extract_card.dart';
import 'package:image_picker/image_picker.dart';
import 'package:techno_cart/services/item_requirement_service.dart';
import 'package:techno_cart/models/item_requirement_model.dart';
import 'package:techno_cart/services/item_master_service.dart';
import 'package:techno_cart/models/item_master_model.dart';

class OrderEntryView extends StatefulWidget {
  const OrderEntryView({super.key});

  @override
  State<OrderEntryView> createState() => _OrderEntryViewState();
}

class _OrderEntryViewState extends State<OrderEntryView> {
  final _formKey = GlobalKey<FormState>();
  
  final _customerNameController = TextEditingController();
  final _contactPersonController = TextEditingController();
  final _customerMobileController = TextEditingController();
  final _customerEmailController = TextEditingController();
  final _customerGSTINController = TextEditingController();
  final _customerAddressController = TextEditingController();
  final _poNumberController = TextEditingController();
  final _modeOfDispatchController = TextEditingController();
  final _paymentTermsController = TextEditingController();
  final _productNameController = TextEditingController();
  
  DateTime _poDate = DateTime.now();
  DateTime _deliveryDate = DateTime.now().add(const Duration(days: 14));
  
  List<OrderItemModel> _items = [];
  String? _uploadedFileName;
  bool _isUploading = false;
  bool _isExtractingDoc = false;
  bool _submitting = false;

  // Item form controllers for manual addition
  final _itemNameController = TextEditingController();
  final _itemMaterialRequiredController = TextEditingController();
  final _itemHrcRequirementController = TextEditingController();
  final _itemRateController = TextEditingController();
  final _itemQtyController = TextEditingController();
  final _itemAmountController = TextEditingController();
  
  List<String> _gradeMasterList = [];

  // Totals
  final _subTotalController = TextEditingController();
  final _gstPercentageController = TextEditingController();
  final _gstAmountController = TextEditingController();
  final _totalAmountController = TextEditingController();

  List<CustomerModel> _customersList = [];
  List<ItemRequirementModel> _itemRequirements = [];
  List<ItemMasterModel> _itemMasterList = [];
  CustomerModel? _selectedCustomer;
  CustomerProductModel? _selectedProduct;
  CustomerComponentModel? _selectedComponent;
  bool _isNewComponent = false;

  String? _newCompPhotoUrl;
  String? _newCompPhotoName;
  List<Map<String, String>> _newCompDocs = [];

  bool _uploadingNewCompPhoto = false;
  bool _uploadingNewCompDoc = false;

  bool _isEditMode = false;
  String? _editingOrderId;
  bool _initialized = false;
  String _originalStatus = 'Scheduled';
  int _originalCurrentStep = 2;
  DateTime? _originalOrderDate;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is OrderModel) {
        _isEditMode = true;
        _editingOrderId = args.orderId;
        _customerNameController.text = args.customerName;
        _contactPersonController.text = args.contactPerson ?? '';
        _customerMobileController.text = args.customerMobile ?? '';
        _customerEmailController.text = args.customerEmail ?? '';
        _customerGSTINController.text = args.customerGSTIN ?? '';
        _customerAddressController.text = args.customerAddress ?? '';
        _poNumberController.text = args.poNumber ?? '';
        _modeOfDispatchController.text = args.modeOfDispatch ?? '';
        _paymentTermsController.text = args.paymentTerms ?? '';
        _productNameController.text = args.productName ?? '';
        _poDate = args.poDate ?? DateTime.now();
        _deliveryDate = args.deliveryDate;
        _items = List.from(args.items);
        _uploadedFileName = args.attachmentName;
        _gstPercentageController.text = args.gst > 0 && args.subTotal > 0
            ? ((args.gst / args.subTotal) * 100).toStringAsFixed(0)
            : '18';
        _subTotalController.text = args.subTotal.toStringAsFixed(2);
        _gstAmountController.text = args.gst.toStringAsFixed(2);
        _totalAmountController.text = args.totalAmount.toStringAsFixed(2);
        _originalStatus = args.status;
        _originalCurrentStep = args.currentStep;
        _originalOrderDate = args.orderDate;
      }
      _initialized = true;
    }
  }

  String _getBaseItemName(String name) {
    final idx = name.indexOf(' Lot#');
    if (idx != -1) {
      return name.substring(0, idx);
    }
    return name;
  }

  bool _isExistingComponentInCatalog(String name) {
    if (name.trim().isEmpty) return false;
    final specs = _resolveComponentSpecs(name);
    return specs != null;
  }

  CustomerComponentModel? _getCatalogComponent(String name) {
    if (name.trim().isEmpty) return null;
    final cleanProdName = _productNameController.text.trim().toLowerCase();
    final baseName = _getBaseItemName(name).trim().toLowerCase();

    if (_selectedCustomer != null) {
      if (cleanProdName.isNotEmpty) {
        final prodMatch = _selectedCustomer!.products.where(
          (p) => p.name.toLowerCase() == cleanProdName,
        );
        if (prodMatch.isNotEmpty) {
          final compMatch = prodMatch.first.components.where(
            (c) => c.name.trim().toLowerCase() == baseName,
          );
          if (compMatch.isNotEmpty) return compMatch.first;
        }
      }
      for (final p in _selectedCustomer!.products) {
        final compMatch = p.components.where(
          (c) => c.name.trim().toLowerCase() == baseName,
        );
        if (compMatch.isNotEmpty) return compMatch.first;
      }
    }

    for (final cust in _customersList) {
      for (final p in cust.products) {
        final compMatch = p.components.where(
          (c) => c.name.trim().toLowerCase() == baseName,
        );
        if (compMatch.isNotEmpty) return compMatch.first;
      }
    }
    return null;
  }

  Map<String, dynamic>? _resolveComponentSpecs(String name, {String? productName}) {
    if (name.trim().isEmpty) return null;
    final baseName = _getBaseItemName(name).trim().toLowerCase();
    final cleanProdName = (productName ?? _productNameController.text).trim().toLowerCase();

    // 1. Check selected customer's catalog
    if (_selectedCustomer != null) {
      if (cleanProdName.isNotEmpty) {
        final prodMatch = _selectedCustomer!.products.where(
          (p) => p.name.toLowerCase() == cleanProdName,
        );
        if (prodMatch.isNotEmpty) {
          final compMatch = prodMatch.first.components.where(
            (c) => c.name.trim().toLowerCase() == baseName,
          );
          if (compMatch.isNotEmpty) {
            final c = compMatch.first;
            final photos = c.photos.isNotEmpty ? c.photos : (c.photo.isNotEmpty ? [c.photo] : <String>[]);
            final photo = c.photo.isNotEmpty ? c.photo : (photos.isNotEmpty ? photos.first : '');
            if (photo.isNotEmpty || photos.isNotEmpty || c.documents.isNotEmpty) {
              return {
                'photo': photo,
                'photos': photos,
                'documents': c.documents.map((d) => {'name': d.name, 'url': d.url}).toList(),
              };
            }
          }
        }
      }
      for (final p in _selectedCustomer!.products) {
        final compMatch = p.components.where(
          (c) => c.name.trim().toLowerCase() == baseName,
        );
        if (compMatch.isNotEmpty) {
          final c = compMatch.first;
          final photos = c.photos.isNotEmpty ? c.photos : (c.photo.isNotEmpty ? [c.photo] : <String>[]);
          final photo = c.photo.isNotEmpty ? c.photo : (photos.isNotEmpty ? photos.first : '');
          if (photo.isNotEmpty || photos.isNotEmpty || c.documents.isNotEmpty) {
            return {
              'photo': photo,
              'photos': photos,
              'documents': c.documents.map((d) => {'name': d.name, 'url': d.url}).toList(),
            };
          }
        }
      }
    }

    // 2. Check Item Requirements DB (_itemRequirements)
    for (final req in _itemRequirements) {
      final reqBase = _getBaseItemName(req.itemName).trim().toLowerCase();
      final reqFull = req.itemName.trim().toLowerCase();
      final progName = req.programFileName.trim().toLowerCase();
      if (reqBase == baseName || reqFull == baseName || (progName.isNotEmpty && progName == baseName)) {
        final photos = req.photos.isNotEmpty ? req.photos : (req.photo.isNotEmpty ? [req.photo] : <String>[]);
        final photo = req.photo.isNotEmpty ? req.photo : (photos.isNotEmpty ? photos.first : '');
        final docs = req.documents.map((d) => {'name': d.name, 'url': d.url}).toList();
        if (photo.isNotEmpty || photos.isNotEmpty || docs.isNotEmpty) {
          final String mat = req.rawMaterials.isNotEmpty
              ? (req.rawMaterials.first.grade.isNotEmpty ? req.rawMaterials.first.grade : req.rawMaterials.first.materialName)
              : req.description;
          return {
            'photo': photo,
            'photos': photos,
            'documents': docs,
            'materialRequired': mat,
            'hrcRequirement': req.hrcRequirement,
          };
        }
      }
    }

    // 3. Check Inventory / Item Master DB (_itemMasterList)
    for (final m in _itemMasterList) {
      final mBase = _getBaseItemName(m.name).trim().toLowerCase();
      final mFull = m.name.trim().toLowerCase();
      final mCode = m.itemCode.trim().toLowerCase();
      if (mBase == baseName || mFull == baseName || (mCode.isNotEmpty && mCode == baseName)) {
        final photos = m.photos.isNotEmpty ? m.photos : (m.photo.isNotEmpty ? [m.photo] : <String>[]);
        final photo = m.photo.isNotEmpty ? m.photo : (photos.isNotEmpty ? photos.first : '');
        final docs = m.documents.map((d) => {'name': d.name, 'url': d.url}).toList();
        if (photo.isNotEmpty || photos.isNotEmpty || docs.isNotEmpty) {
          return {
            'photo': photo,
            'photos': photos,
            'documents': docs,
            'materialRequired': m.grade,
          };
        }
      }
    }

    // 4. Check across ALL customers in _customersList
    for (final cust in _customersList) {
      for (final p in cust.products) {
        final compMatch = p.components.where(
          (c) => c.name.trim().toLowerCase() == baseName,
        );
        if (compMatch.isNotEmpty) {
          final c = compMatch.first;
          final photos = c.photos.isNotEmpty ? c.photos : (c.photo.isNotEmpty ? [c.photo] : <String>[]);
          final photo = c.photo.isNotEmpty ? c.photo : (photos.isNotEmpty ? photos.first : '');
          if (photo.isNotEmpty || photos.isNotEmpty || c.documents.isNotEmpty) {
            return {
              'photo': photo,
              'photos': photos,
              'documents': c.documents.map((d) => {'name': d.name, 'url': d.url}).toList(),
            };
          }
        }
      }
    }

    return null;
  }

  void _refreshAllItemsSpecs() {
    for (var item in _items) {
      final specs = _resolveComponentSpecs(item.name, productName: item.productName);
      if (specs != null) {
        if (item.componentPhotos.isEmpty && specs['photos'] != null && (specs['photos'] as List).isNotEmpty) {
          item.componentPhotos = List<String>.from(specs['photos']);
        }
        if ((item.componentPhoto == null || item.componentPhoto!.isEmpty) && specs['photo'] != null && specs['photo'].toString().isNotEmpty) {
          item.componentPhoto = specs['photo'].toString();
        }
        if ((item.componentDocuments == null || item.componentDocuments!.isEmpty) && specs['documents'] != null && (specs['documents'] as List).isNotEmpty) {
          item.componentDocuments = List<Map<String, String>>.from(specs['documents']);
        }
        if ((item.materialRequired == null || item.materialRequired!.isEmpty) && specs['materialRequired'] != null && specs['materialRequired'].toString().isNotEmpty) {
          item.materialRequired = specs['materialRequired'].toString();
        }
        if ((item.hrcRequirement == null || item.hrcRequirement!.isEmpty) && specs['hrcRequirement'] != null && specs['hrcRequirement'].toString().isNotEmpty) {
          item.hrcRequirement = specs['hrcRequirement'].toString();
        }
      }
    }
  }

  Future<Map<String, dynamic>?> _pickComponentPhotoBytes(BuildContext ctx) async {
    if (kIsWeb) {
      return await pickFileBytes();
    }

    final source = await showModalBottomSheet<String>(
      context: ctx,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Select Photo Source',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Color(0xFF0F766E)),
              title: const Text('Take Photo (Camera)'),
              onTap: () => Navigator.pop(sheetCtx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: Color(0xFF0F766E)),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(sheetCtx, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.folder_open, color: Color(0xFF0F766E)),
              title: const Text('Browse Files'),
              onTap: () => Navigator.pop(sheetCtx, 'file'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (source == null) return null;

    if (source == 'camera') {
      try {
        final picker = ImagePicker();
        final photo = await picker.pickImage(source: ImageSource.camera, imageQuality: 85);
        if (photo != null) {
          final bytes = await photo.readAsBytes();
          return {
            'name': photo.name,
            'bytes': bytes.toList(),
          };
        }
      } catch (e) {
        print('Camera error: $e');
      }
    } else if (source == 'gallery') {
      try {
        final picker = ImagePicker();
        final photo = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
        if (photo != null) {
          final bytes = await photo.readAsBytes();
          return {
            'name': photo.name,
            'bytes': bytes.toList(),
          };
        }
      } catch (e) {
        print('Gallery error: $e');
      }
    } else if (source == 'file') {
      return await pickFileBytes();
    }

    return null;
  }

   void _showItemPhotosDialog(OrderItemModel item, bool isExisting) {
  bool uploading = false;
 
  showDialog(
    context: context,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          final photos = item.componentPhotos;
 
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Icon(Icons.image_outlined, color: pri),
                const SizedBox(width: 8),
                TextWidget(
                  text: isExisting
                      ? 'Component Photos'
                      : 'Manage Component Photos',
                  fontsize: titleMedium,
                  fontWeight: bold,
                ),
              ],
            ),
            content: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextWidget(
                    text: 'Component: ${item.name}',
                    fontsize: bodySmall,
                    fontWeight: FontWeight.bold,
                    color: secText,
                  ),
 
                  const SizedBox(height: 12),
 
                  // ─────────────────────────────
                  // PHOTOS
                  // ─────────────────────────────
                  if (photos.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: TextWidget(
                          text: 'No photos uploaded.',
                          fontsize: 12,
                          color: secText,
                        ),
                      ),
                    )
                  else
                    Container(
                      constraints: const BoxConstraints(
                        maxHeight: 240,
                      ),
                      child: GridView.builder(
                        shrinkWrap: true,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                          childAspectRatio: 1.0,
                        ),
                        itemCount: photos.length,
                        itemBuilder: (context, idx) {
                          final url = photos[idx];
 
                          return Stack(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: borderColor,
                                  ),
                                  borderRadius:
                                      BorderRadius.circular(8),
                                ),
                                child: ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(6),
                                  child: Image.network(
                                    url.startsWith('http') ? url : ApiService.formatFileUrl(url),
                                    width: double.infinity,
                                    height: double.infinity,
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (_, __, ___) {
                                      return Container(
                                        color: Colors.grey.shade200,
                                        child: const Icon(
                                          Icons.broken_image,
                                          size: 24,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
 
                              // DELETE BUTTON
                              if (!isExisting)
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: GestureDetector(
                                    onTap: () {
                                      // IMPORTANT:
                                      // Do NOT use removeAt()
                                      // because the original list
                                      // can be const.
 
                                      setState(() {
                                        item.componentPhotos = [
                                          ...item.componentPhotos
                                              .take(idx),
                                          ...item.componentPhotos
                                              .skip(idx + 1),
                                        ];
 
                                        if (item.componentPhoto == url) {
                                          item.componentPhoto =
                                              item.componentPhotos
                                                      .isNotEmpty
                                                  ? item.componentPhotos
                                                      .first
                                                  : '';
                                        }
                                      });
 
                                      setDialogState(() {});
                                    },
                                    child: Container(
                                      decoration:
                                          const BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                      ),
                                      padding:
                                          const EdgeInsets.all(4),
                                      child: const Icon(
                                        Icons.delete,
                                        size: 12,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
 
                  // ─────────────────────────────
                  // ADD PHOTO (always available)
                  // ─────────────────────────────
                  ...[
                    const SizedBox(height: 16),
 
                    ElevatedButton.icon(
                      onPressed: uploading
                          ? null
                          : () async {
                              final picked =
                                  await _pickComponentPhotoBytes(context);
 
                              if (picked == null) return;
 
                              setDialogState(() {
                                uploading = true;
                              });
 
                              try {
                                final res =
                                    await ApiService.uploadFile(
                                  '/upload-basic',
                                  picked['name']!,
                                  picked['bytes'] as List<int>,
                                );
 
                                if (res != null &&
                                    res['url'] != null) {
                                  final imageUrl =
                                      res['url'].toString();
 
                                  // Always update local order item photos
                                  setDialogState(() {
                                    item.componentPhotos = [
                                      ...item.componentPhotos,
                                      imageUrl,
                                    ];
                                    if (item.componentPhoto ==
                                            null ||
                                        item.componentPhoto!
                                            .isEmpty) {
                                      item.componentPhoto =
                                          imageUrl;
                                    }
                                    uploading = false;
                                  });
                                  setState(() {});

                                  // If catalog item — also save to backend catalog
                                  if (isExisting &&
                                      _selectedCustomer != null) {
                                    final saved =
                                        await CustomerService
                                            .addComponentPhoto(
                                      customerId:
                                          _selectedCustomer!
                                              .customerId,
                                      componentName: item.name,
                                      photoUrl: imageUrl,
                                      productName:
                                          _productNameController
                                              .text
                                              .trim()
                                              .isNotEmpty
                                          ? _productNameController
                                              .text
                                              .trim()
                                          : null,
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            saved
                                                ? 'Photo saved to catalog'
                                                : 'Photo added locally (catalog sync failed)',
                                          ),
                                          backgroundColor:
                                              saved
                                                  ? Colors.green
                                                  : Colors.orange,
                                        ),
                                      );
                                    }
                                  }
                                } else {
                                  setDialogState(() {
                                    uploading = false;
                                  });
 
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Upload failed: URL not returned',
                                        ),
                                        backgroundColor:
                                            Colors.red,
                                      ),
                                    );
                                  }
                                }
                              } catch (e) {
                                setDialogState(() {
                                  uploading = false;
                                });
 
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Upload failed: $e',
                                      ),
                                      backgroundColor:
                                          Colors.red,
                                    ),
                                  );
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isExisting ? Colors.blue.shade700 : pri,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(8),
                        ),
                      ),
                      icon: uploading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child:
                                  CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              Icons.add_a_photo_outlined,
                              size: 16,
                            ),
                      label: TextWidget(
                        text: uploading
                            ? 'Uploading...'
                            : (isExisting ? 'Add Photo to Catalog' : 'Add Photo'),
                        fontsize: 12,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ],
              ),
            ),
 
            // ─────────────────────────────
            // CLOSE
            // ─────────────────────────────
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const TextWidget(
                  text: 'Close',
                  fontsize: 14,
                ),
              ),
            ],
          );
        },
      );
    },
  );
}
 

  Widget _buildInlinePhotoWidget(OrderItemModel item, bool isExisting) {
    final hasPhotos = item.componentPhotos.isNotEmpty;
    
    Widget content;
    if (hasPhotos) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: item.componentPhotos.take(3).map((ph) {
          return Container(
            margin: const EdgeInsets.only(right: 2),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Image.network(
                ph.startsWith('http') ? ph : ApiService.formatFileUrl(ph),
                width: 24,
                height: 24,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, size: 12, color: Colors.grey),
              ),
            ),
          );
        }).toList(),
      );
    } else {
      content = Icon(
        Icons.add_a_photo_outlined, 
        size: 16, 
        color: _selectedCustomer != null ? Colors.red : Colors.grey
      );
    }

    return Tooltip(
      message: isExisting 
          ? 'View/Add catalog photos' 
          : (hasPhotos ? 'Manage Photos' : 'Upload Photos (Mandatory) *'),
      child: InkWell(
        onTap: () => _showItemPhotosDialog(item, isExisting),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: isExisting 
                  ? Colors.blue.withOpacity(0.5) 
                  : (hasPhotos ? Colors.green : Colors.red)
            ),
            borderRadius: BorderRadius.circular(6),
            color: hasPhotos ? Colors.green.withOpacity(0.05) : Colors.red.withOpacity(0.05),
          ),
          padding: const EdgeInsets.all(4),
          child: content,
        ),
      ),
    );
  }

  Widget _buildInlineDocsWidget(OrderItemModel item, bool isExisting) {
    final docsCount = item.componentDocuments?.length ?? 0;
    final hasDocs = docsCount > 0;

    return Tooltip(
      message: isExisting ? 'View specification drawings' : 'Manage drawing attachments',
      child: InkWell(
        onTap: () => _showItemDocsDialog(item, isExisting),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: isExisting ? Colors.blue.withOpacity(0.3) : borderColor),
            borderRadius: BorderRadius.circular(6),
            color: hasDocs ? Colors.blue.withOpacity(0.05) : Colors.transparent,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.picture_as_pdf_outlined, 
                size: 14, 
                color: hasDocs ? Colors.blue : secText
              ),
              if (hasDocs) ...[
                const SizedBox(width: 4),
                TextWidget(
                  text: '$docsCount', 
                  fontsize: 10, 
                  fontWeight: FontWeight.bold, 
                  color: Colors.blue
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showItemDocsDialog(OrderItemModel item, bool isExisting) {
    bool uploading = false;
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final docs = item.componentDocuments ?? [];
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  Icon(Icons.picture_as_pdf_rounded, color: pri),
                  const SizedBox(width: 8),
                  TextWidget(
                    text: isExisting ? 'Drawing Specs (Read-Only)' : 'Manage Component Drawings',
                    fontsize: titleMedium,
                    fontWeight: bold,
                  ),
                ],
              ),
              content: Container(
                constraints: const BoxConstraints(maxWidth: 400),
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextWidget(
                      text: 'Component: ${item.name}',
                      fontsize: bodySmall,
                      fontWeight: FontWeight.bold,
                      color: secText,
                    ),
                    const SizedBox(height: 12),
                    if (docs.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: TextWidget(text: 'No drawing sheets attached.', fontsize: 12, color: hintColor),
                      )
                    else
                      Container(
                        constraints: const BoxConstraints(maxHeight: 200),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: docs.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, idx) {
                            final doc = docs[idx];
                            final name = doc['name'] ?? 'Drawing';
                            final url = doc['url'] ?? '';
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: lightBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: borderColor),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.description_outlined, size: 16, color: Colors.blue),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextWidget(
                                      text: name,
                                      fontsize: 12,
                                      maxline: 1,
                                      oflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.open_in_new_rounded, size: 16, color: Colors.blue),
                                    onPressed: () {
                                      if (url.isNotEmpty) {
                                        html.window.open(url.startsWith('http') ? url : ApiService.formatFileUrl(url), '_blank');
                                      }
                                    },
                                  ),
                                  if (!isExisting)
                                    IconButton(
                                      icon: Icon(Icons.delete_outline, size: 16, color: error),
                                      onPressed: () {
                                        setState(() {
                                          item.componentDocuments!.removeAt(idx);
                                        });
                                        setDialogState(() {});
                                      },
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    if (!isExisting) ...[
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: uploading
                            ? null
                            : () async {
                                final picked = await pickFileBytes();
                                if (picked == null) return;
                                setDialogState(() => uploading = true);
                                try {
                                  final res = await ApiService.uploadFile(
                                    '/upload-basic',
                                    picked['name']!,
                                    picked['bytes'] as List<int>,
                                  );
                                  if (res != null && res['url'] != null) {
                                    setState(() {
                                      item.componentDocuments ??= [];
                                      item.componentDocuments!.add({
                                        'name': picked['name']!,
                                        'url': res['url'].toString(),
                                      });
                                    });
                                  }
                                } catch (_) {
                                } finally {
                                  setDialogState(() => uploading = false);
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: pri,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: uploading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.upload_file_rounded, size: 16),
                        label: TextWidget(
                          text: uploading ? 'Uploading...' : 'Upload Spec Sheet',
                          fontsize: 12,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const TextWidget(text: 'Close', fontsize: 14),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _loadCustomers() async {
    try {
      final list = await CustomerService.getCustomers();
      if (mounted) {
        setState(() {
          _customersList = list;
          // In edit mode, pre-select customer if matching name found
          if (_isEditMode && _customerNameController.text.isNotEmpty) {
            final matches = _customersList.where(
              (c) => c.name.toLowerCase() == _customerNameController.text.toLowerCase()
            );
            if (matches.isNotEmpty) {
              _selectedCustomer = matches.first;
              if (_productNameController.text.isNotEmpty) {
                final prodMatches = _selectedCustomer!.products.where(
                  (p) => p.name.toLowerCase() == _productNameController.text.toLowerCase()
                );
                if (prodMatches.isNotEmpty) {
                  _selectedProduct = prodMatches.first;
                }
              }
              _refreshAllItemsSpecs();
            }
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _loadGradeMaster() async {
    try {
      final grades = await GradeMasterService.getGrades();
      if (mounted) {
        setState(() {
          _gradeMasterList = grades.map((g) => g.name).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadItemRequirements() async {
    try {
      final reqs = await ItemRequirementService.getItemRequirements();
      if (mounted) {
        setState(() {
          _itemRequirements = reqs;
          _refreshAllItemsSpecs();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadItemMaster() async {
    try {
      final items = await ItemMasterService.getItems();
      if (mounted) {
        setState(() {
          _itemMasterList = items;
          _refreshAllItemsSpecs();
        });
      }
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    _loadGradeMaster();
    _loadCustomers();
    _loadItemRequirements();
    _loadItemMaster();
    _gstPercentageController.addListener(() {
      if (mounted) {
        setState(() {
          _recalculateTotals();
        });
      }
    });
  }

  @override
  void dispose() {
    _customerNameController.dispose();
    _contactPersonController.dispose();
    _customerMobileController.dispose();
    _poNumberController.dispose();
    _modeOfDispatchController.dispose();
    _paymentTermsController.dispose();
    _itemNameController.dispose();
    _itemMaterialRequiredController.dispose();
    _itemHrcRequirementController.dispose();
    _itemRateController.dispose();
    _itemQtyController.dispose();
    _itemAmountController.dispose();
    _gstPercentageController.dispose();
    super.dispose();
  }

  // User manually edits totals now.

  Future<void> _selectDate(BuildContext context, bool isPoDate) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isPoDate ? _poDate : _deliveryDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        if (isPoDate) {
          _poDate = picked;
        } else {
          _deliveryDate = picked;
        }
      });
    }
  }

  void _addItem() {
    final name = _itemNameController.text.trim();
    final matReq = _itemMaterialRequiredController.text.trim();
    final hrcReq = _itemHrcRequirementController.text.trim();
    final rateRaw = _itemRateController.text.trim();
    final qtyRaw = _itemQtyController.text.trim();
    final amountRaw = _itemAmountController.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: const Text('Please enter an Item Name.'), backgroundColor: error),
      );
      return;
    }

    // Photo upload is optional for admin convenience

    final double rate = double.tryParse(rateRaw) ?? 0.0;
    final int qty = int.tryParse(qtyRaw) ?? 0;
    double amount = double.tryParse(amountRaw) ?? 0.0;

    if (amount <= 0.0) {
      if (rate > 0 && qty > 0) {
        amount = rate * qty;
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: const Text('Please enter a valid Amount (greater than 0).'), backgroundColor: error),
        );
        return;
      }
    }

    final resolvedSpecs = _resolveComponentSpecs(name, productName: _selectedProduct != null ? _selectedProduct!.name : null);

    final String resolvedPhoto = _newCompPhotoUrl != null && _newCompPhotoUrl!.isNotEmpty
        ? _newCompPhotoUrl!
        : (_selectedComponent != null && _selectedComponent!.photo.isNotEmpty
            ? _selectedComponent!.photo
            : (resolvedSpecs != null && resolvedSpecs['photo'] != null && resolvedSpecs['photo'].toString().isNotEmpty
                ? resolvedSpecs['photo'].toString()
                : ''));

    final List<String> resolvedPhotos = _newCompPhotoUrl != null && _newCompPhotoUrl!.isNotEmpty
        ? [_newCompPhotoUrl!]
        : (_selectedComponent != null && (_selectedComponent!.photos.isNotEmpty || _selectedComponent!.photo.isNotEmpty)
            ? List<String>.from(_selectedComponent!.photos.isNotEmpty ? _selectedComponent!.photos : [_selectedComponent!.photo])
            : (resolvedSpecs != null && resolvedSpecs['photos'] != null && (resolvedSpecs['photos'] as List).isNotEmpty
                ? List<String>.from(resolvedSpecs['photos'])
                : (resolvedPhoto.isNotEmpty ? [resolvedPhoto] : const <String>[])));

    final List<Map<String, String>> resolvedDocs = _newCompDocs.isNotEmpty
        ? List<Map<String, String>>.from(_newCompDocs)
        : (_selectedComponent != null && _selectedComponent!.documents.isNotEmpty
            ? _selectedComponent!.documents.map((d) => {'name': d.name, 'url': d.url}).toList()
            : (resolvedSpecs != null && resolvedSpecs['documents'] != null
                ? List<Map<String, String>>.from(resolvedSpecs['documents'])
                : const <Map<String, String>>[]));

    final String finalMatReq = matReq.isNotEmpty
        ? matReq
        : (resolvedSpecs != null && resolvedSpecs['materialRequired'] != null
            ? resolvedSpecs['materialRequired'].toString()
            : '');

    final String finalHrcReq = hrcReq.isNotEmpty
        ? hrcReq
        : (resolvedSpecs != null && resolvedSpecs['hrcRequirement'] != null
            ? resolvedSpecs['hrcRequirement'].toString()
            : '');

    setState(() {
      _items.add(OrderItemModel(
        name: name,
        rate: rate,
        quantity: qty,
        amount: amount,
        materialRequired: finalMatReq,
        hrcRequirement: finalHrcReq,
        productName: _selectedProduct != null ? _selectedProduct!.name : name,
        componentPhoto: resolvedPhoto,
        componentPhotos: resolvedPhotos,
        componentDocuments: resolvedDocs,
      ));
      _recalculateTotals();
      _itemNameController.clear();
      _itemMaterialRequiredController.clear();
      _itemHrcRequirementController.clear();
      _itemRateController.clear();
      _itemQtyController.clear();
      _itemAmountController.clear();
      
      // Clear catalog state variables
      _newCompPhotoUrl = null;
      _newCompPhotoName = null;
      _newCompDocs = [];
      _selectedComponent = null;
      _isNewComponent = false;
    });
  }

  void _recalculateTotals() {
    double subTotal = 0.0;
    for (final item in _items) {
      subTotal += item.amount;
    }
    final gstPercent = double.tryParse(_gstPercentageController.text) ?? 18.0;
    final gstAmount = subTotal * (gstPercent / 100.0);
    final totalAmount = subTotal + gstAmount;

    _subTotalController.text = subTotal.toStringAsFixed(2);
    _gstAmountController.text = gstAmount.toStringAsFixed(2);
    _totalAmountController.text = totalAmount.toStringAsFixed(2);
  }

  void _removeItem(int index) {
    setState(() {
      _items.removeAt(index);
      _recalculateTotals();
    });
  }

  // ── Frontend OCR / Extraction Auto-Fill ──────────────────────────────────
  void _applyExtractedData(ExtractedDocumentData data) {
    print('\n📥 [ORDER_ENTRY_VIEW] _applyExtractedData called with extracted fields:');
    print('   • Party Name   : "${data.partyName}"');
    print('   • PO Number    : "${data.documentNumber}"');
    print('   • PO Date      : "${data.documentDate}"');
    print('   • Delivery Date: "${data.deliveryOrDueDate}"');
    print('   • GSTIN        : "${data.gstin}"');
    print('   • Mobile       : "${data.mobile}"');
    print('   • Items Count  : ${data.items.length}');

    setState(() {
      if (data.partyName.isNotEmpty) {
        _customerNameController.text = data.partyName;
        final matches = _customersList.where((c) =>
            c.name.toLowerCase().contains(data.partyName.toLowerCase()) ||
            data.partyName.toLowerCase().contains(c.name.toLowerCase()));
        if (matches.isNotEmpty) {
          _selectedCustomer = matches.first;
          print('   ✅ Matched existing customer in dropdown: ${_selectedCustomer?.name}');
        }
      }
      if (data.contactPerson.isNotEmpty) {
        _contactPersonController.text = data.contactPerson;
      }
      if (data.documentNumber.isNotEmpty) {
        _poNumberController.text = data.documentNumber;
      }
      if (data.mobile.isNotEmpty) {
        _customerMobileController.text = data.mobile;
      }
      if (data.gstin.isNotEmpty) {
        _customerGSTINController.text = data.gstin;
      }
      if (data.dispatchMode.isNotEmpty) {
        _modeOfDispatchController.text = data.dispatchMode;
      }
      if (data.documentDate.isNotEmpty) {
        try {
          final parts = data.documentDate.split('-');
          if (parts.length == 3) {
            final y = int.parse(parts[0]);
            final m = int.parse(parts[1]);
            final d = int.parse(parts[2]);
            _poDate = DateTime(y, m, d);
          }
        } catch (_) {}
      }
      if (data.deliveryOrDueDate.isNotEmpty) {
        try {
          final parts = data.deliveryOrDueDate.split('-');
          if (parts.length == 3) {
            final y = int.parse(parts[0]);
            final m = int.parse(parts[1]);
            final d = int.parse(parts[2]);
            _deliveryDate = DateTime(y, m, d);
          }
        } catch (_) {}
      }
      if (data.items.isNotEmpty) {
        _items.clear();
        for (final it in data.items) {
          final qty = it.quantity.round();
          _items.add(OrderItemModel(
            name: it.description,
            materialRequired: it.materialRequired,
            hrcRequirement: it.hrcRequirement,
            rate: it.rate,
            quantity: qty > 0 ? qty : 1,
            amount: it.amount > 0 ? it.amount : (it.rate * (qty > 0 ? qty : 1)),
          ));
        }
        _refreshAllItemsSpecs();
        print('   ✅ Populated ${_items.length} item(s) into Order Items table');
      }

      if (_gstPercentageController.text.trim().isEmpty) {
        _gstPercentageController.text = '18';
      }
      _recalculateTotals();

      if (data.subtotal != null && data.subtotal! > 0) {
        _subTotalController.text = data.subtotal!.toStringAsFixed(2);
      }
      if (data.taxAmount != null && data.taxAmount! > 0) {
        _gstAmountController.text = data.taxAmount!.toStringAsFixed(2);
      }
      if (data.grandTotal != null && data.grandTotal! > 0) {
        _totalAmountController.text = data.grandTotal!.toStringAsFixed(2);
      }
    });
    print('📥 [ORDER_ENTRY_VIEW] Form state update complete (Subtotal: ${_subTotalController.text}, GST: ${_gstAmountController.text}, Total: ${_totalAmountController.text})!\n');
  }

  // ── File Upload ────────────────────────────────────────────────────
  Future<void> _uploadFile() async {
    final pickedData = await pickFileBytes();
    if (pickedData == null) return; // User cancelled

    setState(() {
      _isUploading = true;
    });

    try {
      final res = await ApiService.uploadFile(
        '/upload',
        pickedData['name']!,
        pickedData['bytes'] as List<int>,
      );

      setState(() {
        _uploadedFileName = res['filename']; // Keep saved backend filename
        _isUploading = false;
        
        final data = res['extractedData'] ?? {};
        if (data['customerName'] != null) {
            _customerNameController.text = data['customerName'];
        }
        if (data['partyName'] != null) {
            _contactPersonController.text = data['partyName'];
        }
        if (data['poNumber'] != null) {
            _poNumberController.text = data['poNumber'];
        }
        if (data['customerPhone'] != null) {
            _customerMobileController.text = data['customerPhone'];
        }
        if (data['customerEmail'] != null) {
            _customerEmailController.text = data['customerEmail'];
        }
        if (data['customerGSTIN'] != null) {
            _customerGSTINController.text = data['customerGSTIN'];
        }
        if (data['customerAddress'] != null) {
            _customerAddressController.text = data['customerAddress'];
        }
        
        if (data['date'] != null) {
            try {
                // expecting DD-MM-YYYY format from backend regex
                final parts = data['date'].toString().split('-');
                if (parts.length == 3) {
                    final day = int.parse(parts[0]);
                    final month = int.parse(parts[1]);
                    final year = int.parse(parts[2]);
                    _poDate = DateTime(year, month, day);
                }
            } catch (_) {}
        }
        
        if (data['items'] != null && data['items'] is List) {
            _items.clear();
            for (var item in data['items']) {
                print("RAW ITEM EXTRACTED: $item");
                final nosVal = double.tryParse(item['nos']?.toString() ?? '0')?.round() ?? 0;
                final qtyVal = double.tryParse(item['qty']?.toString() ?? '0')?.round() ?? 0;
                print("PARSED nosVal: $nosVal, qtyVal: $qtyVal");
                final finalQty = nosVal > 0 ? nosVal : qtyVal;
                print("CHOSEN QUANTITY FOR ITEM: $finalQty");
                _items.add(OrderItemModel(
                    name: item['name'] ?? '',
                    rate: double.tryParse(item['rate']?.toString() ?? '0') ?? 0.0,
                    quantity: finalQty,
                    amount: double.tryParse(item['amount']?.toString() ?? '0') ?? 0.0,
                    materialRequired: item['materialRequired'] ?? item['grade'] ?? '',
                    hrcRequirement: item['hrcRequirement'] ?? '',
                ));
            }
            if (data['customerName'] != null) {
              final matches = _customersList.where(
                (c) => c.name.toLowerCase() == data['customerName'].toString().toLowerCase()
              );
              if (matches.isNotEmpty) {
                _selectedCustomer = matches.first;
              }
            }
            _refreshAllItemsSpecs();
        }
        
        if (data['subTotal'] != null) {
            _subTotalController.text = data['subTotal'].toString();
        }
        if (data['gst'] != null) {
            _gstAmountController.text = data['gst'].toString();
        }
        if (data['gstPercentage'] != null) {
            _gstPercentageController.text = data['gstPercentage'].toString();
        }
        if (data['totalAmount'] != null) {
            _totalAmountController.text = data['totalAmount'].toString();
        }
        if (data['paymentTerms'] != null) {
            _paymentTermsController.text = data['paymentTerms'].toString();
        }
        if (data['modeOfDispatch'] != null) {
            _modeOfDispatchController.text = data['modeOfDispatch'].toString();
        }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Uploaded "${pickedData['name']}" and extracted details successfully!'),
        backgroundColor: Colors.green,
      ),
    );
  } catch (e) {
    setState(() {
      _isUploading = false;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to upload file: $e'),
          backgroundColor: error,
        ),
      );
    }
  }
}

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one item to the order.')),
      );
      return;
    }

    // Photo upload is optional for admin convenience

    setState(() => _submitting = true);

    final totalQty = _items.fold(0, (sum, i) => sum + i.quantity);
    final parentProductName = _productNameController.text.trim();

    final updatedItems = _items.map((item) {
      return item.copyWith(
        productName: parentProductName,
      );
    }).toList();

    final finalOrder = OrderModel(
      orderId: _isEditMode && _editingOrderId != null
          ? _editingOrderId!
          : 'ORD-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}',
      customerId: _selectedCustomer != null
          ? _selectedCustomer!.customerId
          : 'C-${DateTime.now().millisecondsSinceEpoch.toString().substring(10)}',
      customerName: _customerNameController.text.trim(),
      contactPerson: _contactPersonController.text.trim().isNotEmpty ? _contactPersonController.text.trim() : null,
      customerMobile: _customerMobileController.text.trim().isNotEmpty ? _customerMobileController.text.trim() : null,
      customerEmail: _customerEmailController.text.trim().isNotEmpty ? _customerEmailController.text.trim() : null,
      customerGSTIN: _customerGSTINController.text.trim().isNotEmpty ? _customerGSTINController.text.trim() : null,
      customerAddress: _customerAddressController.text.trim().isNotEmpty ? _customerAddressController.text.trim() : null,
      productName: parentProductName,
      quantity: totalQty,
      orderDate: _isEditMode && _originalOrderDate != null ? _originalOrderDate! : DateTime.now(),
      deliveryDate: _deliveryDate,
      status: _isEditMode ? _originalStatus : 'Scheduled',
      currentStep: _isEditMode ? _originalCurrentStep : 2,
      poNumber: _poNumberController.text.trim(),
      poDate: _poDate,
      items: updatedItems,
      subTotal: double.tryParse(_subTotalController.text) ?? 0.0,
      gst: double.tryParse(_gstAmountController.text) ?? 0.0,
      totalAmount: double.tryParse(_totalAmountController.text) ?? 0.0,
      modeOfDispatch: _modeOfDispatchController.text.trim(),
      paymentTerms: _paymentTermsController.text.trim(),
      attachmentName: _uploadedFileName,
    );

    try {
      if (_isEditMode) {
        await OrderService.updateOrder(finalOrder);
      } else {
        await OrderService.createOrder(finalOrder);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isEditMode ? 'Order updated successfully.' : 'Purchase order submitted successfully.'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pushReplacementNamed(context, '/orders/customer');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = !kIsWeb || Responsive.isMobile(context);

    return AppShell(
      pageTitle: _isEditMode ? 'Update Order' : 'Add New Order',
      userName: 'Admin User',
      userRole: 'admin',
      selectedIndex: 3,
      onBack: () => Navigator.pushReplacementNamed(context, '/orders/customer'),
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          SingleActivator(LogicalKeyboardKey.keyS, control: true): _submit,
          SingleActivator(LogicalKeyboardKey.keyS, meta: true): _submit,
          SingleActivator(LogicalKeyboardKey.enter, alt: true): _submit,
        },
        child: Focus(
          autofocus: true,
          child: Stack(
        children: [
          SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 14 : 20,
              isMobile ? 14 : 20,
              isMobile ? 14 : 20,
              isMobile ? 48 : 28,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildUploadSection(isMobile: isMobile),
                  const SizedBox(height: 20),
                  _buildPOFormCard(isMobile: isMobile),
                  const SizedBox(height: 20),
                  _buildItemsGridCard(isMobile: isMobile),
                  const SizedBox(height: 24),
                  _buildSubmitButton(isMobile: isMobile),
                  if (isMobile) const SizedBox(height: 16),
                ],
              ),
            ),
          ),
          if (_submitting || _isExtractingDoc || _isUploading)
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.55),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(color: Colors.black26, blurRadius: 20, offset: Offset(0, 6)),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 44,
                          height: 44,
                          child: CircularProgressIndicator(strokeWidth: 3.5),
                        ),
                        const SizedBox(height: 18),
                        TextWidget(
                          text: (_isExtractingDoc || _isUploading)
                              ? (isMobile ? 'Scanning & Auto-Filling Order...' : 'Extracting Order Data...')
                              : (_isEditMode ? 'Updating Order...' : 'Creating New Order...'),
                          fontsize: bodyMedium,
                          fontWeight: bold,
                          color: priText,
                        ),
                        const SizedBox(height: 6),
                        TextWidget(
                          text: (_isExtractingDoc || _isUploading)
                              ? (isMobile
                                  ? 'Please wait while reading and extracting document...'
                                  : 'Please wait while AI extracts PO, items, and customer details.')
                              : 'Please wait while order details are saved.',
                          fontsize: bodySmall,
                          color: secText,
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
    ),
    );
  }

  Widget _buildUploadSection({bool isMobile = false}) {
    if (isMobile) {
      return DocumentUploadExtractCard(
        title: 'Scan & Auto-Fill Customer Order',
        subtitle: 'Upload PO (PDF/Photo) to auto-fill fields & items',
        onExtracted: _applyExtractedData,
        onLoadingChanged: (loading, msg) {
          if (mounted) setState(() => _isExtractingDoc = loading);
        },
      );
    }

    final fileUploaded = _uploadedFileName != null && _uploadedFileName!.isNotEmpty;

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: fileUploaded ? success : borderColor,
          width: fileUploaded ? 1.5 : 1,
        ),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.upload_file_rounded,
                  color: fileUploaded ? success : pri, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: TextWidget(
                  text: 'Upload Purchase Order',
                  fontsize: isMobile ? bodyMedium : bodyLarge,
                  fontWeight: semiBold,
                  color: priText,
                  oflow: TextOverflow.ellipsis,
                ),
              ),
              if (fileUploaded) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: success.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle_rounded, color: success, size: 14),
                      const SizedBox(width: 4),
                      TextWidget(
                          text: 'Scanned',
                          fontsize: bodySmall,
                          fontWeight: semiBold,
                          color: success),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          TextWidget(
            text: 'Upload a photo or file of your customer purchase order to auto-fill all fields.',
            fontsize: bodySmall,
            fontWeight: normal,
            color: secText,
          ),
          const SizedBox(height: 10),
          // ─── AI Warning Banner (shown after scan) ──────────────────────
          if (fileUploaded) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFD54F), width: 1.2),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      color: Color(0xFFF9A825), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Note: AI extracts data automatically from the uploaded document. '
                          'Please review all extracted information before saving, as OCR or AI may occasionally make mistakes.',
                      style: TextStyle(
                          fontSize: bodySmall,
                          color: const Color(0xFF795548),
                          fontWeight: normal),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (_isUploading)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.document_scanner_rounded, color: pri, size: 28),
                        const SizedBox(width: 10),
                        TextWidget(
                            text: 'Scanning Order File...',
                            fontsize: bodyMedium,
                            fontWeight: semiBold,
                            color: pri),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      color: pri,
                      backgroundColor: lightBg,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              ),
            )
          else if (fileUploaded)
            _buildUploadedState()
          else
            _buildUploadButton(),
        ],
      ),
    );
  }

  Widget _buildUploadButton() {
    return GestureDetector(
      onTap: _uploadFile,
      child: Container(
        height: 80,
        width: double.infinity,
        decoration: BoxDecoration(
          color: lightBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.upload_file_rounded, color: pri, size: 30),
            const SizedBox(height: 6),
            TextWidget(
              text: 'Upload Order File',
              fontsize: bodySmall,
              fontWeight: semiBold,
              color: pri,
            ),
            TextWidget(
              text: 'PDF, JPG, PNG supported',
              fontsize: bodySmall,
              fontWeight: normal,
              color: secText,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUploadedState() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: success.withOpacity(0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.insert_drive_file_rounded, color: success, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: TextWidget(
              text: _uploadedFileName ?? 'Document uploaded successfully.',
              fontsize: bodySmall,
              fontWeight: semiBold,
              color: success,
            ),
          ),
          GestureDetector(
            onTap: () {
              _customerNameController.clear();
              _contactPersonController.clear();
              _poNumberController.clear();
              _customerMobileController.clear();
              _customerEmailController.clear();
              _customerGSTINController.clear();
              _customerAddressController.clear();
              _subTotalController.clear();
              _gstAmountController.clear();
              _gstPercentageController.clear();
              _totalAmountController.clear();
              _paymentTermsController.clear();
              _modeOfDispatchController.clear();
              setState(() {
                _uploadedFileName = null;
                _items.clear();
                _poDate = DateTime.now();
              });
            },
            child: TextWidget(
                text: 'Clear',
                fontsize: bodySmall,
                fontWeight: semiBold,
                color: error),
          ),
        ],
      ),
    );
  }

  Widget _buildPOFormCard({bool isMobile = false}) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextWidget(text: 'Customer Details', fontsize: headlinelittleSmall, fontWeight: bold, color: priText),
          const SizedBox(height: 20),
          Headingtextwidget(text1: 'Company Name', text3: '*'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: lightBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderColor),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: _selectedCustomer != null ? _selectedCustomer!.name : (_customerNameController.text.isNotEmpty ? 'custom_entry' : null),
                      hint: const TextWidget(text: 'Select Customer *', fontsize: 14),
                      items: [
                        ..._customersList.map((c) => DropdownMenuItem<String>(
                              value: c.name,
                              child: TextWidget(text: c.name, fontsize: 14),
                            )),
                        const DropdownMenuItem<String>(
                          value: 'custom_entry',
                          child: TextWidget(text: '+ Add New Customer / Direct Entry', fontsize: 14, fontWeight: FontWeight.bold, color: Colors.blue),
                        ),
                      ],
                      onChanged: (val) {
                        setState(() {
                          if (val == 'custom_entry') {
                            _selectedCustomer = null;
                            _customerNameController.clear();
                            _contactPersonController.clear();
                            _customerMobileController.clear();
                            _customerEmailController.clear();
                            _customerAddressController.clear();
                            _customerGSTINController.clear();
                          } else {
                            _selectedCustomer = _customersList.firstWhere((c) => c.name == val);
                            _customerNameController.text = _selectedCustomer!.name;
                            _contactPersonController.text = _selectedCustomer!.contactPerson ?? '';
                            _customerMobileController.text = _selectedCustomer!.mobile;
                            _customerEmailController.text = _selectedCustomer!.email ?? '';
                            _customerAddressController.text = _selectedCustomer!.address ?? '';
                            _customerGSTINController.text = _selectedCustomer!.gstNumber ?? '';
                          }
                          _selectedProduct = null;
                          _selectedComponent = null;
                          _isNewComponent = false;
                          _refreshAllItemsSpecs();
                        });
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_selectedCustomer == null) ...[
            const SizedBox(height: 12),
            Headingtextwidget(text1: 'New Company Name', text3: '*'),
            const SizedBox(height: 8),
            InputTextField(
              controller: _customerNameController,
              hintText: 'e.g. Signet Conductors Pvt Ltd',
              enabled: true,
              isValidatorEnable: true,
              validator: (value) => value == null || value.isEmpty ? 'Required' : null,
            ),
          ],
          const SizedBox(height: 16),

          // Party Name & Mobile Number
          if (isMobile) ...[
            Headingtextwidget(text1: 'Party Name'),
            const SizedBox(height: 8),
            InputTextField(
              controller: _contactPersonController,
              hintText: 'e.g. Akash',
              enabled: true,
            ),
            const SizedBox(height: 16),
            Headingtextwidget(text1: 'Customer Mobile Number'),
            const SizedBox(height: 8),
            InputTextField(
              controller: _customerMobileController,
              hintText: 'e.g. +91 9988776655',
              keyboardType: TextInputType.phone,
              enabled: true,
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Party Name'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _contactPersonController,
                        hintText: 'e.g. Akash',
                        enabled: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Customer Mobile Number'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _customerMobileController,
                        hintText: 'e.g. +91 9988776655',
                        keyboardType: TextInputType.phone,
                        enabled: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Headingtextwidget(text1: 'Product Name (For components being built)', text3: '*'),
          const SizedBox(height: 8),
          if (_selectedCustomer != null) ...[
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: lightBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderColor),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedProduct != null ? _selectedProduct!.name : (_productNameController.text.isNotEmpty ? 'custom_product' : null),
                        hint: const TextWidget(text: 'Select Catalog Product *', fontsize: 14),
                        items: [
                          ..._selectedCustomer!.products.map((p) => DropdownMenuItem<String>(
                                value: p.name,
                                child: TextWidget(text: p.name, fontsize: 14),
                              )),
                          const DropdownMenuItem<String>(
                            value: 'custom_product',
                            child: TextWidget(text: '+ Add New Product / Custom', fontsize: 14, fontWeight: FontWeight.bold, color: Colors.blue),
                          ),
                        ],
                        onChanged: (val) {
                          setState(() {
                            if (val == 'custom_product') {
                              _selectedProduct = null;
                              _productNameController.clear();
                            } else {
                              _selectedProduct = _selectedCustomer!.products.firstWhere((p) => p.name == val);
                              _productNameController.text = _selectedProduct!.name;
                            }
                            _refreshAllItemsSpecs();
                          });
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (_selectedCustomer == null || _selectedProduct == null) ...[
            InputTextField(
              controller: _productNameController,
              hintText: 'e.g. Magnus .32',
              enabled: true,
              isValidatorEnable: true,
              validator: (value) => value == null || value.isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 16),

          // PO / Reference Number & PO Date
          if (isMobile) ...[
            Headingtextwidget(text1: 'PO / Reference Number', text3: '*'),
            const SizedBox(height: 8),
            InputTextField(
              controller: _poNumberController,
              hintText: 'e.g. SA/PO/2026-27/052',
              enabled: true,
              isValidatorEnable: true,
              validator: (value) => value == null || value.isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 16),
            Headingtextwidget(text1: 'PO Date', text3: '*'),
            const SizedBox(height: 8),
            InkWell(
              onTap: () => _selectDate(context, true),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  border: Border.all(color: borderColor),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextWidget(
                      text: '${_poDate.day}/${_poDate.month}/${_poDate.year}',
                      fontsize: bodyMedium,
                      color: priText,
                    ),
                    Icon(Icons.calendar_today_rounded, size: 16, color: pri),
                  ],
                ),
              ),
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'PO / Reference Number', text3: '*'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _poNumberController,
                        hintText: 'e.g. SA/PO/2026-27/052',
                        enabled: true,
                        isValidatorEnable: true,
                        validator: (value) => value == null || value.isEmpty ? 'Required' : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'PO Date', text3: '*'),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () => _selectDate(context, true),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            border: Border.all(color: borderColor),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextWidget(
                                text: '${_poDate.day}/${_poDate.month}/${_poDate.year}',
                                fontsize: bodyMedium,
                                color: priText,
                              ),
                              Icon(Icons.calendar_today_rounded, size: 16, color: pri),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),

          // Mode of Dispatch & Delivery Date
          if (isMobile) ...[
            Headingtextwidget(text1: 'Mode of Dispatch'),
            const SizedBox(height: 8),
            InputTextField(
              controller: _modeOfDispatchController,
              hintText: 'e.g. By Courier',
              enabled: true,
            ),
            const SizedBox(height: 16),
            Headingtextwidget(text1: 'Delivery Date', text3: '*'),
            const SizedBox(height: 8),
            InkWell(
              onTap: () => _selectDate(context, false),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  border: Border.all(color: borderColor),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextWidget(
                      text: '${_deliveryDate.day}/${_deliveryDate.month}/${_deliveryDate.year}',
                      fontsize: bodyMedium,
                      color: priText,
                    ),
                    Icon(Icons.calendar_today_rounded, size: 16, color: pri),
                  ],
                ),
              ),
            ),
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Mode of Dispatch'),
                      const SizedBox(height: 8),
                      InputTextField(
                        controller: _modeOfDispatchController,
                        hintText: 'e.g. By Courier',
                        enabled: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Headingtextwidget(text1: 'Delivery Date', text3: '*'),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () => _selectDate(context, false),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            border: Border.all(color: borderColor),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextWidget(
                                text: '${_deliveryDate.day}/${_deliveryDate.month}/${_deliveryDate.year}',
                                fontsize: bodyMedium,
                                color: priText,
                              ),
                              Icon(Icons.calendar_today_rounded, size: 16, color: pri),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Headingtextwidget(text1: 'Payment Terms'),
          const SizedBox(height: 8),
          InputTextField(
            controller: _paymentTermsController,
            hintText: 'e.g. Within 30 days from delivery',
            enabled: true,
          ),
        ],
      ),
    );
  }

  Widget _buildItemsGridCard({bool isMobile = false}) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 8)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextWidget(
                text: 'Order Line Items',
                fontsize: headlinelittleSmall,
                fontWeight: bold,
                color: priText,
              ),
              if (isMobile && _items.isNotEmpty)
                TextWidget(
                  text: 'Swipe ➔',
                  fontsize: 11,
                  color: secText,
                  fontWeight: medium,
                ),
            ],
          ),
          const SizedBox(height: 16),
          // --- Items List ---
          if (_items.isNotEmpty)
            Container(
              constraints: const BoxConstraints(maxHeight: 300),
              child: SingleChildScrollView(
                scrollDirection: Axis.vertical,
                child: isMobile
                    ? SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 700),
                          child: _buildItemsTableWidget(),
                        ),
                      )
                    : _buildItemsTableWidget(),
              ),
            )
          else
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: TextWidget(
                  text: 'No items added. Add items manually below or scan a document.',
                  fontsize: bodySmall,
                  color: secText,
                ),
              ),
            ),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 16),
          // --- Manual Add Form ---
          TextWidget(
            text: 'Add Item Manually',
            fontsize: bodyMedium,
            fontWeight: bold,
            color: priText,
          ),
          const SizedBox(height: 12),
          Column(
            children: [
              if (_selectedCustomer != null) ...[
                if (isMobile) ...[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const TextWidget(text: 'Select Product *', fontsize: 11, fontWeight: FontWeight.bold),
                      const SizedBox(height: 6),
                      _buildProductDropdown(),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const TextWidget(text: 'Select Component *', fontsize: 11, fontWeight: FontWeight.bold),
                      const SizedBox(height: 6),
                      _buildComponentDropdown(),
                    ],
                  ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const TextWidget(text: 'Select Product *', fontsize: 11, fontWeight: FontWeight.bold),
                            const SizedBox(height: 6),
                            _buildProductDropdown(),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const TextWidget(text: 'Select Component *', fontsize: 11, fontWeight: FontWeight.bold),
                            const SizedBox(height: 6),
                            _buildComponentDropdown(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
              ],
              if (_selectedCustomer == null || _isNewComponent || _selectedProduct == null) ...[
                if (isMobile) ...[
                  if (_selectedCustomer != null && _selectedProduct == null) ...[
                    InputTextField(
                      controller: _itemNameController,
                      hintText: 'Product Name (e.g. Magnus .32)',
                      enabled: true,
                    ),
                    const SizedBox(height: 12),
                  ],
                  InputTextField(
                    controller: _itemNameController,
                    hintText: 'Component Name (e.g. Trigger)',
                    enabled: true,
                  ),
                ] else ...[
                  Row(
                    children: [
                      if (_selectedCustomer != null && _selectedProduct == null) ...[
                        Expanded(
                          child: InputTextField(
                            controller: _itemNameController,
                            hintText: 'Product Name (e.g. Magnus .32)',
                            enabled: true,
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: InputTextField(
                          controller: _itemNameController,
                          hintText: 'Component Name (e.g. Trigger)',
                          enabled: true,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                if (_selectedCustomer != null) ...[
                  if (isMobile) ...[
                    _buildPhotoUploadBox(),
                    const SizedBox(height: 10),
                    _buildDocsUploadBox(),
                  ] else ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _buildPhotoUploadBox()),
                        const SizedBox(width: 12),
                        Expanded(child: _buildDocsUploadBox()),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                ],
              ],
              if (isMobile) ...[
                _buildMaterialDropdownOrInput(),
                const SizedBox(height: 12),
                InputTextField(
                  controller: _itemHrcRequirementController,
                  hintText: 'HRC Req. (e.g. 45-50 HRC)',
                  enabled: true,
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(child: _buildMaterialDropdownOrInput()),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InputTextField(
                        controller: _itemHrcRequirementController,
                        hintText: 'HRC Req. (e.g. 45-50 HRC)',
                        enabled: true,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              if (isMobile) ...[
                Row(
                  children: [
                    Expanded(
                      child: InputTextField(
                        controller: _itemRateController,
                        hintText: 'Rate (₹)',
                        keyboardType: TextInputType.number,
                        enabled: true,
                        isValidatorEnable: true,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: InputTextField(
                        controller: _itemQtyController,
                        hintText: 'Qty',
                        keyboardType: TextInputType.number,
                        enabled: true,
                        isValidatorEnable: true,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: InputTextField(
                        controller: _itemAmountController,
                        hintText: 'Amt (₹)',
                        keyboardType: TextInputType.number,
                        enabled: true,
                        isValidatorEnable: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton.icon(
                    onPressed: _addItem,
                    icon: const Icon(Icons.add_rounded, size: 20, color: Colors.white),
                    label: const Text('Add Item to Order', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: pri,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: InputTextField(
                        controller: _itemRateController,
                        hintText: 'Rate (Rs)',
                        keyboardType: TextInputType.number,
                        enabled: true,
                        isValidatorEnable: true,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: InputTextField(
                        controller: _itemQtyController,
                        hintText: 'Qty',
                        keyboardType: TextInputType.number,
                        enabled: true,
                        isValidatorEnable: true,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: InputTextField(
                        controller: _itemAmountController,
                        hintText: 'Amount (Rs)',
                        keyboardType: TextInputType.number,
                        enabled: true,
                        isValidatorEnable: true,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: Icon(Icons.add_circle, color: pri, size: 36),
                      onPressed: _addItem,
                    ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),
          // --- Totals calculations ---
          Container(
            padding: EdgeInsets.all(isMobile ? 12 : 16),
            decoration: BoxDecoration(
              color: lightBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextWidget(text: 'Subtotal:', fontsize: bodyMedium, color: priText),
                    SizedBox(
                      width: 120,
                      height: 40,
                      child: TextField(
                        controller: _subTotalController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.all(8)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: TextWidget(
                              text: 'GST (%) Extra:',
                              fontsize: bodyMedium,
                              color: priText,
                              oflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 55,
                            height: 40,
                            child: TextField(
                              controller: _gstPercentageController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.all(8)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 120,
                      height: 40,
                      child: TextField(
                        controller: _gstAmountController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.all(8)),
                      ),
                    ),
                  ],
                ),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextWidget(text: 'Total Amount:', fontsize: bodyMedium, fontWeight: bold, color: priText),
                    SizedBox(
                      width: 120,
                      height: 40,
                      child: TextField(
                        controller: _totalAmountController,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.all(8)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: lightBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: _selectedProduct != null ? _selectedProduct!.name : null,
          hint: const TextWidget(text: 'Choose Product', fontsize: 13),
          items: [
            ..._selectedCustomer!.products.map((p) => DropdownMenuItem<String>(
                  value: p.name,
                  child: TextWidget(text: p.name, fontsize: 13),
                )),
            const DropdownMenuItem<String>(
              value: 'new_product',
              child: TextWidget(text: '+ Add New Product', fontsize: 13, fontWeight: FontWeight.bold, color: Colors.blue),
            ),
          ],
          onChanged: (val) {
            setState(() {
              if (val == 'new_product') {
                _selectedProduct = null;
                _selectedComponent = null;
                _isNewComponent = true;
                _itemNameController.clear();
              } else {
                _selectedProduct = _selectedCustomer!.products.firstWhere((p) => p.name == val);
                _selectedComponent = null;
                _isNewComponent = false;
                _itemNameController.clear();
              }
            });
          },
        ),
      ),
    );
  }

  Widget _buildComponentDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: lightBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: _selectedComponent != null ? _selectedComponent!.name : null,
          hint: const TextWidget(text: 'Choose Component', fontsize: 13),
          items: [
            if (_selectedProduct != null)
              ..._selectedProduct!.components.map((c) => DropdownMenuItem<String>(
                    value: c.name,
                    child: TextWidget(text: c.name, fontsize: 13),
                  )),
            const DropdownMenuItem<String>(
              value: 'new_component',
              child: TextWidget(text: '+ Add New Component', fontsize: 13, fontWeight: FontWeight.bold, color: Colors.blue),
            ),
          ],
          onChanged: (val) {
            setState(() {
              if (val == 'new_component') {
                _selectedComponent = null;
                _isNewComponent = true;
                _itemNameController.clear();
              } else {
                _selectedComponent = _selectedProduct!.components.firstWhere((c) => c.name == val);
                _itemNameController.text = _selectedComponent!.name;
                _isNewComponent = false;
                final specs = _resolveComponentSpecs(_selectedComponent!.name, productName: _selectedProduct?.name);
                if (specs != null) {
                  if (_itemMaterialRequiredController.text.isEmpty && specs['materialRequired'] != null && specs['materialRequired'].toString().isNotEmpty) {
                    _itemMaterialRequiredController.text = specs['materialRequired'].toString();
                  }
                  if (_itemHrcRequirementController.text.isEmpty && specs['hrcRequirement'] != null && specs['hrcRequirement'].toString().isNotEmpty) {
                    _itemHrcRequirementController.text = specs['hrcRequirement'].toString();
                  }
                }
              }
            });
          },
        ),
      ),
    );
  }

  Widget _buildPhotoUploadBox() {
    return GestureDetector(
      onTap: _uploadingNewCompPhoto ? null : () async {
        final picked = await pickFileBytes();
        if (picked == null) return;
        setState(() => _uploadingNewCompPhoto = true);
        try {
          final res = await ApiService.uploadFile(
            '/upload-basic',
            picked['name']!,
            picked['bytes'] as List<int>,
          );
          if (res != null && res['url'] != null) {
            setState(() {
              _uploadingNewCompPhoto = false;
              _newCompPhotoUrl = res['url'].toString();
              _newCompPhotoName = picked['name']!;
            });
          } else {
            setState(() => _uploadingNewCompPhoto = false);
          }
        } catch (_) {
          setState(() => _uploadingNewCompPhoto = false);
        }
      },
      child: Container(
        height: 55,
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _newCompPhotoUrl != null ? success : borderColor),
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: _uploadingNewCompPhoto
            ? const CircularProgressIndicator(strokeWidth: 2)
            : _newCompPhotoUrl != null
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle_rounded, color: success, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextWidget(
                          text: _newCompPhotoName ?? 'Photo selected',
                          fontsize: 11,
                          color: success,
                          oflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.camera_alt_outlined, color: secText, size: 18),
                      const SizedBox(height: 4),
                      const TextWidget(text: 'Mandatory Component Photo *', fontsize: 10, fontWeight: FontWeight.bold),
                    ],
                  ),
      ),
    );
  }

  Widget _buildDocsUploadBox() {
    return GestureDetector(
      onTap: _uploadingNewCompDoc ? null : () async {
        final picked = await pickFileBytes();
        if (picked == null) return;
        setState(() => _uploadingNewCompDoc = true);
        try {
          final res = await ApiService.uploadFile(
            '/upload-basic',
            picked['name']!,
            picked['bytes'] as List<int>,
          );
          if (res != null && res['url'] != null) {
            setState(() {
              _uploadingNewCompDoc = false;
              _newCompDocs.add({
                'name': picked['name']!,
                'url': res['url'].toString()
              });
            });
          } else {
            setState(() => _uploadingNewCompDoc = false);
          }
        } catch (_) {
          setState(() => _uploadingNewCompDoc = false);
        }
      },
      child: Container(
        height: 55,
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _newCompDocs.isNotEmpty ? Colors.blue : borderColor),
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: _uploadingNewCompDoc
            ? const CircularProgressIndicator(strokeWidth: 2)
            : _newCompDocs.isNotEmpty
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.check_circle_rounded, color: Colors.blue, size: 16),
                      const SizedBox(width: 8),
                      TextWidget(
                        text: '${_newCompDocs.length} specs attached',
                        fontsize: 11,
                        color: Colors.blue,
                      ),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.picture_as_pdf_outlined, color: secText, size: 18),
                      const SizedBox(height: 4),
                      const TextWidget(text: 'Upload Spec drawings / Sheet *', fontsize: 10, fontWeight: FontWeight.bold),
                    ],
                  ),
      ),
    );
  }

  Widget _buildMaterialDropdownOrInput() {
    if (_gradeMasterList.isEmpty) {
      return InputTextField(
        controller: _itemMaterialRequiredController,
        hintText: 'Material Required',
        enabled: true,
      );
    }
    return DropdownButtonFormField<String>(
      value: _itemMaterialRequiredController.text.isNotEmpty && _gradeMasterList.contains(_itemMaterialRequiredController.text)
          ? _itemMaterialRequiredController.text
          : null,
      decoration: InputDecoration(
        hintText: 'Material Required',
        hintStyle: const TextStyle(
          fontSize: bodyMedium,
          fontWeight: normal,
        ),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide(color: pri, width: 1.8),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      items: _gradeMasterList.map((grade) {
        return DropdownMenuItem<String>(
          value: grade,
          child: TextWidget(text: grade, fontsize: bodyMedium, color: priText),
        );
      }).toList(),
      onChanged: (val) {
        setState(() {
          _itemMaterialRequiredController.text = val ?? '';
        });
      },
    );
  }

  Widget _buildItemsTableWidget() {
    return Table(
      border: const TableBorder(
        horizontalInside: BorderSide(color: borderColor, width: 0.5),
        bottom: BorderSide(color: borderColor, width: 0.5),
      ),
      columnWidths: const {
        0: FlexColumnWidth(2.8),
        1: FlexColumnWidth(2.0),
        2: FlexColumnWidth(1.5),
        3: FlexColumnWidth(1.2),
        4: FlexColumnWidth(1.2),
        5: FlexColumnWidth(1.8),
        6: FlexColumnWidth(1.5),
        7: FlexColumnWidth(0.8),
      },
      children: [
        TableRow(
          decoration: const BoxDecoration(color: Colors.white),
          children: [
            _tableCell('Name', isHeader: true),
            _tableCell('Mat. Req.', isHeader: true),
            _tableCell('HRC Req.', isHeader: true),
            _tableCell('Rate (Rs.)', isHeader: true),
            _tableCell('Qty', isHeader: true),
            _tableCell('Specs', isHeader: true),
            _tableCell('Amt (Rs.)', isHeader: true),
            _tableCell('Action', isHeader: true),
          ],
        ),
        ..._items.asMap().entries.map((entry) {
          final idx = entry.key;
          final item = entry.value;
          final isExisting = _isExistingComponentInCatalog(item.name);
          return TableRow(
            key: ObjectKey(item),
            decoration: BoxDecoration(
              color: idx % 2 == 1 ? lightBg.withOpacity(0.3) : Colors.white,
            ),
            children: [
              TableCell(
                verticalAlignment: TableCellVerticalAlignment.middle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: TextFormField(
                      initialValue: item.name,
                      style: TextStyle(fontSize: 13, color: priText),
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                      onChanged: (val) {
                        setState(() {
                          item.name = val;
                          final specs = _resolveComponentSpecs(val, productName: item.productName);
                          if (specs != null) {
                            if (specs['photos'] != null && (specs['photos'] as List).isNotEmpty) {
                              item.componentPhotos = List<String>.from(specs['photos']);
                            }
                            if (specs['photo'] != null && specs['photo'].toString().isNotEmpty) {
                              item.componentPhoto = specs['photo'].toString();
                            }
                            if (specs['documents'] != null && (specs['documents'] as List).isNotEmpty) {
                              item.componentDocuments = List<Map<String, String>>.from(specs['documents']);
                            }
                            if ((item.materialRequired == null || item.materialRequired!.isEmpty) && specs['materialRequired'] != null && specs['materialRequired'].toString().isNotEmpty) {
                              item.materialRequired = specs['materialRequired'].toString();
                            }
                            if ((item.hrcRequirement == null || item.hrcRequirement!.isEmpty) && specs['hrcRequirement'] != null && specs['hrcRequirement'].toString().isNotEmpty) {
                              item.hrcRequirement = specs['hrcRequirement'].toString();
                            }
                          }
                        });
                      },
                    ),
                  ),
                  // ── Catalog badge ──
                  if (isExisting)
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          border: Border.all(color: Colors.blue.shade300, width: 0.8),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified_outlined, size: 10, color: Colors.blue.shade700),
                            const SizedBox(width: 3),
                            Text(
                              'Already in Catalog',
                              style: TextStyle(
                                fontSize: 9,
                                color: Colors.blue.shade700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TableCell(
                verticalAlignment: TableCellVerticalAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: TextFormField(
                    initialValue: item.materialRequired,
                    style: TextStyle(fontSize: 13, color: priText),
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                    onChanged: (val) {
                      setState(() {
                        item.materialRequired = val;
                      });
                    },
                  ),
                ),
              ),
              TableCell(
                verticalAlignment: TableCellVerticalAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: TextFormField(
                    initialValue: item.hrcRequirement,
                    style: TextStyle(fontSize: 13, color: priText),
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                    onChanged: (val) {
                      setState(() {
                        item.hrcRequirement = val;
                      });
                    },
                  ),
                ),
              ),
              TableCell(
                verticalAlignment: TableCellVerticalAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: TextFormField(
                    initialValue: item.rate.toString(),
                    style: TextStyle(fontSize: 13, color: priText),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                    onChanged: (val) {
                      setState(() {
                        item.rate = double.tryParse(val) ?? 0;
                        item.amount = item.rate * item.quantity;
                        _recalculateTotals();
                      });
                    },
                  ),
                ),
              ),
              TableCell(
                verticalAlignment: TableCellVerticalAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: TextFormField(
                    initialValue: item.quantity.toString(),
                    style: TextStyle(fontSize: 13, color: priText),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                    onChanged: (val) {
                      setState(() {
                        item.quantity = int.tryParse(val) ?? 0;
                        item.amount = item.rate * item.quantity;
                        _recalculateTotals();
                      });
                    },
                  ),
                ),
              ),
              TableCell(
                verticalAlignment: TableCellVerticalAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildInlinePhotoWidget(item, isExisting),
                      const SizedBox(width: 8),
                      _buildInlineDocsWidget(item, isExisting),
                    ],
                  ),
                ),
              ),
              TableCell(
                verticalAlignment: TableCellVerticalAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: TextWidget(
                    text: item.amount.toStringAsFixed(2),
                    fontsize: 13,
                    color: priText,
                  ),
                ),
              ),
              TableCell(
                verticalAlignment: TableCellVerticalAlignment.middle,
                child: Center(
                  child: IconButton(
                    icon: Icon(Icons.delete_outline, color: error, size: 18),
                    onPressed: () => _removeItem(idx),
                  ),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildTotalRow(String label, String val, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        TextWidget(text: label, fontsize: bodyMedium, fontWeight: isBold ? bold : normal, color: priText),
        TextWidget(text: val, fontsize: bodyMedium, fontWeight: isBold ? bold : semiBold, color: isBold ? pri : priText),
      ],
    );
  }

  Widget _buildSubmitButton({bool isMobile = false}) {
    return GestureDetector(
      onTap: _submitting
          ? null
          : () {
        showDialog(
          context: context,
          builder: (BuildContext context) {
            return Dialog(
              backgroundColor: const Color(0xFFFFFDF5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0xFFFFE082), width: 1.2),
              ),
              elevation: 6,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 480),
                width: double.maxFinite,
                padding: EdgeInsets.all(isMobile ? 18 : 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Row with Icon and Title
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF3CD),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.warning_amber_rounded,
                            color: Color(0xFFD97706),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Review Extracted Data',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF78350F),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Message Body
                    const Text(
                      'Note: AI extracts data automatically from the uploaded document. Please review all extracted information before saving, as OCR or AI may occasionally make mistakes.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: Color(0xFF92400E),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Action Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () => Navigator.pop(context),
                          child: TextWidget(
                            text: 'Cancel',
                            fontsize: bodySmall,
                            fontWeight: semiBold,
                            color: secText,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: pri,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () {
                            Navigator.pop(context);
                            _submit();
                          },
                          child: const Text(
                            'Confirm & Save',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
      child: BttnIconWidget(
        height: 50,
        width: double.infinity,
        containerColor: pri,
        text: _submitting
            ? (_isEditMode ? 'Updating Order...' : 'Creating Order...')
            : (_isEditMode ? 'Update Order Details' : 'Submit Order & Move to Planning'),
        icon: Icons.check_circle_outline_rounded,
        txtColor: Colors.white,
        iconColor: Colors.white,
        fontSize: bodyMedium,
        iconSize: 18,
      ),
    );
  }

  Widget _tableCell(String text, {bool isHeader = false}) {
    return TableCell(
      verticalAlignment: TableCellVerticalAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: TextWidget(
          text: text,
          fontsize: bodySmall,
          fontWeight: isHeader ? bold : normal,
          color: priText,
        ),
      ),
    );
  }
}
