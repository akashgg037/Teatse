import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:techno_cart/responsive.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/app_shell.dart';
import 'package:techno_cart/widget/stat_card_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';
import 'package:techno_cart/models/order_model.dart';
import 'package:techno_cart/models/machine_model.dart';
import 'package:techno_cart/models/inventory_model.dart';
import 'package:techno_cart/services/order_service.dart';
import 'package:techno_cart/services/machine_service.dart';
import 'package:techno_cart/services/inventory_service.dart';
import 'package:techno_cart/services/sales_invoice_service.dart';
import 'package:techno_cart/services/api_service.dart';

class DashboardView extends StatefulWidget {
  final String userName;
  final String userRole;

  const DashboardView({
    super.key,
    this.userName = 'Admin User',
    this.userRole = 'admin',
  });

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  List<OrderModel> _liveOrders = [];
  List<MachineModel> _machines = [];
  List<RawMaterialModel> _lowStockMaterials = [];
  final ScrollController _shortageScrollController = ScrollController();

  int _totalOrders = 0;
  int _inProduction = 0;
  int _pendingDispatch = 0;
  int _closedCount = 0;
  int _rawInventory = 0;
  double _totalSalesAmount = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final ordersFuture = OrderService.getOrders();
      final materialsFuture = InventoryService.getRawMaterials();
      final salesInvoicesFuture = SalesInvoiceService.getSalesInvoices();
      final machinesFuture = MachineService.getMachines();

      final orders = await ordersFuture;
      final materials = await materialsFuture;
      final salesInvoices = await salesInvoicesFuture;
      final machines = await machinesFuture;
      
      int prod = 0;
      int pend = 0;
      int closed = 0;
      final live = <OrderModel>[];

      for (var o in orders) {
        final s = o.status.toLowerCase();
        if (s == 'closed' || s == 'completed' || s == 'dispatched' || o.currentStep >= 24) {
          closed++;
        } else if (s == 'quality_check' || s == 'packing' || s == 'pending dispatch' || s == 'pending_dispatch' || (o.currentStep >= 16 && o.currentStep < 24)) {
          pend++;
          live.add(o);
        } else {
          prod++;
          live.add(o);
        }
      }

      double salesTotal = 0;
      for (var s in salesInvoices) {
        if (s.status != 'Cancelled') salesTotal += s.totalAmount;
      }

      final lowStock = <RawMaterialModel>[];
      final seenMaterialKeys = <String>{};
      for (var m in materials) {
        final isLow = (m.minStockLevel > 0 && m.availableQty <= m.minStockLevel) || (m.availableQty <= 0);
        if (isLow) {
          final sizeKey = m.size.trim().isNotEmpty
              ? m.size.trim()
              : (m.dimension ?? '').trim();
          final key = '${m.name.trim().toLowerCase()}|${(m.grade ?? '').trim().toLowerCase()}|$sizeKey';
          if (!seenMaterialKeys.contains(key)) {
            seenMaterialKeys.add(key);
            lowStock.add(m);
          }
        }
      }
      lowStock.sort((a, b) {
        final deficitA = a.minStockLevel - a.availableQty;
        final deficitB = b.minStockLevel - b.availableQty;
        return deficitB.compareTo(deficitA);
      });

