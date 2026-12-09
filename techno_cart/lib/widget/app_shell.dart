import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:techno_cart/responsive.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/services/api_service.dart';
import 'package:techno_cart/services/auth_service.dart';
import 'package:techno_cart/widget/shortcuts_wrapper.dart';

class AppShell extends StatefulWidget {
  final Widget child;
  final String pageTitle;
  final String userName;
  final String userRole;
  final int selectedIndex;

  final VoidCallback? onBack;
  final bool hideBackButton;
  final List<Widget>? appBarActions;

  const AppShell({
    super.key,
    required this.child,
    required this.pageTitle,
    required this.userName,
    required this.userRole,
    this.selectedIndex = 0,
    this.onBack,
    this.hideBackButton = false,
    this.appBarActions,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final int _notificationCount = 3;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (ApiService.token == null || ApiService.token!.isEmpty) {
        await AuthService.logout();
        if (mounted) {
          Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
        }
        return;
      }

      final isValid = await AuthService.verifyToken();
      if (!isValid && mounted) {
        await AuthService.logout();
        ApiService.showSessionExpiredDialog();
        return;
      }


      // Enforce RBAC Route Guard
      final activeRole = (ApiService.userRole ?? widget.userRole).toLowerCase();

      // Operator: only allowed on shop floor planning and production execution screens
      if (activeRole == 'operator') {
        final currentRoute = ModalRoute.of(context)?.settings.name ?? '';
        final allowedOperatorRoutes = [
          '/orders/planning',
          '/production/execution',
          '/production/slip',
        ];
        final isAllowed = allowedOperatorRoutes.any((r) => currentRoute == r || currentRoute.startsWith('$r/'));
        if (!isAllowed && mounted) {
          Navigator.pushNamedAndRemoveUntil(context, '/orders/planning', (_) => false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Access Denied: Operators are restricted to Production Planning & Execution.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      if (activeRole == 'programmer' || activeRole == 'quality') {
        final currentRoute = ModalRoute.of(context)?.settings.name ?? '';
        final blockedRoutes = [
          '/sales',
          '/customers',
          '/purchases',
          '/employees',
          '/settings',
        ];
        final isBlocked = blockedRoutes.any((b) => currentRoute.startsWith(b));
        if (isBlocked && mounted) {
          Navigator.pushNamedAndRemoveUntil(context, '/dashboard', (_) => false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Access Denied: You do not have permission to access this page.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    });
  }

  static bool _isManageUsersActive = false;

  // Nav items for Admin & Manager (Full System Access)
  static const List<_NavItem> _adminNavItems = [
    _NavItem('Dashboard', Icons.dashboard_rounded, '/dashboard', ['admin', 'manager']),
    _NavItem(
      'Master Data',
      Icons.folder_special_rounded,
      '/master-data/item-requirements',
      ['admin', 'manager'],
      subItems: [
        _NavItem('Item Requirements', Icons.fact_check_rounded, '/master-data/item-requirements', ['admin', 'manager']),
        _NavItem('Machine Master', Icons.precision_manufacturing_rounded, '/master-data/machines', ['admin', 'manager']),
        _NavItem('Tool Master', Icons.handyman_rounded, '/master-data/tools', ['admin', 'manager']),
        _NavItem('Grade Master', Icons.grade_rounded, '/master-data/grades', ['admin', 'manager']),
        _NavItem('Unit Master', Icons.straighten_rounded, '/master-data/units', ['admin', 'manager']),
      ],
    ),
    _NavItem(
      'Sales Master',
      Icons.point_of_sale_rounded,
      '/customers',
      ['admin', 'manager'],
      subItems: [
        _NavItem('All Parties', Icons.people_rounded, '/customers', ['admin', 'manager']),
        _NavItem('Quotation', Icons.request_quote_rounded, '/sales/quotations', ['admin', 'manager']),
        _NavItem('Proforma Invoice', Icons.receipt_long_rounded, '/sales/proforma-invoices', ['admin', 'manager']),
        _NavItem('Sales Invoice', Icons.receipt_rounded, '/sales/invoices', ['admin', 'manager']),
        _NavItem('Delivery Challan', Icons.local_shipping_rounded, '/sales/delivery-challans', ['admin', 'manager']),
        _NavItem('Credit Note', Icons.account_balance_wallet_rounded, '/sales/credit-notes', ['admin', 'manager']),
      ],
    ),
    _NavItem(
      'Purchases',
      Icons.shopping_cart_rounded,
      '/purchases/invoices',
      ['admin', 'manager'],
      subItems: [
        _NavItem('Purchase Invoice', Icons.receipt_rounded, '/purchases/invoices', ['admin', 'manager']),
        _NavItem('Debit Note', Icons.money_off_rounded, '/sales/debit-notes', ['admin', 'manager']),
      ],
    ),
    _NavItem('Orders', Icons.receipt_long_rounded, '/orders/customer', ['admin', 'manager']),
    _NavItem('Inventory Items', Icons.inventory_2_rounded, '/inventory/production-items', ['admin', 'manager']),
    _NavItem('Spare Stock', Icons.pie_chart_rounded, '/inventory/spare-stock', ['admin', 'manager']),
    _NavItem('Raw Inventory', Icons.warehouse_rounded, '/inventory/raw-check', ['admin', 'manager']),
    _NavItem('Production', Icons.factory_rounded, '/orders/planning', ['admin', 'manager']),
    _NavItem('Quality', Icons.verified_rounded, '/quality/inspection', ['admin', 'manager']),
    _NavItem('Dispatch', Icons.local_shipping_rounded, '/dispatch', ['admin', 'manager']),
    _NavItem('Manage Users', Icons.manage_accounts_rounded, '/employees', ['admin', 'manager']),
  ];

  // Nav items for Programmer & Quality (Shared Operational Access)
  static const List<_NavItem> _programmerQualityNavItems = [
    _NavItem('Dashboard', Icons.dashboard_rounded, '/dashboard', ['programmer', 'quality']),
    _NavItem(
      'Master Data',
      Icons.folder_special_rounded,
      '/master-data/item-requirements',
      ['programmer', 'quality'],
      subItems: [
        _NavItem('Item Requirements', Icons.fact_check_rounded, '/master-data/item-requirements', ['programmer', 'quality']),
        _NavItem('Grade Master', Icons.grade_rounded, '/master-data/grades', ['programmer', 'quality']),
        _NavItem('Tool Master', Icons.handyman_rounded, '/master-data/tools', ['programmer', 'quality']),
        _NavItem('Machine Master', Icons.precision_manufacturing_rounded, '/master-data/machines', ['programmer', 'quality']),
      ],
    ),
    _NavItem('Raw Inventory', Icons.warehouse_rounded, '/inventory/raw-check', ['programmer', 'quality']),
    _NavItem('Production', Icons.factory_rounded, '/orders/planning', ['programmer', 'quality']),
    _NavItem('Quality', Icons.verified_rounded, '/quality/inspection', ['programmer', 'quality']),
    _NavItem('Dispatch', Icons.local_shipping_rounded, '/dispatch', ['programmer', 'quality']),
  ];

  // Nav items for Operator (Operators have dedicated execution screens, no navigation menu required)
  static const List<_NavItem> _operatorNavItems = [];

  static const List<_NavItem> _manageUsersSubItems = [
    _NavItem('Employee', Icons.badge_rounded, '/employees', ['admin', 'manager']),
    // _NavItem('Attendance Register', Icons.event_available_rounded, '/employees/attendance', ['admin', 'manager']),
    _NavItem('Profile Settings', Icons.person_outline_rounded, '/settings', ['admin', 'manager'], tabIndex: 0),
    _NavItem('Change Password', Icons.lock_outline_rounded, '/settings', ['admin', 'manager'], tabIndex: 1),
    _NavItem('Document & Billing', Icons.receipt_long_rounded, '/settings', ['admin', 'manager'], tabIndex: 2),
  ];

  static const Set<String> _hiddenOnMobileLabels = {
    'Master Data',
    'Sales Master',
    'Manage Users',
  };

  List<_NavItem> _getVisibleItems(BuildContext context) {
    final activeRole = (ApiService.userRole ?? widget.userRole).toLowerCase();
    final isMobile = !kIsWeb || Responsive.isMobile(context);

    final isManageUsers = _isManageUsersActive ||
        widget.pageTitle == 'Manage Users' ||
        widget.pageTitle == 'Settings' ||
        widget.pageTitle == 'Profile Settings' ||
        widget.pageTitle == 'Change Password' ||
        widget.pageTitle == 'Document & Billing Settings' ||
        widget.pageTitle == 'Document & Billing' ||
        widget.pageTitle == 'Business Settings' ||
        widget.pageTitle == 'Employees' ||
        widget.pageTitle == 'Employee' ||
        widget.pageTitle == 'Attendance Register';

    List<_NavItem> items;
    if (activeRole == 'admin' || activeRole == 'manager') {
      if (isManageUsers) {
        items = _manageUsersSubItems;
      } else {
        items = _adminNavItems;
      }
    } else if (activeRole == 'operator') {
      items = _operatorNavItems;
    } else {
      items = _programmerQualityNavItems;
    }

    if (isMobile) {
      items = items
          .where((it) => !_hiddenOnMobileLabels.contains(it.label))
          .map((it) {
            if (it.label == 'Purchases') {
              return _NavItem(
                'Purchases',
                Icons.shopping_cart_rounded,
                '/purchases/invoices',
                it.roles,
              );
            }
            return it;
          })
          .toList();
    }
    return items;
  }

  List<_NavItem> get _visibleItems => _getVisibleItems(context);

  @override
  Widget build(BuildContext context) {
    return ShortcutsWrapper(
      child: Responsive(
        mobile: _buildMobileLayout(context),
        tablet: _buildSidebarLayout(context, compact: true),
        desktop: _buildSidebarLayout(context, compact: false),
      ),
    );
  }

  // ─── MOBILE ───────────────────────────────────────────────────────────────
  Widget _buildMobileLayout(BuildContext context) {
    final activeRole = (ApiService.userRole ?? widget.userRole).toLowerCase();
    final isOperator = activeRole == 'operator';

    return Scaffold(
      backgroundColor: lightBg,
      appBar: _buildAppBar(context),
      drawer: isOperator
          ? null
          : Drawer(
              backgroundColor: pri,
              child: _buildSidebar(context, compact: false),
            ),
      body: SafeArea(
        top: false,
        bottom: true,
        left: false,
        right: false,
        child: widget.child,
      ),
    );
  }

  // ─── DESKTOP / TABLET ────────────────────────────────────────────────────
  Widget _buildSidebarLayout(BuildContext context, {required bool compact}) {
    final activeRole = (ApiService.userRole ?? widget.userRole).toLowerCase();
    final isOperator = activeRole == 'operator';

    if (isOperator) {
      return Scaffold(
        backgroundColor: lightBg,
        body: Column(
          children: [
            _buildDesktopTopBar(context),
            Expanded(
              child: SafeArea(
                top: false,
                bottom: true,
                left: false,
                right: false,
                child: widget.child,
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: lightBg,
      body: Row(
        children: [
          _buildSidebar(context, compact: compact),
          Expanded(
            child: Column(
              children: [
                _buildDesktopTopBar(context),
                Expanded(
                  child: SafeArea(
                    top: false,
                    bottom: true,
                    left: false,
                    right: false,
                    child: widget.child,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── SIDEBAR ─────────────────────────────────────────────────────────────
  Widget _buildSidebar(BuildContext context, {required bool compact}) {
    final w = compact ? 64.0 : 240.0;
    final isManageUsers = _isManageUsersActive ||
        widget.pageTitle == 'Manage Users' ||
        widget.pageTitle == 'Settings' ||
        widget.pageTitle == 'Profile Settings' ||
        widget.pageTitle == 'Change Password' ||
        widget.pageTitle == 'Document & Billing Settings' ||
        widget.pageTitle == 'Document & Billing' ||
        widget.pageTitle == 'Business Settings' ||
        widget.pageTitle == 'Invoice' ||
        widget.pageTitle == 'Invoice Settings' ||
        widget.pageTitle == 'Employees' ||
        widget.pageTitle == 'Employee' ||
        widget.pageTitle == 'Attendance Register';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: w,
      decoration: BoxDecoration(
        color: pri,
        boxShadow: [BoxShadow(color: pri.withOpacity(0.3), blurRadius: 16)],
      ),
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          top: true,
          bottom: true,
          child: Column(
          children: [
          // Logo & Branding Header (Column: First Logo, Then Text)
          Container(
            padding: EdgeInsets.symmetric(
              vertical: compact ? 12 : 16,
              horizontal: compact ? 8 : 16,
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 1. Logo First
                  SizedBox(
                    width: compact ? 38 : 64,
                    height: compact ? 38 : 64,
                    child: Image.asset(
                      'assest/TechnoHandsLogo.png',
                      width: compact ? 38 : 64,
                      height: compact ? 38 : 64,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Icon(
                        Icons.settings_applications_rounded,
                        color: ter,
                        size: compact ? 26 : 38,
                      ),
                    ),
                  ),
                  // 2. Then Text
                  if (!compact) ...[
                    const SizedBox(height: 10),
                    TextWidget(
                      text: 'Techno Hands',
                      fontsize: 16.5,
                      fontWeight: bold,
                      color: whiteColor,
                      textAlign: TextAlign.center,
                      oflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    TextWidget(
                      text: 'ERP System',
                      fontsize: 12.0,
                      fontWeight: medium,
                      color: whiteColor,
                      textAlign: TextAlign.center,
                      oflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ),
          Divider(color: whiteColor.withValues(alpha: 0.2), height: 1),
          const SizedBox(height: 8),

          // Nav Items
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              children: [
                if (isManageUsers) ...[
                  // Back to Dashboard header button
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _isManageUsersActive = false;
                        });
                        Navigator.pushNamed(context, '/dashboard');
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: whiteColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: whiteColor.withValues(alpha: 0.25)),
                        ),
                        child: Row(
                          mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start,
                          children: [
                            const Icon(Icons.arrow_back_rounded, color: whiteColor, size: 18),
                            if (!compact) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextWidget(
                                  text: 'Back to Dashboard',
                                  fontsize: bodySmall,
                                  fontWeight: bold,
                                  color: whiteColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  Divider(color: whiteColor.withValues(alpha: 0.2), height: 1),
                  const SizedBox(height: 8),
                ],
                ..._visibleItems.map((item) {
                  final currentRoute = ModalRoute.of(context)?.settings.name ?? '';
                  final currentArgs = ModalRoute.of(context)?.settings.arguments;
                  bool isSelected = false;

                  if (item.tabIndex != null) {
                    if (widget.pageTitle == 'Document & Billing Settings' ||
                        widget.pageTitle == 'Document & Billing' ||
                        widget.pageTitle == 'Invoice' ||
                        widget.pageTitle == 'Invoice Settings' ||
                        (currentRoute == '/settings' && currentArgs == 2)) {
                      isSelected = (item.tabIndex == 2);
                    } else if (widget.pageTitle == 'Change Password' || (currentRoute == '/settings' && currentArgs == 1)) {
                      isSelected = (item.tabIndex == 1);
                    } else if (widget.pageTitle == 'Profile Settings' ||
                        widget.pageTitle == 'Settings' ||
                        widget.pageTitle == 'Business Settings' ||
                        (currentRoute == '/settings' && (currentArgs == 0 || currentArgs == null))) {
                      isSelected = (item.tabIndex == 0);
                    } else {
                      isSelected = false;
                    }
                  } else if (isManageUsers) {
                    if (item.subItems != null && item.subItems!.isNotEmpty) {
                      isSelected = item.subItems!.any((sub) => widget.pageTitle == sub.label || currentRoute == sub.route);
                    } else {
                      isSelected = widget.pageTitle == item.label ||
                          currentRoute == item.route ||
                          (item.label == 'Employee' && (widget.pageTitle == 'Employees' || widget.pageTitle == 'Employee' || currentRoute == '/employees'));
                    }
                  } else {
                    isSelected = widget.pageTitle == item.label ||
                        (item.route != '/' && currentRoute == item.route) ||
                        (item.label == 'All Parties' && (widget.pageTitle == 'Parties' || widget.pageTitle == 'All Parties' || widget.pageTitle == 'Customers' || currentRoute == '/customers')) ||
                        (item.subItems != null && item.subItems!.any((sub) => widget.pageTitle == sub.label || currentRoute == sub.route));
                  }
                  return _buildNavTile(context, item, isSelected, compact, isManageUsers);
                }),
              ],
            ),
          ),
          Divider(color: whiteColor.withValues(alpha: 0.2), height: 1),
          // User info
          Padding(
            padding: EdgeInsets.all(compact ? 8 : 12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: ter,
                  child: TextWidget(
                    text: widget.userName.isNotEmpty ? widget.userName[0].toUpperCase() : 'U',
                    fontsize: bodySmall,
                    fontWeight: bold,
                    color: whiteColor,
                  ),
                ),
                if (!compact) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(
                            text: ApiService.username ?? widget.userName,
                            fontsize: 13.5,
                            fontWeight: bold,
                            color: whiteColor,
                            oflow: TextOverflow.ellipsis),
                        TextWidget(
                            text: ApiService.userRole ?? widget.userRole,
                            fontsize: 11.5,
                            fontWeight: medium,
                            color: whiteColor),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.logout_rounded, color: whiteColor, size: 20),
                    onPressed: () async {
                      await AuthService.logout();
                      if (context.mounted) {
                        Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
                      }
                    },
                    tooltip: 'Logout',
                  ),
                ],
              ],
            ),
          ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavTile(BuildContext context, _NavItem item, bool isSelected, bool compact, bool isManageUsers) {
    if (item.subItems != null && item.subItems!.isNotEmpty) {
      if (compact) {
        return PopupMenuButton<_NavItem>(
          tooltip: item.label,
          offset: const Offset(50, 0),
          color: pri,
          onSelected: (sub) async {
            if (sub.label == 'Logout' || sub.route == '/login') {
              await AuthService.logout();
              if (context.mounted) {
                Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
              }
              return;
            }
            if (sub.tabIndex != null) {
              Navigator.pushNamed(context, sub.route, arguments: sub.tabIndex);
            } else {
              Navigator.pushNamed(context, sub.route);
            }
          },
          itemBuilder: (ctx) => item.subItems!
              .map(
                (sub) => PopupMenuItem<_NavItem>(
                  value: sub,
                  child: Row(
                    children: [
                      Icon(sub.icon, color: Colors.white70, size: 18),
                      const SizedBox(width: 10),
                      TextWidget(text: sub.label, fontsize: bodySmall, color: Colors.white),
                    ],
                  ),
                ),
              )
              .toList(),
          child: Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? Colors.white.withOpacity(0.15) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(item.icon, color: isSelected ? ter : Colors.white70, size: 20),
          ),
        );
      }

      return Material(
        color: Colors.transparent,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: isSelected,
            tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
            iconColor: Colors.white,
            collapsedIconColor: Colors.white,
            leading: Icon(item.icon, color: isSelected ? ter : Colors.white, size: 21),
            title: TextWidget(
              text: item.label,
              fontsize: 14.0,
              fontWeight: isSelected ? bold : medium,
              color: Colors.white,
            ),
            children: item.subItems!.map((sub) {
              final currentRoute = ModalRoute.of(context)?.settings.name ?? '';
              final currentArgs = ModalRoute.of(context)?.settings.arguments;
              final isSubSelected = sub.tabIndex != null
                  ? (currentRoute == sub.route || widget.pageTitle == sub.label) &&
                      (currentArgs == sub.tabIndex ||
                          (currentArgs == null && sub.tabIndex == 2 && (widget.pageTitle == 'Invoice' || widget.pageTitle == 'Invoice Settings')) ||
                          (currentArgs == null && sub.tabIndex == 0 && widget.pageTitle == 'Profile Settings') ||
                          (currentArgs == null && sub.tabIndex == 0 && sub.route == '/master-data/item-requirements') ||
                          widget.pageTitle == sub.label)
                  : widget.pageTitle == sub.label || currentRoute == sub.route;

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () async {
                    if (sub.label == 'Logout' || sub.route == '/login') {
                      await AuthService.logout();
                      if (context.mounted) {
                        Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
                      }
                      return;
                    }
                    if (sub.tabIndex != null) {
                      if (currentRoute == sub.route) {
                        Navigator.pushReplacementNamed(context, sub.route, arguments: sub.tabIndex);
                      } else {
                        Navigator.pushNamed(context, sub.route, arguments: sub.tabIndex);
                      }
                    } else {
                      if (currentRoute != sub.route) {
                        Navigator.pushNamed(context, sub.route);
                      }
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    margin: const EdgeInsets.only(left: 20, right: 8, bottom: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSubSelected ? Colors.white.withOpacity(0.18) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(sub.icon, color: isSubSelected ? ter : Colors.white, size: 17),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextWidget(
                            text: sub.label,
                            fontsize: 13.0,
                            fontWeight: isSubSelected ? bold : medium,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () async {
          if (item.label == 'Logout' || item.route == '/login') {
            await AuthService.logout();
            if (context.mounted) {
              Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
            }
            return;
          }
          if (item.label == 'Manage Users') {
            _isManageUsersActive = true;
          } else if (!isManageUsers && item.route == '/dashboard') {
            _isManageUsersActive = false;
          }
          if (item.tabIndex != null) {
            Navigator.pushReplacementNamed(context, item.route, arguments: item.tabIndex);
          } else if (ModalRoute.of(context)?.settings.name != item.route) {
            Navigator.pushNamed(context, item.route);
          }
        },
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(bottom: 4),
          padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white.withOpacity(0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: isSelected ? Border.all(color: Colors.white24) : null,
          ),
          child: Row(
            mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Icon(item.icon, color: isSelected ? ter : Colors.white, size: 21),
              if (!compact) ...[
                const SizedBox(width: 10),
                TextWidget(
                  text: item.label,
                  fontsize: 14.0,
                  fontWeight: isSelected ? bold : medium,
                  color: Colors.white,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ─── DESKTOP TOP BAR ────────────────────────────────────────────────────
  Widget _buildDesktopTopBar(BuildContext context) {
    final canPop = Navigator.canPop(context);
    final showBack = (canPop || widget.onBack != null) && !widget.hideBackButton;
    final activeRole = (ApiService.userRole ?? widget.userRole).toLowerCase();
    final isOperator = activeRole == 'operator';

    return Container(
      decoration: BoxDecoration(
        color: priBg,
        boxShadow: const [BoxShadow(color: shadowColor, blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: SafeArea(
        top: true,
        bottom: false,
        left: false,
        right: false,
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              if (showBack) ...[
                IconButton(
                  icon: Icon(Icons.arrow_back_rounded, color: priText),
                  onPressed: () {
                    if (widget.onBack != null) {
                      widget.onBack!();
                    } else {
                      Navigator.pop(context);
                    }
                  },
                ),
                const SizedBox(width: 8),
              ],
              TextWidget(text: widget.pageTitle, fontsize: titleLarge, fontWeight: bold, color: priText),
              const Spacer(),
              if (widget.appBarActions != null) ...[
                ...widget.appBarActions!,
                const SizedBox(width: 12),
              ],
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: pri,
                    child: TextWidget(
                      text: (ApiService.username?.isNotEmpty == true ? ApiService.username! : widget.userName).isNotEmpty
                          ? (ApiService.username?.isNotEmpty == true ? ApiService.username! : widget.userName)[0].toUpperCase()
                          : 'U',
                      fontsize: bodySmall,
                      fontWeight: bold,
                      color: Colors.white,
                    ),
                  ),
                  if ((ApiService.username?.isNotEmpty == true ? ApiService.username! : widget.userName).isNotEmpty) ...[
                    const SizedBox(width: 10),
                    TextWidget(
                      text: ApiService.username?.isNotEmpty == true ? ApiService.username! : widget.userName,
                      fontsize: 13.5,
                      fontWeight: bold,
                      color: priText,
                    ),
                  ],
                  if (isOperator) ...[
                    const SizedBox(width: 16),
                    ElevatedButton.icon(
                      onPressed: () => _confirmLogout(context),
                      icon: const Icon(Icons.logout_rounded, size: 16, color: Colors.white),
                      label: const TextWidget(text: 'Logout', fontsize: 13, fontWeight: bold, color: Colors.white),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade600,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        elevation: 0,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── MOBILE APPBAR ──────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final canPop = Navigator.canPop(context);
    final showBack = (canPop || widget.onBack != null) && !widget.hideBackButton;
    final activeRole = (ApiService.userRole ?? widget.userRole).toLowerCase();
    final isOperator = activeRole == 'operator';

    Widget? leadingWidget;
    if (showBack) {
      leadingWidget = IconButton(
        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        onPressed: () {
          if (widget.onBack != null) {
            widget.onBack!();
          } else {
            Navigator.pop(context);
          }
        },
      );
    } else if (!isOperator) {
      leadingWidget = Builder(
        builder: (ctx) => IconButton(
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () => Scaffold.of(ctx).openDrawer(),
          tooltip: 'Menu',
        ),
      );
    }

    return AppBar(
      backgroundColor: pri,
      foregroundColor: Colors.white,
      elevation: 0,
      leading: leadingWidget,
      title: TextWidget(text: widget.pageTitle, fontsize: titleMedium, fontWeight: semiBold, color: Colors.white),
      actions: [
        if (widget.appBarActions != null) ...[...widget.appBarActions!],
        if (isOperator) ...[
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: Colors.white),
            tooltip: 'Logout',
            onPressed: () => _confirmLogout(context),
          ),
          const SizedBox(width: 4),
        ],
        const SizedBox(width: 8),
      ],
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final bool? shouldLogout = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.logout_rounded, color: Colors.red.shade600, size: 22),
            const SizedBox(width: 8),
            TextWidget(text: 'Confirm Logout', fontsize: 16, fontWeight: bold, color: priText),
          ],
        ),
        content: TextWidget(
          text: 'Are you sure you want to log out from your operator shift session?',
          fontsize: 13.5,
          color: secText,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: TextWidget(text: 'Cancel', fontsize: 13, fontWeight: semiBold, color: secText),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            ),
            child: const TextWidget(text: 'Logout', fontsize: 13, fontWeight: bold, color: Colors.white),
          ),
        ],
      ),
    );

    if (shouldLogout == true) {
      await AuthService.logout();
      if (context.mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
      }
    }
  }

  Widget _buildNotificationBell() {
    return const SizedBox.shrink();
  }

}

class _NavItem {
  final String label;
  final IconData icon;
  final String route;
  final List<String> roles;
  final List<_NavItem>? subItems;
  final int? tabIndex;
  const _NavItem(this.label, this.icon, this.route, this.roles, {this.subItems, this.tabIndex});
}
