import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:techno_cart/widget/keyboard_shortcuts_dialog.dart';

class ShortcutsWrapper extends StatefulWidget {
  final Widget child;

  const ShortcutsWrapper({
    super.key,
    required this.child,
  });

  @override
  State<ShortcutsWrapper> createState() => _ShortcutsWrapperState();
}

class _ShortcutsWrapperState extends State<ShortcutsWrapper> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleGlobalKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleGlobalKeyEvent);
    _focusNode.dispose();
    super.dispose();
  }

  bool _handleGlobalKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (!mounted) return false;

    // Only allow the current active page route to handle global keyboard shortcuts
    // This prevents background routes in the Navigator stack from opening duplicate dialogs
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent && !KeyboardShortcutsDialog.isOpen) {
      return false;
    }

    final physical = event.physicalKey;
    final logical = event.logicalKey;

    // Ignore non-Option modifier-only key press events (Cmd / Ctrl / Shift key down by itself)
    if (logical == LogicalKeyboardKey.metaLeft ||
        logical == LogicalKeyboardKey.metaRight ||
        logical == LogicalKeyboardKey.controlLeft ||
        logical == LogicalKeyboardKey.controlRight ||
        logical == LogicalKeyboardKey.shiftLeft ||
        logical == LogicalKeyboardKey.shiftRight) {
      return false;
    }

    // ── Toggle Shortcuts List Panel on Option ⌥ (Mac) / Alt (Win) / F1 key press ──
    if (logical == LogicalKeyboardKey.f1 ||
        logical == LogicalKeyboardKey.altLeft ||
        logical == LogicalKeyboardKey.altRight ||
        logical == LogicalKeyboardKey.alt) {
      _toggleShortcutsDialog();
      return true;
    }

    final keys = HardwareKeyboard.instance.logicalKeysPressed;
    final isAlt = keys.contains(LogicalKeyboardKey.alt) ||
        keys.contains(LogicalKeyboardKey.altLeft) ||
        keys.contains(LogicalKeyboardKey.altRight) ||
        HardwareKeyboard.instance.isAltPressed;

    final isMeta = keys.contains(LogicalKeyboardKey.meta) ||
        keys.contains(LogicalKeyboardKey.metaLeft) ||
        keys.contains(LogicalKeyboardKey.metaRight) ||
        HardwareKeyboard.instance.isMetaPressed;

    final char = event.character;

    // ── Physical Key & Mac Option Special Char matching ──
    // Sales Invoices & Orders (Option+S / Cmd+S / 'ß')
    if (((isAlt || isMeta) && (physical == PhysicalKeyboardKey.keyS || logical == LogicalKeyboardKey.keyS)) || char == 'ß') {
      _navigateTo('/sales/invoices');
      return true;
    }
    // Purchase Invoices (Option+P / Cmd+P / 'π')
    if (((isAlt || isMeta) && (physical == PhysicalKeyboardKey.keyP || logical == LogicalKeyboardKey.keyP)) || char == 'π') {
      _navigateTo('/purchases/invoices');
      return true;
    }
    // Quotations (Option+Q / Cmd+Q / 'œ')
    if (((isAlt || isMeta) && (physical == PhysicalKeyboardKey.keyQ || logical == LogicalKeyboardKey.keyQ)) || char == 'œ') {
      _navigateTo('/sales/quotations');
      return true;
    }
    // Item Requirements (Option+M / Cmd+M / 'µ')
    if (((isAlt || isMeta) && (physical == PhysicalKeyboardKey.keyM || logical == LogicalKeyboardKey.keyM)) || char == 'µ') {
      _navigateTo('/master-data/item-requirements');
      return true;
    }
    // Dashboard (Option+D / Cmd+D / '∂')
    if (((isAlt || isMeta) && (physical == PhysicalKeyboardKey.keyD || logical == LogicalKeyboardKey.keyD)) || char == '∂') {
      _navigateTo('/dashboard');
      return true;
    }
    // Production Planning (Option+B / Cmd+B / '∫')
    if (((isAlt || isMeta) && (physical == PhysicalKeyboardKey.keyB || logical == LogicalKeyboardKey.keyB)) || char == '∫') {
      _navigateTo('/orders/planning');
      return true;
    }
    // Raw Material Check (Option+R / Cmd+R / '®')
    if (((isAlt || isMeta) && (physical == PhysicalKeyboardKey.keyR || logical == LogicalKeyboardKey.keyR)) || char == '®') {
      _navigateTo('/inventory/raw-check');
      return true;
    }
    // Tool Master (Option+T / Cmd+T / '†')
    if (((isAlt || isMeta) && (physical == PhysicalKeyboardKey.keyT || logical == LogicalKeyboardKey.keyT)) || char == '†') {
      _navigateTo('/master-data/tools');
      return true;
    }

    return false;
  }

  void _toggleShortcutsDialog() {
    if (KeyboardShortcutsDialog.isOpen) {
      Navigator.of(context, rootNavigator: true).maybePop();
    } else {
      KeyboardShortcutsDialog.show(context);
    }
  }

  void _navigateTo(String routeName) {
    if (KeyboardShortcutsDialog.isOpen) {
      Navigator.of(context, rootNavigator: true).maybePop();
    }
    final currentRoute = ModalRoute.of(context)?.settings.name;
    if (currentRoute != routeName) {
      Navigator.pushNamed(context, routeName);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      child: widget.child,
    );
  }
}