      if (mounted) {
        setState(() {
          _liveOrders = live.isNotEmpty ? live : orders;
          _machines = machines;
          _lowStockMaterials = lowStock;
          _totalOrders = orders.length;
          _inProduction = prod;
          _pendingDispatch = pend;
          _closedCount = closed;
          _rawInventory = materials.length;
          _totalSalesAmount = salesTotal;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    _shortageScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeRole = (ApiService.userRole ?? widget.userRole).toLowerCase();
    final displayName = ApiService.username ?? widget.userName;
    final isOperator = activeRole == 'programmer' || activeRole == 'quality';
    final isMobile = !kIsWeb || Responsive.isMobile(context);

    return AppShell(
      pageTitle: 'Dashboard',
      userName: displayName,
      userRole: activeRole,
      selectedIndex: 0,
      hideBackButton: true,
      child: FadeTransition(
        opacity: _fadeAnim,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Responsive(
                mobile: _buildContent(context, isOperator: isOperator, crossCount: 2, isMobile: isMobile),
                tablet: _buildContent(context, isOperator: isOperator, crossCount: 4, isMobile: isMobile),
                desktop: _buildContent(context, isOperator: isOperator, crossCount: isOperator ? 5 : 6, isMobile: isMobile),
              ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, {required bool isOperator, required int crossCount, bool isMobile = false}) {
    final operatorCards = [
      StatCardWidget(
        title: 'Total Orders',
        value: _totalOrders.toString(),
        icon: Icons.receipt_long_rounded,
        color: pri,
        subtitle: 'Live counts',
        onTap: isMobile ? null : () => Navigator.pushNamed(context, '/orders/customer'),
      ),
      StatCardWidget(
        title: 'In Production',
        value: _inProduction.toString(),
        icon: Icons.factory_rounded,
        color: accentBlue,
        subtitle: 'Active lines',
        onTap: isMobile ? null : () => Navigator.pushNamed(context, '/orders/planning'),
      ),
      StatCardWidget(
        title: 'Pending Dispatch',
        value: _pendingDispatch.toString(),
        icon: Icons.local_shipping_rounded,
        color: accentAmber,
        subtitle: 'Ready to ship',
        onTap: isMobile ? null : () => Navigator.pushNamed(context, '/dispatch'),
      ),
      StatCardWidget(
        title: 'Closed Orders',
        value: _closedCount.toString(),
        icon: Icons.verified_rounded,
        color: success,
        subtitle: 'Completed',
        onTap: isMobile ? null : () => Navigator.pushNamed(context, '/dispatch/closed'),
      ),
      StatCardWidget(
        title: 'Raw Inventory',
        value: _rawInventory.toString(),
        icon: Icons.inventory_2_rounded,
        color: alt,
        subtitle: 'Material types',
        onTap: isMobile ? null : () => Navigator.pushNamed(context, '/inventory/raw-check'),
      ),
    ];

    final adminCards = [
      StatCardWidget(
        title: 'Total Orders',
        value: _totalOrders.toString(),
        icon: Icons.receipt_long_rounded,
        color: pri,
        subtitle: 'Live counts',
        onTap: isMobile ? null : () => Navigator.pushNamed(context, '/orders/customer'),
      ),
      StatCardWidget(
        title: 'In Production',
        value: _inProduction.toString(),
        icon: Icons.factory_rounded,
        color: accentBlue,
        subtitle: 'Active lines',
        onTap: isMobile ? null : () => Navigator.pushNamed(context, '/orders/planning'),
      ),
      StatCardWidget(
        title: 'Pending Dispatch',
        value: _pendingDispatch.toString(),
        icon: Icons.local_shipping_rounded,
        color: accentAmber,
        subtitle: 'Ready to ship',
        onTap: isMobile ? null : () => Navigator.pushNamed(context, '/dispatch'),
      ),
      StatCardWidget(
        title: 'Closed Orders',
        value: _closedCount.toString(),
        icon: Icons.verified_rounded,
        color: success,
        subtitle: 'Completed',
        onTap: isMobile ? null : () => Navigator.pushNamed(context, '/dispatch/closed'),
      ),
      StatCardWidget(
        title: 'Raw Inventory',
        value: _rawInventory.toString(),
        icon: Icons.inventory_2_rounded,
        color: alt,
        subtitle: 'Material types',
        onTap: isMobile ? null : () => Navigator.pushNamed(context, '/inventory/raw-check'),
      ),
      StatCardWidget(
        title: 'Total Sales',
        value: '₹${_totalSalesAmount.toStringAsFixed(0)}',
        icon: Icons.currency_rupee_rounded,
        color: success,
        subtitle: 'Invoice amount',
        onTap: isMobile ? null : () => Navigator.pushNamed(context, '/sales/invoices'),
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Welcome & Introduction Header ──
          _buildWelcomeHeader(),
          const SizedBox(height: 24),

          // ── Stat Cards ──
          LayoutBuilder(
            builder: (context, constraints) {
              final totalWidth = constraints.maxWidth;
              final spacing = 12.0;
              final cardWidth = (totalWidth - (crossCount - 1) * spacing) / crossCount;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: (isOperator ? operatorCards : adminCards)
                    .map((card) => SizedBox(
                          width: cardWidth,
                          height: 110,
                          child: card,
                        ))
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 28),

          // ── Recent Active Orders & Machine Status Section ──
          _buildLowerOperationalSection(context),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // ─── INTRODUCTION / WELCOME HEADER ───────────────────────────────────────
  Widget _buildWelcomeHeader() {
    final hour = DateTime.now().hour;
    final greeting = hour < 12 ? 'Good Morning' : hour < 17 ? 'Good Afternoon' : 'Good Evening';
    final name = (ApiService.username ?? widget.userName).split(' ').first;
    final role = (ApiService.userRole ?? widget.userRole).toUpperCase();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [pri, buttonNavyLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: pri.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: TextWidget(
                        text: '$greeting, $name! 👋',
                        fontsize: headlinelittleSmall,
                        fontWeight: bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white38),
                      ),
                      child: TextWidget(
                        text: role,
                        fontsize: 10,
                        fontWeight: bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextWidget(
                  text: 'Here is your factory operational summary: active production lines, pending dispatches, and completed orders.',
                  fontsize: bodySmall,
                  fontWeight: normal,
                  color: Colors.white70,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    _introBadge(Icons.calendar_today_rounded, _formatTodayDate()),
                    _introBadge(Icons.check_circle_outline_rounded, '$_closedCount Orders Completed'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _introBadge(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: ter, size: 14),
        const SizedBox(width: 6),
        TextWidget(text: text, fontsize: 11, fontWeight: semiBold, color: Colors.white.withValues(alpha: 0.9)),
      ],
    );
  }

  String _formatTodayDate() {
    final now = DateTime.now();
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${now.day} ${months[now.month - 1]}, ${now.year}';
  }

  String _formatDueDate(DateTime? date) {
    if (date == null) return '—';
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${date.day} ${months[date.month - 1]}, ${date.year}';
  }

  // ─── LOWER OPERATIONAL SECTION: MACHINES + ALERTS & ACTIVE ORDERS ───────────
  Widget _buildLowerOperationalSection(BuildContext context) {
    const double cardHeight = 600.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 950;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Machine Floor Live Monitoring (flex 8) + Material Shortages (flex 4)
            if (isDesktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 8,
                    child: SizedBox(
                      height: cardHeight,
                      child: _buildMachineFloorCard(context, isDesktop: true),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    flex: 4,
                    child: SizedBox(
                      height: cardHeight,
                      child: _buildMaterialAlertsCard(context, isDesktop: true),
                    ),
                  ),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildMachineFloorCard(context, isDesktop: false),
                  const SizedBox(height: 20),
                  _buildMaterialAlertsCard(context, isDesktop: false),
                ],
              ),
            const SizedBox(height: 24),

            // 2. Active Production Orders Section
            _buildActiveOrdersCard(context, isDesktop: isDesktop),
          ],
        );
      },
    );
  }

  // ─── COMPONENT 1: LIVE MACHINE FLOOR CARD ─────────────────────────────────
  Widget _buildMachineFloorCard(BuildContext context, {bool isDesktop = true}) {
    final effectiveMachines = _getEffectiveMachines();
    final effectiveOrders = _getEffectiveOrders();
    final jobs = <Map<String, dynamic>>[];
    for (int i = 0; i < effectiveMachines.length; i++) {
      jobs.add(_resolveMachineJob(effectiveMachines[i], i, effectiveOrders));
    }

    return Container(
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Icon + Title + Count badge on left + (Mobile View All button)
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.precision_manufacturing_rounded,
                  color: Color(0xFF00A86B),
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        const Text(
                          'Live Machine Floor',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${effectiveMachines.length} Units',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF00A86B),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Real-time machine status, active parts & operator assignments',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (isDesktop)
            Expanded(
              child: _buildMachineFloorMonitoringContent(context, effectiveMachines, effectiveOrders, isDesktop: true),
            )
          else
            _buildMobileMachineFloorSummaryCard(context, jobs),
        ],
      ),
    );
  }

  // Mobile Dashboard Summary Card
  Widget _buildMobileMachineFloorSummaryCard(
    BuildContext context,
    List<Map<String, dynamic>> jobs,
  ) {
    final runningJobs = jobs.where((j) => (j['status'] as String) == 'Running').toList();
    final idleJobs = jobs.where((j) => (j['status'] as String) == 'Idle').toList();
    final runningPct = jobs.isEmpty ? 0 : ((runningJobs.length / jobs.length) * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Status metrics row: Running & Idle Badges
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFF16A34A),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${runningJobs.length} Running',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFFD97706),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${idleJobs.length} Idle',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Floor Activity Bar
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Floor Production Load',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
            Text(
              '$runningPct% Active',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Color(0xFF00A86B),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: (runningPct / 100.0).clamp(0.0, 1.0),
            minHeight: 5,
            backgroundColor: const Color(0xFFF1F5F9),
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF00A86B)),
          ),
        ),

        const SizedBox(height: 14),

        // Preview of Top 2 Running/Live Machines (Detailed Cards)
        ...((runningJobs.isNotEmpty ? runningJobs : jobs).take(2).map((j) => _buildMachineMobileCard(j))),

        const SizedBox(height: 4),

        // Tap to open Dialog / BottomSheet Button
        InkWell(
          onTap: () => _showMachineFloorModal(context, jobs),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFF00A86B).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF00A86B).withValues(alpha: 0.3)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.table_chart_rounded, size: 16, color: Color(0xFF00A86B)),
                const SizedBox(width: 8),
                Text(
                  'View All ${jobs.length} Machines',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF00A86B),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_forward_rounded, size: 14, color: Color(0xFF00A86B)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─── LIVE MACHINE FLOOR MODAL DIALOG (MOBILE VIEW) ────────────────────────
  void _showMachineFloorModal(BuildContext context, List<Map<String, dynamic>> jobs) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String filter = 'all'; // 'all', 'running', 'idle'
        bool showTable = false; // toggle between cards and table

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final runningJobs = jobs.where((j) => (j['status'] as String) == 'Running').toList();
            final idleJobs = jobs.where((j) => (j['status'] as String) == 'Idle').toList();
            final filtered = filter == 'running'
                ? runningJobs
                : filter == 'idle'
                    ? idleJobs
                    : jobs;

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.88,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  // Drag Handle
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Header Row
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.precision_manufacturing_rounded,
                            color: Color(0xFF00A86B),
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'Live Machine Floor',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E293B),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE8F5E9),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '${jobs.length} Units',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF00A86B),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Real-time machine floor monitoring',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          icon: const Icon(Icons.close_rounded, size: 22, color: Color(0xFF64748B)),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),
                  const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
                  const SizedBox(height: 10),

                  // Filter & View Toggle Row
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Filter Pills: All | Running | Idle
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _buildFilterChip('All (${jobs.length})', filter == 'all', () {
                                  setModalState(() => filter = 'all');
                                }),
                                const SizedBox(width: 6),
                                _buildFilterChip('● Running (${runningJobs.length})', filter == 'running', () {
                                  setModalState(() => filter = 'running');
                                }, activeColor: const Color(0xFF00A86B)),
                                const SizedBox(width: 6),
                                _buildFilterChip('● Idle (${idleJobs.length})', filter == 'idle', () {
                                  setModalState(() => filter = 'idle');
                                }, activeColor: const Color(0xFFD97706)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // View Toggle: Cards vs Table
                        InkWell(
                          onTap: () {
                            setModalState(() => showTable = !showTable);
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(showTable ? Icons.view_agenda_outlined : Icons.table_chart_outlined, size: 14, color: const Color(0xFF475569)),
                                const SizedBox(width: 4),
                                Text(
                                  showTable ? 'Cards' : 'Table',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Body: Cards or Table
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'No machines matching this filter.',
                              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                            ),
                          )
                        : showTable
                            ? SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  child: SizedBox(
                                    width: 700,
                                    child: Column(
                                      children: [
                                        // Table Header
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF8FAFC),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: const Color(0xFFE2E8F0)),
                                          ),
                                          child: Row(
                                            children: const [
                                              Expanded(flex: 2, child: Text('MACHINE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                                              SizedBox(width: 14),
                                              Expanded(flex: 3, child: Text('OPERATOR ASSIGNED', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                                              SizedBox(width: 14),
                                              Expanded(flex: 4, child: Text('RUNNING PART / JOB', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                                              SizedBox(width: 14),
                                              Expanded(flex: 3, child: Text('LIVE PROGRESS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                                              SizedBox(width: 14),
                                              Expanded(flex: 2, child: Text('STATUS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        ...filtered.map((j) => _buildMachineTableRow(j)),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                                itemCount: filtered.length,
                                itemBuilder: (ctx, i) => _buildMachineMobileCard(filtered[i]),
                              ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap, {Color activeColor = const Color(0xFF0F172A)}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withValues(alpha: 0.12) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? activeColor : const Color(0xFFE2E8F0),
            width: isSelected ? 1.2 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? activeColor : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }

  // ─── COMPONENT 2: ACTIVE PRODUCTION ORDERS CARD ───────────────────────────
  Widget _buildActiveOrdersCard(BuildContext context, {bool isDesktop = true}) {
    final effectiveOrders = _getEffectiveOrders();

    return Container(
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Icon + Title + Count badge on left, View All on right
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.receipt_long_rounded,
                        color: Color(0xFF2563EB),
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              const Text(
                                'Active Production Orders',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '${effectiveOrders.length} In Progress',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF2563EB),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Customer orders currently running through manufacturing stages',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (isDesktop) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => Navigator.pushNamed(context, '/orders/customer'),
                  borderRadius: BorderRadius.circular(6),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'View All',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(Icons.arrow_forward_rounded, size: 14, color: Color(0xFF2563EB)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          if (isDesktop)
            _buildOrdersTableContent(context, effectiveOrders)
          else
            _buildMobileActiveOrdersSummary(context, effectiveOrders),
        ],
      ),
    );
  }

  // Mobile Active Orders Summary Card
  Widget _buildMobileActiveOrdersSummary(
    BuildContext context,
    List<OrderModel> orders,
  ) {
    if (orders.isEmpty) {
      return _buildEmptyState('No matching active orders found.', Icons.receipt_long_outlined);
    }

    // Stages count breakdown
    final stagesMap = <String, int>{};
    for (final o in orders) {
      final label = _getOrderStageInfo(o)['label'] as String;
      stagesMap[label] = (stagesMap[label] ?? 0) + 1;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Quick stage pills
        if (stagesMap.isNotEmpty) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: stagesMap.entries.map((entry) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFDBEAFE)),
                ),
                child: Text(
                  '${entry.key}: ${entry.value}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1D4ED8),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
        ],

        // Preview of Top 2 Orders
        ...orders.take(2).map((o) => _buildMobileOrderCard(o)),

        const SizedBox(height: 4),

        // CTA Button to open full orders dialog
        InkWell(
          onTap: () => _showActiveOrdersModal(context, orders),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF2563EB).withValues(alpha: 0.3)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.receipt_long_rounded, size: 16, color: Color(0xFF2563EB)),
                const SizedBox(width: 8),
                Text(
                  'View All ${orders.length} Active Orders Details',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2563EB),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_forward_rounded, size: 14, color: Color(0xFF2563EB)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─── ACTIVE PRODUCTION ORDERS MODAL DIALOG (MOBILE VIEW) ───────────────────
  void _showActiveOrdersModal(BuildContext context, List<OrderModel> orders) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String selectedStage = 'all';
        bool showTable = false;

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final stages = <String>{};
            for (final o in orders) {
              final stageInfo = _getOrderStageInfo(o);
              stages.add(stageInfo['label'] as String);
            }

            final filtered = selectedStage == 'all'
                ? orders
                : orders.where((o) => (_getOrderStageInfo(o)['label'] as String) == selectedStage).toList();

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.88,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Header Row
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.receipt_long_rounded,
                            color: Color(0xFF2563EB),
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'Active Orders',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E293B),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEFF6FF),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '${orders.length} In Progress',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF2563EB),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Orders running through manufacturing stages',
                                style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          icon: const Icon(Icons.close_rounded, size: 22, color: Color(0xFF64748B)),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),
                  const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
                  const SizedBox(height: 10),

                  // Filter Chips & Table Toggle
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Filter Pills
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _buildFilterChip('All (${orders.length})', selectedStage == 'all', () {
                                  setModalState(() => selectedStage = 'all');
                                }, activeColor: const Color(0xFF2563EB)),
                                ...stages.map((st) {
                                  final count = orders.where((o) => (_getOrderStageInfo(o)['label'] as String) == st).length;
                                  return Padding(
                                    padding: const EdgeInsets.only(left: 6),
                                    child: _buildFilterChip('$st ($count)', selectedStage == st, () {
                                      setModalState(() => selectedStage = st);
                                    }, activeColor: const Color(0xFF2563EB)),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // View Toggle: Cards vs Table
                        InkWell(
                          onTap: () {
                            setModalState(() => showTable = !showTable);
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(showTable ? Icons.view_agenda_outlined : Icons.table_chart_outlined, size: 14, color: const Color(0xFF475569)),
                                const SizedBox(width: 4),
                                Text(
                                  showTable ? 'Cards' : 'Table',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Body
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'No orders matching this stage.',
                              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                            ),
                          )
                        : showTable
                            ? SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  child: SizedBox(
                                    width: 850,
                                    child: Column(
                                      children: [
                                        // Table Header
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF8FAFC),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(color: const Color(0xFFE2E8F0)),
                                          ),
                                          child: Row(
                                            children: const [
                                              Expanded(flex: 2, child: Text('ORDER ID', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                                              SizedBox(width: 14),
                                              Expanded(flex: 4, child: Text('CUSTOMER', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                                              SizedBox(width: 14),
                                              Expanded(flex: 4, child: Text('PART / PROJECT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                                              SizedBox(width: 14),
                                              Expanded(flex: 2, child: Text('DUE DATE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                                              SizedBox(width: 14),
                                              Expanded(flex: 3, child: Text('PROGRESS & QTY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                                              SizedBox(width: 14),
                                              Expanded(flex: 2, child: Text('STATUS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        ...filtered.map((o) => _buildOrderTableRow(context, o)),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                                itemCount: filtered.length,
                                itemBuilder: (ctx, i) => _buildMobileOrderCard(filtered[i]),
                              ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildOrderTableRow(BuildContext context, OrderModel o) {
    final stageInfo = _getOrderStageInfo(o);
    final progress = _getOrderProgressDetails(o);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, '/orders/customer'),
        hoverColor: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. ORDER ID
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    o.orderId,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // 2. CUSTOMER
              Expanded(
                flex: 4,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    o.customerName,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1E293B),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // 3. PART / PROJECT
              Expanded(
                flex: 4,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    o.productName.isNotEmpty
                        ? o.productName
                        : (o.items.isNotEmpty ? o.items.first.name : 'Component Job'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // 4. DUE DATE
              Expanded(
                flex: 2,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 12, color: Color(0xFF94A3B8)),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _formatDueDate(o.deliveryDate),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF475569),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),

              // 5. PROGRESS & QTY
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            '${progress['produced']} / ${progress['total']} pcs',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1E293B),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${progress['percentage']}%',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: progress['color'] as Color,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: ((progress['percentage'] as int) / 100.0).clamp(0.0, 1.0),
                        minHeight: 5,
                        backgroundColor: const Color(0xFFF1F5F9),
                        valueColor: AlwaysStoppedAnimation<Color>(progress['color'] as Color),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),

              // 6. ORDER STATUS
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: stageInfo['color'] as Color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          stageInfo['label'] as String,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: stageInfo['color'] as Color,
                          ),
                          overflow: TextOverflow.ellipsis,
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

  // ─── TAB 0: LIVE MACHINE FLOOR MONITORING ─────────────────────────────────
  Widget _buildMachineFloorMonitoringContent(
    BuildContext context,
    List<MachineModel> machines,
    List<OrderModel> orders, {
    bool isDesktop = true,
  }) {
    final jobs = <Map<String, dynamic>>[];
    for (int i = 0; i < machines.length; i++) {
      jobs.add(_resolveMachineJob(machines[i], i, orders));
    }

    if (jobs.isEmpty) {
      return _buildEmptyState('No matching machines found.', Icons.precision_manufacturing_outlined);
    }

    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 650) {
          return Column(
            children: jobs.map((j) => _buildMachineMobileCard(j)).toList(),
          );
        }

        final tableWidth = box.maxWidth > 700 ? box.maxWidth : 700.0;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: tableWidth,
            child: Column(
              children: [
                // Table Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: const [
                      Expanded(flex: 2, child: Text('MACHINE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                      SizedBox(width: 14),
                      Expanded(flex: 3, child: Text('OPERATOR ASSIGNED', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                      SizedBox(width: 14),
                      Expanded(flex: 4, child: Text('RUNNING PART / JOB', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                      SizedBox(width: 14),
                      Expanded(flex: 3, child: Text('LIVE PROGRESS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                      SizedBox(width: 14),
                      Expanded(flex: 2, child: Text('STATUS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                    ],
                  ),
                ),
                const SizedBox(height: 6),

                // Machine Rows
                if (isDesktop)
                  Expanded(
                    child: SingleChildScrollView(
                      primary: false,
                      child: Column(
                        children: jobs.map((job) => _buildMachineTableRow(job)).toList(),
                      ),
                    ),
                  )
                else
                  ...jobs.map((job) => _buildMachineTableRow(job)),
              ],
            ),
          ),
        );
      },
    );
  }

  String _cleanPartName(String rawName) {
    if (rawName.isEmpty || rawName == '—') return '—';
    return rawName.replaceAll(RegExp(r'\s*Lot\s*#?\s*\d+.*$', caseSensitive: false), '').trim();
  }

  Widget _buildMachineTableRow(Map<String, dynamic> job) {
    final operatorName = job['operator'] as String;
    final isInactive = (job['status'] as String) == 'Inactive' || (job['status'] as String) == 'Servicing';
    final isIdle = (job['status'] as String) == 'Idle';
    final isSetup = (job['status'] as String) == 'Setup';
    final hasJob = job['hasJob'] as bool;
    final cleanPart = _cleanPartName(job['partName'] as String);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 1. MACHINE (CODE)
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                job['machineCode'] as String,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),

          // 2. OPERATOR ASSIGNED
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerLeft,
              child: (operatorName == 'Unassigned' || isIdle)
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.person_off_outlined, size: 12, color: Color(0xFFD97706)),
                          SizedBox(width: 4),
                          Text(
                            'Unassigned',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFB45309),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Text(
                      operatorName,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isInactive ? const Color(0xFF94A3B8) : const Color(0xFF1E293B),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
            ),
          ),
          const SizedBox(width: 14),

          // 3. CURRENT RUNNING PART / JOB
          Expanded(
            flex: 4,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                hasJob ? cleanPart : (job['partName'] as String),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: hasJob ? const Color(0xFF1E293B) : const Color(0xFF64748B),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(width: 14),

          // 4. LIVE OUTPUT & PROGRESS
          Expanded(
            flex: 3,
            child: hasJob
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              '${job['produced']} / ${job['total']} pcs',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1E293B),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${job['percentage']}%',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF00A86B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: ((job['percentage'] as int) / 100.0).clamp(0.0, 1.0),
                          minHeight: 5,
                          backgroundColor: const Color(0xFFF1F5F9),
                          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF00A86B)),
                        ),
                      ),
                    ],
                  )
                : Text(
                    isInactive
                        ? 'Offline'
                        : (isSetup ? 'Setup / Calibration' : '—'),
                    style: TextStyle(
                      fontSize: (isInactive || isSetup) ? 12 : 13,
                      color: isInactive ? const Color(0xFFEF4444) : const Color(0xFF64748B),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
          const SizedBox(width: 14),

          // 5. STATUS
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                decoration: BoxDecoration(
                  color: job['statusBg'] as Color,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: job['statusBorder'] as Color),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: job['statusColor'] as Color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      job['status'] as String,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: job['statusColor'] as Color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Mobile Machine Card
  Widget _buildMachineMobileCard(Map<String, dynamic> job) {
    final operatorName = job['operator'] as String;
    final hasJob = job['hasJob'] as bool;
    final cleanPart = _cleanPartName(job['partName'] as String);

    final Color statusColor = job['statusColor'] as Color;
    final Color statusBg = job['statusBg'] as Color;
    final Color statusBorder = job['statusBorder'] as Color;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: hasJob ? const Color(0xFFE2E8F0) : const Color(0xFFFDE68A)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Machine Code • Machine Name + Status Pill
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Text(
                      job['machineCode'] as String,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      '•',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        job['machineName'] as String,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: statusBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      job['status'] as String,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Row 2: 2-Column: RUNNING PART / JOB  |  OPERATOR
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'RUNNING PART / JOB',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasJob ? cleanPart : 'Awaiting Next Job',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: hasJob ? FontWeight.bold : FontWeight.w500,
                        fontStyle: hasJob ? FontStyle.normal : FontStyle.italic,
                        color: hasJob ? const Color(0xFF1E293B) : const Color(0xFF94A3B8),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'OPERATOR',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (hasJob && operatorName != 'Unassigned')
                      Text(
                        operatorName,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.person_off_outlined, size: 10, color: Color(0xFFD97706)),
                            SizedBox(width: 3),
                            Text(
                              'Unassigned',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFB45309),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),

          if (hasJob) ...[
            const SizedBox(height: 8),
            // Progress Row: pieces produced / total | percentage
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${job['produced']} / ${job['total']} pcs',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                Text(
                  '${job['percentage']}%',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF00A86B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(2.5),
              child: LinearProgressIndicator(
                value: ((job['percentage'] as int) / 100.0).clamp(0.0, 1.0),
                minHeight: 4,
                backgroundColor: const Color(0xFFF1F5F9),
                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF00A86B)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ─── TAB 1: PRODUCTION ORDERS TABLE CONTENT ───────────────────────────────
  Widget _buildOrdersTableContent(
    BuildContext context,
    List<OrderModel> filteredOrders,
  ) {
    if (filteredOrders.isEmpty) {
      return _buildEmptyState('No matching active orders found.', Icons.receipt_long_outlined);
    }

    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 700) {
          return Column(
            children: filteredOrders.map((o) => _buildMobileOrderCard(o)).toList(),
          );
        }

        final tableWidth = box.maxWidth > 850 ? box.maxWidth : 850.0;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: tableWidth,
            child: Column(
              children: [
                // Table Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: const [
                      Expanded(flex: 2, child: Text('ORDER ID', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                      SizedBox(width: 14),
                      Expanded(flex: 4, child: Text('CUSTOMER', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                      SizedBox(width: 14),
                      Expanded(flex: 4, child: Text('PART / PROJECT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                      SizedBox(width: 14),
                      Expanded(flex: 2, child: Text('DUE DATE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                      SizedBox(width: 14),
                      Expanded(flex: 3, child: Text('PROGRESS & QTY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                      SizedBox(width: 14),
                      Expanded(flex: 2, child: Text('STATUS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF475569), letterSpacing: 0.5))),
                    ],
                  ),
                ),
                const SizedBox(height: 4),

                // Table Rows
                ...filteredOrders.take(6).map((o) => _buildOrderTableRow(context, o)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMobileOrderCard(OrderModel o) {
    final stageInfo = _getOrderStageInfo(o);
    final progress = _getOrderProgressDetails(o);
    final stageColor = stageInfo['color'] as Color;
    final stageLabel = stageInfo['label'] as String;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Order ID • Customer Name + Stage Pill
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Text(
                      o.orderId,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      '•',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        o.customerName,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: stageColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: stageColor.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: stageColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      stageLabel,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: stageColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Row 2: 2-Column: PRODUCT / JOB  |  DELIVERY DUE
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PRODUCT / JOB',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      o.productName.isNotEmpty ? o.productName : (o.items.isNotEmpty ? o.items.first.name : 'Component Job'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DELIVERY DUE',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 11, color: Color(0xFF64748B)),
                        const SizedBox(width: 4),
                        Text(
                          _formatDueDate(o.deliveryDate),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Row 3: Progress Numbers & Progress Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${progress['produced']} / ${progress['total']} pcs',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              Text(
                '${progress['percentage']}%',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: progress['color'] as Color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(2.5),
            child: LinearProgressIndicator(
              value: ((progress['percentage'] as int) / 100.0).clamp(0.0, 1.0),
              minHeight: 4,
              backgroundColor: const Color(0xFFF1F5F9),
              valueColor: AlwaysStoppedAnimation<Color>(progress['color'] as Color),
            ),
          ),
        ],
      ),
    );
  }

  // ─── COMPONENT 3: MATERIAL SHORTAGE ALERTS CARD ────────────────────────────
  Widget _buildMaterialAlertsCard(BuildContext context, {bool isDesktop = true}) {
    final shortages = _getEffectiveShortageMaterials();
    final criticalItems = shortages.where((m) =>
      (m.minStockLevel > 0 && m.availableQty <= m.minStockLevel * 0.35) || m.availableQty <= 0
    ).toList();
    final lowStockItems = shortages.where((m) => !criticalItems.contains(m)).toList();

    final content = shortages.isEmpty
        ? Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: const Row(
              children: [
                Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 18),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'All raw materials are above safety stock levels.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF166534),
                    ),
                  ),
                ),
              ],
            ),
          )
        : Scrollbar(
            controller: _shortageScrollController,
            thumbVisibility: shortages.length > 4,
            thickness: 5,
            radius: const Radius.circular(4),
            child: SingleChildScrollView(
              controller: _shortageScrollController,
              primary: false,
              padding: const EdgeInsets.only(right: 6),
              child: Column(
                children: shortages.map((m) => _buildShortageItem(m)).toList(),
              ),
            ),
          );

    return Container(
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: Title and badge (View All for mobile)
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFFDC2626),
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        const Text(
                          'Material Shortages',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFFECACA)),
                          ),
                          child: Text(
                            '${shortages.length} Low',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFB91C1C),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Materials below safety threshold',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Shortage items list: Scrollable inside Expanded on desktop, compact summary on mobile
          if (isDesktop)
            Expanded(child: content)
          else
            _buildMobileMaterialShortagesSummary(context, shortages, criticalItems, lowStockItems),
        ],
      ),
    );
  }

  // Mobile Material Shortages Summary Card
  Widget _buildMobileMaterialShortagesSummary(
    BuildContext context,
    List<RawMaterialModel> shortages,
    List<RawMaterialModel> criticalItems,
    List<RawMaterialModel> lowStockItems,
  ) {
    if (shortages.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FDF4),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFBBF7D0)),
        ),
        child: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 18),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'All raw materials are above safety stock levels.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF166534),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Metrics Row: Critical count & Low Stock count
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFFDC2626),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${criticalItems.length} Critical',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFB91C1C),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFFD97706),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${lowStockItems.length} Low Stock',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // Preview of Top 2 Critical Items
        Column(
          children: (criticalItems.isNotEmpty ? criticalItems : shortages).take(2).map((m) {
            return _buildShortageItem(m);
          }).toList(),
        ),

        const SizedBox(height: 4),

        // CTA Button to open full dialog
        InkWell(
          onTap: () => _showMaterialShortagesModal(context, shortages),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFDC2626).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFDC2626).withValues(alpha: 0.3)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.inventory_2_rounded, size: 16, color: Color(0xFFDC2626)),
                const SizedBox(width: 8),
                Text(
                  'View All ${shortages.length} Shortage Materials',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFDC2626),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_forward_rounded, size: 14, color: Color(0xFFDC2626)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─── MATERIAL SHORTAGES MODAL DIALOG (MOBILE VIEW) ────────────────────────
  void _showMaterialShortagesModal(BuildContext context, List<RawMaterialModel> shortages) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String filter = 'all'; // 'all', 'critical', 'low'

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final criticalItems = shortages.where((m) =>
              (m.minStockLevel > 0 && m.availableQty <= m.minStockLevel * 0.35) || m.availableQty <= 0
            ).toList();
            final lowStockItems = shortages.where((m) => !criticalItems.contains(m)).toList();
            final filtered = filter == 'critical'
                ? criticalItems
                : filter == 'low'
                    ? lowStockItems
                    : shortages;

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.88,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Header
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.warning_amber_rounded,
                            color: Color(0xFFDC2626),
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'Material Shortages',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E293B),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF2F2),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: const Color(0xFFFECACA)),
                                    ),
                                    child: Text(
                                      '${shortages.length} Low',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFB91C1C),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Materials below safety threshold levels',
                                style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          icon: const Icon(Icons.close_rounded, size: 22, color: Color(0xFF64748B)),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),
                  const Divider(height: 1, thickness: 1, color: Color(0xFFF1F5F9)),
                  const SizedBox(height: 10),

                  // Filter Chips
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip('All (${shortages.length})', filter == 'all', () {
                            setModalState(() => filter = 'all');
                          }),
                          const SizedBox(width: 6),
                          _buildFilterChip('● Critical (${criticalItems.length})', filter == 'critical', () {
                            setModalState(() => filter = 'critical');
                          }, activeColor: const Color(0xFFDC2626)),
                          const SizedBox(width: 6),
                          _buildFilterChip('● Low Stock (${lowStockItems.length})', filter == 'low', () {
                            setModalState(() => filter = 'low');
                          }, activeColor: const Color(0xFFD97706)),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Body
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(
                            child: Text(
                              'No materials matching this filter.',
                              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                            itemCount: filtered.length,
                            itemBuilder: (ctx, i) => _buildShortageItem(filtered[i]),
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _resolveMaterialSize(RawMaterialModel m) {
    if (m.size.trim().isNotEmpty) return m.size.trim();
    if (m.dimension != null && m.dimension!.trim().isNotEmpty) return m.dimension!.trim();
    if ((m.width?.trim().isNotEmpty == true) && (m.thickness?.trim().isNotEmpty == true)) {
      return '${m.width!.trim()} x ${m.thickness!.trim()}';
    }
    if (m.radius?.trim().isNotEmpty == true) return 'R ${m.radius!.trim()}';
    return '';
  }

  Widget _buildShortageItem(RawMaterialModel m) {
    final isCritical = (m.minStockLevel > 0 && m.availableQty <= m.minStockLevel * 0.35) || m.availableQty <= 0;
    final gradeText = m.grade != null && m.grade!.trim().isNotEmpty ? m.grade!.trim() : '';
    final sizeText = _resolveMaterialSize(m);
    final deficit = (m.minStockLevel - m.availableQty) > 0 ? (m.minStockLevel - m.availableQty) : 0.0;
    final stockRatio = m.minStockLevel > 0 ? (m.availableQty / m.minStockLevel).clamp(0.0, 1.0) : 0.0;
    final stockPct = (stockRatio * 100).round();

    final Color statusColor = isCritical ? const Color(0xFFDC2626) : const Color(0xFFD97706);
    final Color statusBg = isCritical ? const Color(0xFFFEF2F2) : const Color(0xFFFFFBEB);
    final Color statusBorder = isCritical ? const Color(0xFFFECACA) : const Color(0xFFFDE68A);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: statusBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Material Name & Status Pill
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  m.name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: statusBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isCritical ? 'Critical' : 'Low Stock',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Row 2: 2-Column: SPECIFICATIONS  |  SHORTAGE DEFICIT
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SPECIFICATIONS',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        if (gradeText.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              gradeText,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF334155),
                              ),
                            ),
                          ),
                        if (sizeText.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              sizeText,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF334155),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SHORTAGE DEFICIT',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '-${deficit.toStringAsFixed(0)} ${m.unit}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Row 3: Available vs Safety Stock & Stock Level Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Stock: ${m.availableQty.toStringAsFixed(0)} / ${m.minStockLevel.toStringAsFixed(0)} ${m.unit}',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              Text(
                '$stockPct% Safe Level',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: statusColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(2.5),
            child: LinearProgressIndicator(
              value: stockRatio,
              minHeight: 4,
              backgroundColor: const Color(0xFFF1F5F9),
              valueColor: AlwaysStoppedAnimation<Color>(statusColor),
            ),
          ),
        ],
      ),
    );
  }

  List<RawMaterialModel> _getEffectiveShortageMaterials() {
    if (_lowStockMaterials.isNotEmpty) {
      return _lowStockMaterials;
    }
    return const [
      RawMaterialModel(
        id: 'MAT-001',
        name: 'ALLOY STEEL ROUND BAR',
        unit: 'ft',
        availableQty: 5,
        minStockLevel: 100,
        grade: 'SS 304',
        size: 'Ø 25 mm',
      ),
      RawMaterialModel(
        id: 'MAT-002',
        name: 'HIGH TENSILE STEEL BAR',
        unit: 'ft',
        availableQty: 8,
        minStockLevel: 100,
        grade: 'EN 24',
        size: 'Ø 32 mm',
      ),
      RawMaterialModel(
        id: 'MAT-003',
        name: 'CARBON STEEL ROUND BAR',
        unit: 'ft',
        availableQty: 12,
        minStockLevel: 100,
        grade: 'EN 8',
        size: 'Ø 28 mm',
      ),
      RawMaterialModel(
        id: 'MAT-004',
        name: 'CHROME MOLY BAR',
        unit: 'ft',
        availableQty: 15,
        minStockLevel: 100,
        grade: 'AISI 4140',
        size: 'Ø 35 mm',
      ),
      RawMaterialModel(
        id: 'MAT-005',
        name: 'MILD STEEL FLAT BAR',
        unit: 'ft',
        availableQty: 18,
        minStockLevel: 100,
        grade: 'IS 2062',
        size: '50 x 12 mm',
      ),
      RawMaterialModel(
        id: 'MAT-006',
        name: 'ALLOY STEEL HEX BAR',
        unit: 'ft',
        availableQty: 22,
        minStockLevel: 100,
        grade: 'EN 19',
        size: 'Hex 24 mm',
      ),
      RawMaterialModel(
        id: 'MAT-007',
        name: 'ALUMINIUM ROUND BAR',
        unit: 'kg',
        availableQty: 15,
        minStockLevel: 50,
        grade: '2024-T3',
        size: 'Ø 40 mm',
      ),
      RawMaterialModel(
        id: 'MAT-008',
        name: 'STAINLESS STEEL BAR',
        unit: 'kg',
        availableQty: 10,
        minStockLevel: 40,
        grade: 'SS 316L',
        size: 'Ø 20 mm',
      ),
      RawMaterialModel(
        id: 'MAT-009',
        name: 'BRASS HEXAGON ROD',
        unit: 'kg',
        availableQty: 12,
        minStockLevel: 45,
        grade: 'IS 319',
        size: 'Hex 19 mm',
      ),
      RawMaterialModel(
        id: 'MAT-010',
        name: 'COPPER BUSBAR STRIP',
        unit: 'kg',
        availableQty: 6,
        minStockLevel: 30,
        grade: 'C11000',
        size: '25 x 5 mm',
      ),
      RawMaterialModel(
        id: 'MAT-011',
        name: 'TOOL STEEL ROUND BAR',
        unit: 'kg',
        availableQty: 8,
        minStockLevel: 35,
        grade: 'AISI D2',
        size: 'Ø 22 mm',
      ),
      RawMaterialModel(
        id: 'MAT-012',
        name: 'TITANIUM ROUND BAR',
        unit: 'kg',
        availableQty: 4,
        minStockLevel: 20,
        grade: 'Ti-6Al-4V',
        size: 'Ø 18 mm',
      ),
    ];
  }



  // ─── HELPERS ─────────────────────────────────────────────────────────────
  List<OrderModel> _buildSampleActiveOrders() {
    final now = DateTime.now();
    final dDate = now.add(const Duration(days: 14));
    return [
      OrderModel(
        orderId: 'ORDER-0021',
        customerId: 'CUST-001',
        customerName: 'RAJPUT GUN SERVICE',
        productName: 'PROJECT-OL_680',
        quantity: 90,
        orderDate: now,
        deliveryDate: dDate,
        status: 'in_production',
        currentStep: 12,
        assignedMachine: 'VMC-01',
        assignedOperator: 'Ramesh Kumar',
        items: [
          OrderItemModel(
            name: 'PROJECT-OL_680',
            rate: 1450,
            quantity: 90,
            amount: 130500,
            producedQty: 54,
            materialRequired: 'Aluminium Alloy 2024',
            assignedMachine: 'VMC-01',
            assignedOperator: 'Ramesh Kumar',
          ),
        ],
      ),
      OrderModel(
        orderId: 'ORDER-0020',
        customerId: 'CUST-001',
        customerName: 'RAJPUT GUN SERVICE',
        productName: 'BARREL COVER',
        quantity: 1201,
        orderDate: now,
        deliveryDate: dDate,
        status: 'in_production',
        currentStep: 10,
        assignedMachine: 'VMC-7',
        assignedOperator: 'Ramesh Kumar',
        items: [
          OrderItemModel(
            name: 'BARREL COVER',
            rate: 320,
            quantity: 1201,
            amount: 384320,
            producedQty: 540,
            materialRequired: 'Mild Steel AISI 1045',
            assignedMachine: 'VMC-7',
            assignedOperator: 'Ramesh Kumar',
          ),
        ],
      ),
      OrderModel(
        orderId: 'ORDER-0019',
        customerId: 'CUST-002',
        customerName: 'M/S SIGNET CONDUCTORS PVT LTD',
        productName: 'SLING SCREW',
        quantity: 641,
        orderDate: now,
        deliveryDate: dDate,
        status: 'in_production',
        currentStep: 11,
        assignedMachine: 'CNC-1',
        assignedOperator: 'Ramesh Kumar',
        items: [
          OrderItemModel(
            name: 'SLING SCREW',
            rate: 180,
            quantity: 641,
            amount: 115380,
            producedQty: 512,
            materialRequired: 'SS 409',
            assignedMachine: 'CNC-1',
            assignedOperator: 'Ramesh Kumar',
          ),
        ],
      ),
      OrderModel(
        orderId: 'ORDER-0018',
        customerId: 'CUST-003',
        customerName: 'NANDA MANUFACTURERS PVT LTD',
        productName: 'DRAGON ACTION BAR',
        quantity: 20,
        orderDate: now,
        deliveryDate: dDate,
        status: 'in_production',
        currentStep: 9,
        assignedMachine: 'VMC-6',
        assignedOperator: 'Amit Shahu',
        items: [
          OrderItemModel(
            name: 'DRAGON ACTION BAR',
            rate: 2200,
            quantity: 20,
            amount: 44000,
            producedQty: 7,
            materialRequired: 'Mild Steel AISI 1045',
            assignedMachine: 'VMC-6',
            assignedOperator: 'Amit Shahu',
          ),
        ],
      ),
      OrderModel(
        orderId: 'ORDER-0017',
        customerId: 'CUST-002',
        customerName: 'M/S SIGNET CONDUCTORS PVT LTD',
        productName: 'HAMMER HOUSING (17X)',
        quantity: 300,
        orderDate: now,
        deliveryDate: dDate,
        status: 'in_production',
        currentStep: 10,
        assignedMachine: 'VMC-5',
        assignedOperator: 'Amit Shahu',
        items: [
          OrderItemModel(
            name: 'HAMMER HOUSING (17X)',
            rate: 1950,
            quantity: 300,
            amount: 585000,
            producedQty: 195,
            materialRequired: 'Mild Steel AISI 1045',
            assignedMachine: 'VMC-5',
            assignedOperator: 'Amit Shahu',
          ),
        ],
      ),
      OrderModel(
        orderId: 'ORDER-0016',
        customerId: 'CUST-003',
        customerName: 'NANDA MANUFACTURERS PVT LTD',
        productName: 'PROJECT-DRAGON',
        quantity: 20,
        orderDate: now,
        deliveryDate: dDate,
        status: 'in_production',
        currentStep: 10,
        assignedMachine: 'JYOTI-3',
        assignedOperator: 'Suresh Sharma',
        items: [
          OrderItemModel(
            name: 'PROJECT-DRAGON',
            rate: 3400,
            quantity: 20,
            amount: 68000,
            producedQty: 5,
            materialRequired: 'Mild Steel • AISI 1045',
            assignedMachine: 'JYOTI-3',
            assignedOperator: 'Suresh Sharma',
          ),
        ],
      ),
    ];
  }

  List<OrderModel> _getEffectiveOrders() {
    if (_liveOrders.isNotEmpty) return _liveOrders;
    return _buildSampleActiveOrders();
  }

  List<MachineModel> _getEffectiveMachines() {
    if (_machines.length >= 4) return _machines;
    final effective = List<MachineModel>.from(_machines);
    final defaults = [
      const MachineModel(code: 'VMC-01', name: 'VMC 01 (HAAS VF-2)', type: 'Vertical Machining Center', status: 'In Use'),
      const MachineModel(code: 'CNC-LATHE-01', name: 'CNC Lathe 01 (BFW)', type: 'Turning Center', status: 'In Use'),
      const MachineModel(code: 'VMC-02', name: 'VMC 02 (Brother Speedio)', type: 'High Speed VMC', status: 'Maintenance'),
      const MachineModel(code: 'WIRE-EDM-01', name: 'Wire Cut EDM 01 (Electronica)', type: 'Wire EDM', status: 'Available'),
      const MachineModel(code: 'SURFACE-01', name: 'Surface Grinder 01', type: 'Grinding', status: 'Inactive'),
      const MachineModel(code: 'VMC-03', name: 'VMC 03 (Doosan DNM-500)', type: 'Vertical Machining Center', status: 'In Use'),
    ];
    for (var d in defaults) {
      if (!effective.any((m) => m.code.toUpperCase() == d.code.toUpperCase())) {
        effective.add(d);
      }
    }
    return effective;
  }

  Map<String, dynamic> _resolveMachineJob(MachineModel machine, int index, List<OrderModel> orders) {
    final mCode = machine.code.trim();
    final mName = machine.name.trim();
    final mStatus = machine.status.trim().toLowerCase();

    // 1. Maintenance / Servicing / Inactive status check from master data
    final isMaintenance = mStatus == 'maintenance' || mStatus == 'servicing' || mStatus == 'repair';
    final isInactive = mStatus == 'inactive' || mStatus == 'scrap' || mStatus == 'offline';
    if (isMaintenance || isInactive) {
      return {
        'machineCode': mCode,
        'machineName': mName,
        'hasJob': false,
        'partName': '—',
        'material': 'Routine Maintenance',
        'customer': 'Internal Servicing',
        'operator': 'Maintenance Team',
        'produced': 0,
        'total': 0,
        'percentage': 0,
        'status': 'Servicing',
        'statusColor': const Color(0xFFEF4444),
        'statusBg': const Color(0xFFFEE2E2),
        'statusBorder': const Color(0xFFFECACA),
        'orderId': '',
      };
    }

    // 2. Setup status check
    if (mStatus == 'setup') {
      return {
        'machineCode': mCode,
        'machineName': mName,
        'hasJob': false,
        'partName': 'Fixture & Tooling Setup',
        'material': 'Calibration',
        'customer': 'Internal',
        'operator': 'Tooling Tech',
        'produced': 0,
        'total': 0,
        'percentage': 0,
        'status': 'Setup',
        'statusColor': const Color(0xFFF59E0B),
        'statusBg': const Color(0xFFFEF3C7),
        'statusBorder': const Color(0xFFFDE68A),
        'orderId': '',
      };
    }

    // Code comparison matcher (handles VMC-01 vs VMC-1, case insensitivity, etc.)
    bool isMatch(String target) {
      if (target.isEmpty) return false;
      final t = target.trim().toLowerCase();
      final c = mCode.toLowerCase();
      final n = mName.toLowerCase();
      if (t == c || t == n) return true;
      if (c.replaceAll('-0', '-') == t.replaceAll('-0', '-')) return true;
      if (c.replaceAll(RegExp(r'[^a-z0-9]'), '') == t.replaceAll(RegExp(r'[^a-z0-9]'), '')) return true;
      return false;
    }

    // 3. Search for an active production order appointed/assigned to this machine
    OrderModel? matchedOrder;
    OrderItemModel? matchedItem;

    for (var o in orders) {
      final s = o.status.trim().toLowerCase();
      if (s == 'closed' || s == 'completed' || s == 'cancelled') continue;

      final topAssigned = (o.assignedMachine ?? '').trim();
      for (var it in o.items) {
        final itemAssigned = (it.assignedMachine ?? '').trim();
        if (isMatch(itemAssigned) || isMatch(topAssigned)) {
          matchedOrder = o;
          matchedItem = it;
          break;
        }
      }
      if (matchedOrder != null) break;

      if (isMatch(topAssigned)) {
        matchedOrder = o;
        if (o.items.isNotEmpty) matchedItem = o.items.first;
        break;
      }
    }

    // 4. If an active production order is appointed, render as Running
    if (matchedOrder != null) {
      final prog = _getOrderProgressDetails(matchedOrder);
      final it = matchedItem;
      final partTitle = (it != null && it.name.isNotEmpty)
          ? it.name
          : (matchedOrder.productName.isNotEmpty ? matchedOrder.productName : 'Active Job');
      final mat = (it != null && it.materialRequired.isNotEmpty)
          ? it.materialRequired
          : 'Mild Steel AISI 1045';
      final op = (it != null && it.assignedOperator != null && it.assignedOperator!.isNotEmpty)
          ? it.assignedOperator!
          : ((matchedOrder.assignedOperator != null && matchedOrder.assignedOperator!.isNotEmpty)
              ? matchedOrder.assignedOperator!
              : 'Ramesh Kumar');

      return {
        'machineCode': mCode,
        'machineName': mName,
        'hasJob': true,
        'partName': partTitle,
        'material': mat,
        'customer': matchedOrder.customerName,
        'operator': op,
        'produced': prog['produced'],
        'total': prog['total'],
        'percentage': prog['percentage'],
        'status': 'Running',
        'statusColor': const Color(0xFF047857),
        'statusBg': const Color(0xFFDCFCE7),
        'statusBorder': const Color(0xFFA7F3D0),
        'orderId': matchedOrder.orderId,
      };
    }

    // 5. No production appointed or scheduled -> Highlighted IDLE state
    return {
      'machineCode': mCode,
      'machineName': mName,
      'hasJob': false,
      'partName': 'Awaiting Next Job',
      'material': 'Ready for Allocation',
      'customer': 'Available',
      'operator': 'Unassigned',
      'produced': 0,
      'total': 0,
      'percentage': 0,
      'status': 'Idle',
      'statusColor': const Color(0xFFD97706),
      'statusBg': const Color(0xFFFEF3C7),
      'statusBorder': const Color(0xFFFDE68A),
      'orderId': '',
    };
  }


  Map<String, dynamic> _getOrderStageInfo(OrderModel o) {
    final s = o.status.toLowerCase().replaceAll(' ', '_').replaceAll('-', '_');
    final step = o.currentStep;

    if (s == 'closed' || s == 'completed' || step >= 24) {
      return {
        'label': 'Completed',
        'color': const Color(0xFF059669),
        'bg': const Color(0xFFECFDF5),
        'border': const Color(0xFFA7F3D0),
      };
    } else if (s == 'dispatched' || s == 'pending_dispatch' || s == 'pending dispatch' || step >= 19) {
      return {
        'label': 'Ready for Challan',
        'color': const Color(0xFF059669),
        'bg': const Color(0xFFECFDF5),
        'border': const Color(0xFFA7F3D0),
      };
    } else if (s == 'quality_check' || s == 'qc' || s == 'inspection' || (step >= 16 && step < 19)) {
      return {
        'label': 'QC Inspection',
        'color': const Color(0xFFD97706),
        'bg': const Color(0xFFFFFBEB),
        'border': const Color(0xFFFDE68A),
      };
    } else if (s == 'in_production' || s == 'wip' || s == 'shop_floor' || (step >= 8 && step < 16)) {
      return {
        'label': 'In Production',
        'color': const Color(0xFF2563EB),
        'bg': const Color(0xFFEFF6FF),
        'border': const Color(0xFFBFDBFE),
      };
    } else {
      return {
        'label': 'Planning',
        'color': const Color(0xFF475569),
        'bg': const Color(0xFFF8FAFC),
        'border': const Color(0xFFE2E8F0),
      };
    }
  }

  Map<String, dynamic> _getOrderProgressDetails(OrderModel o) {
    int totalQty = o.items.isNotEmpty
        ? o.items.fold(0, (sum, i) => sum + i.quantity)
        : o.quantity;
    if (totalQty <= 0) totalQty = 1;

    int produced = 0;
    if (o.items.isNotEmpty) {
      produced = o.items.fold(0, (sum, i) => sum + i.producedQty);
    }

    final s = o.status.toLowerCase();
    if (produced == 0) {
      if (s == 'closed' || s == 'completed' || o.currentStep >= 24 || s == 'dispatched') {
        produced = totalQty;
      } else if (s == 'quality_check' || o.currentStep >= 16) {
        produced = totalQty;
      } else if (s == 'in_production' || o.currentStep >= 8) {
        final ratio = (o.currentStep - 8) / (16 - 8);
        produced = (totalQty * ratio.clamp(0.2, 0.8)).round();
      }
    }

    final percentage = ((produced / totalQty) * 100).clamp(0, 100).round();

    Color progressColor;
    if (percentage == 100) {
      progressColor = const Color(0xFF059669);
    } else if (percentage >= 50) {
      progressColor = const Color(0xFF2563EB);
    } else if (percentage > 0) {
      progressColor = const Color(0xFFD97706);
    } else {
      progressColor = const Color(0xFF94A3B8);
    }

    return {
      'produced': produced,
      'total': totalQty,
      'percentage': percentage,
      'color': progressColor,
    };
  }

  Widget _buildEmptyState(String msg, IconData icon) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: secText.withValues(alpha: 0.5)),
          const SizedBox(height: 10),
          TextWidget(
            text: msg,
            fontsize: bodySmall,
            fontWeight: medium,
            color: secText,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
