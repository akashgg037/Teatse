import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/views/dashboard/dashboard_view.dart';
import 'package:techno_cart/views/dispatch/dispatch_view.dart';
import 'package:techno_cart/views/dispatch/order_closed_view.dart';
import 'package:techno_cart/views/dispatch/tracking_details_view.dart';
import 'package:techno_cart/views/dispatch/transport_handover_view.dart';
import 'package:techno_cart/views/inventory/purchase_raw_material_view.dart';
import 'package:techno_cart/views/inventory/raw_material_check_view.dart';
import 'package:techno_cart/views/inventory/production_item_inventory_view.dart';
import 'package:techno_cart/views/inventory/spare_stock_view.dart';
import 'package:techno_cart/views/login/login_view.dart';
import 'package:techno_cart/views/orders/customer_order_view.dart';
import 'package:techno_cart/views/customers/customer_list_view.dart';
import 'package:techno_cart/views/customers/add_customer_view.dart';
import 'package:techno_cart/views/employees/employee_list_view.dart';
import 'package:techno_cart/views/employees/add_employee_view.dart';
import 'package:techno_cart/views/employees/attendance_report_view.dart';
import 'package:techno_cart/views/orders/order_entry_view.dart';
import 'package:techno_cart/views/orders/production_planning_view.dart';
import 'package:techno_cart/views/orders/order_history_view.dart';
import 'package:techno_cart/views/production/production_slip_view.dart';
import 'package:techno_cart/views/production/production_execution_view.dart';
import 'package:techno_cart/views/quality/finished_goods_store_view.dart';
import 'package:techno_cart/views/quality/packing_view.dart';
import 'package:techno_cart/views/quality/quality_inspection_view.dart';
import 'package:techno_cart/views/settings/settings_view.dart';
import 'package:techno_cart/views/master_data/machine_master_view.dart';
import 'package:techno_cart/views/master_data/tool_master_view.dart';
import 'package:techno_cart/views/master_data/grade_master_view.dart';
import 'package:techno_cart/views/master_data/unit_master_view.dart';
import 'package:techno_cart/views/master_data/item_requirement_master_view.dart';
import 'package:techno_cart/views/inventory/material_issue_history_view.dart';
import 'package:techno_cart/views/inventory/raw_purchase_history_view.dart';
import 'package:techno_cart/views/master_data/tool_history_view.dart';
import 'package:techno_cart/views/master_data/machine_history_view.dart';
import 'package:techno_cart/views/sales/quotation_view.dart';
import 'package:techno_cart/views/sales/create_quotation_view.dart';
import 'package:techno_cart/views/sales/proforma_invoice_view.dart';
import 'package:techno_cart/views/sales/create_proforma_invoice_view.dart';
import 'package:techno_cart/views/sales/sales_invoice_view.dart';
import 'package:techno_cart/views/sales/create_sales_invoice_view.dart';
import 'package:techno_cart/views/sales/debit_note_view.dart';
import 'package:techno_cart/views/sales/create_debit_note_view.dart';
import 'package:techno_cart/views/sales/credit_note_view.dart';
import 'package:techno_cart/views/sales/create_credit_note_view.dart';
import 'package:techno_cart/views/sales/delivery_challan_list_view.dart';
import 'package:techno_cart/views/sales/create_delivery_challan_view.dart';
import 'package:techno_cart/views/purchases/purchase_invoice_view.dart';
import 'package:techno_cart/views/purchases/create_purchase_invoice_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:techno_cart/models/user_model.dart';
import 'package:techno_cart/services/document_settings_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }
  final prefs = await SharedPreferences.getInstance();
  final String? token = prefs.getString('token');
  final String? role = prefs.getString('role');
  final String? username = prefs.getString('username');

  String initialRoute = '/';
  if (token != null && token.isNotEmpty) {
    ApiService.token = token;
    final normalizedRole = (role ?? 'admin').toLowerCase();
    ApiService.userRole = normalizedRole;
    ApiService.username = username ?? 'Admin User';
    DocumentSettingsService.fetchSettings();

    // Preserve the current browser URL route upon page refresh (e.g. #/master-data/machines)
    String currentPath = Uri.base.fragment;
    if (currentPath.isNotEmpty && currentPath != '/' && currentPath != '/login') {
      if (!currentPath.startsWith('/')) currentPath = '/$currentPath';
    } else {
      currentPath = '';
    }

    if (normalizedRole == 'operator') {
      final allowedOperatorRoutes = [
        '/orders/planning',
        '/production/execution',
        '/production/slip',
      ];
      if (currentPath.isNotEmpty && allowedOperatorRoutes.any((r) => currentPath == r || currentPath.startsWith('$r/'))) {
        initialRoute = currentPath;
      } else {
        initialRoute = '/orders/planning';
      }
    } else if (normalizedRole == 'programmer' || normalizedRole == 'quality') {
      final blockedRoutes = [
        '/sales',
        '/customers',
        '/purchases',
        '/employees',
        '/settings',
      ];
      if (currentPath.isNotEmpty && !blockedRoutes.any((b) => currentPath.startsWith(b))) {
        initialRoute = currentPath;
      } else {
        initialRoute = '/dashboard';
      }
    } else {
      if (currentPath.isNotEmpty) {
        initialRoute = currentPath;
      } else {
        initialRoute = '/dashboard';
      }
    }
  }

  runApp(TechnoCartApp(initialRoute: initialRoute));
}

class TechnoCartApp extends StatelessWidget {
  final String initialRoute;
  const TechnoCartApp({super.key, required this.initialRoute});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: ApiService.navigatorKey,
      navigatorObservers: [ApiService.routeObserver],
      title: 'Techno Hands ERP',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: pri,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: pri, width: 1.8),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: error),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          hintStyle: TextStyle(fontSize: bodyMedium, color: hintColor, fontWeight: normal),
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: FadePageTransitionsBuilder(),
            TargetPlatform.iOS: FadePageTransitionsBuilder(),
            TargetPlatform.macOS: FadePageTransitionsBuilder(),
            TargetPlatform.windows: FadePageTransitionsBuilder(),
            TargetPlatform.linux: FadePageTransitionsBuilder(),
            TargetPlatform.fuchsia: FadePageTransitionsBuilder(),
          },
        ),
      ),
      initialRoute: initialRoute,
      onGenerateRoute: (settings) {
        final name = settings.name ?? '/';
        final isAuthRoute = name == '/' || name == '/login';
        final hasToken = ApiService.token != null && ApiService.token!.isNotEmpty;

        if (!isAuthRoute && !hasToken) {
          return MaterialPageRoute(builder: (_) => const LoginView());
        }
        return null;
      },
      routes: {
        // ── Auth ──
        '/': (_) => const LoginView(),


        // ── Dashboard ──
        '/dashboard': (context) {
          final user = ModalRoute.of(context)?.settings.arguments as UserModel?;
          return DashboardView(
            userName: user?.name ?? ApiService.username ?? 'Admin User',
            userRole: user?.role ?? ApiService.userRole ?? 'admin',
          );
        },

        // ── Customers & Sales Master ──
        '/customers':                 (_) => const CustomerListView(),
        '/customers/add':             (_) => const AddCustomerView(),
        '/sales/quotations':          (_) => const QuotationView(),
        '/sales/quotations/create':   (_) => const CreateQuotationView(),
        '/sales/proforma-invoices':   (_) => const ProformaInvoiceView(),
        '/sales/proforma-invoices/create': (_) => const CreateProformaInvoiceView(),
        '/sales/invoices':            (_) => const SalesInvoiceView(),
        '/sales/invoices/create':     (_) => const CreateSalesInvoiceView(),
        '/sales/debit-notes':         (_) => const DebitNoteView(),
        '/sales/debit-notes/create':  (_) => const CreateDebitNoteView(),
        '/sales/credit-notes':        (_) => const CreditNoteView(),
        '/sales/credit-notes/create': (_) => const CreateCreditNoteView(),
        '/sales/delivery-challans':        (_) => const DeliveryChallanListView(),
        '/sales/delivery-challans/create': (_) => const CreateDeliveryChallanView(),
        '/purchases/invoices':        (_) => const PurchaseInvoiceView(),
        '/purchases/invoices/create': (_) => const CreatePurchaseInvoiceView(),

        // ── Employees ──
        '/employees':            (_) => const EmployeeListView(),
        '/employees/add':        (_) => const AddEmployeeView(),
        '/employees/attendance': (_) => const AttendanceReportView(),

        // ── Orders (Steps 1–3) ──
        '/orders/customer':   (_) => const CustomerOrderView(),
        '/orders/entry':      (_) => const OrderEntryView(),
        '/orders/planning':   (_) => const ProductionPlanningView(),
        '/orders/history':    (_) => const OrderHistoryView(),

        // ── Inventory (Steps 4–7) ──
        '/inventory/production-items': (_) => const ProductionItemInventoryView(),
        '/inventory/spare-stock':       (_) => const SpareStockView(),
        '/inventory/raw-check':        (_) => const RawMaterialCheckView(),
        '/inventory/raw-purchase':     (_) => const PurchaseRawMaterialView(),
        '/inventory/raw-history':      (_) => const MaterialIssueHistoryView(),
        '/inventory/purchase-history': (_) => const RawPurchaseHistoryView(),
        '/inventory/tool-history':     (_) => const ToolHistoryView(),
        '/inventory/machine-history':  (_) => const MachineHistoryView(),
        '/master-data/machine-history': (_) => const MachineHistoryView(),

        // ── Production (Steps 8–15) ──
        '/production/slip':      (_) => const ProductionSlipView(),
        '/production/execution': (_) => const ProductionExecutionView(),

        // ── Quality (Steps 16–18) ──
        '/quality/inspection': (_) => const QualityInspectionView(),
        '/quality/packing':    (_) => const PackingView(),
        '/quality/fg-store':   (_) => const FinishedGoodsStoreView(),

        // ── Dispatch (Steps 19–24) ──
        '/dispatch':                (_) => const DispatchView(),
        '/dispatch/challan':        (_) => const CreateDeliveryChallanView(),
        '/dispatch/invoice':        (_) => const CreateSalesInvoiceView(),
        '/dispatch/handover':       (_) => const TransportHandoverView(),
        '/dispatch/tracking':       (_) => const TrackingDetailsView(),
        '/dispatch/closed':         (_) => const OrderClosedView(),
        '/settings':                (_) => const SettingsView(),

        // ── Master Data ──
        '/master-data/inventory-items': (_) => const ProductionItemInventoryView(),
        '/master-data/item-requirements': (_) => const ItemRequirementMasterView(),
        '/master-data/machines':    (_) => const MachineMasterView(),
        '/machines/list':           (_) => const MachineMasterView(),
        '/master-data/tools':       (_) => const ToolMasterView(),
        '/master-data/grades':      (_) => const GradeMasterView(),
        '/master-data/units':       (_) => const UnitMasterView(),
      },
      onUnknownRoute: (settings) {
        final hasToken = ApiService.token != null && ApiService.token!.isNotEmpty;
        if (!hasToken) {
          return MaterialPageRoute(builder: (_) => const LoginView());
        }
        return MaterialPageRoute(
          builder: (_) => DashboardView(
            userName: ApiService.username ?? 'Admin User',
            userRole: ApiService.userRole ?? 'admin',
          ),
        );
      },
    );
  }
}

class FadePageTransitionsBuilder extends PageTransitionsBuilder {
  const FadePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: animation,
      child: child,
    );
  }
}
