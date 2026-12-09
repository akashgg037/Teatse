import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/text_widget.dart';

class KeyboardShortcutsDialog extends StatefulWidget {
  const KeyboardShortcutsDialog({super.key});

  static bool isOpen = false;

  static Future<dynamic> show(BuildContext context) {
    if (isOpen) return Future.value();
    isOpen = true;
    return showDialog(
      context: context,
      barrierDismissible: true,
      useRootNavigator: true,
      builder: (_) => const KeyboardShortcutsDialog(),
    ).whenComplete(() {
      isOpen = false;
    });
  }

  @override
  State<KeyboardShortcutsDialog> createState() => _KeyboardShortcutsDialogState();
}

class _KeyboardShortcutsDialogState extends State<KeyboardShortcutsDialog> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _closeDialog() {
    if (mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (event) {
        if (event is KeyDownEvent) {
          final key = event.logicalKey;
          if (key == LogicalKeyboardKey.escape ||
              key == LogicalKeyboardKey.f1 ||
              key == LogicalKeyboardKey.altLeft ||
              key == LogicalKeyboardKey.altRight ||
              key == LogicalKeyboardKey.alt) {
            _closeDialog();
          }
        }
      },
      child: Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 12,
      backgroundColor: priBg,
      child: Container(
        width: 520,
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ──
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextWidget(
                      text: 'Keyboard shortcuts',
                      fontsize: headlineSmall,
                      fontWeight: bold,
                      color: priText,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        TextWidget(
                          text: 'Press ',
                          fontsize: bodySmall,
                          color: secText,
                        ),
                        _buildKeyPill('⌥ Option'),
                        TextWidget(
                          text: ' (Mac) or ',
                          fontsize: bodySmall,
                          color: secText,
                        ),
                        _buildKeyPill('Alt'),
                        TextWidget(
                          text: ' (Win) / ',
                          fontsize: bodySmall,
                          color: secText,
                        ),
                        _buildKeyPill('F1'),
                        TextWidget(
                          text: ' to toggle panel',
                          fontsize: bodySmall,
                          color: secText,
                        ),
                      ],
                    ),
                  ],
                ),
                IconButton(
                  onPressed: _closeDialog,
                  icon: Icon(Icons.close_rounded, color: secText, size: 22),
                  tooltip: 'Close (Esc)',
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1, color: dividerColor),
            const SizedBox(height: 16),

            // ── Content List ──
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Form Actions ──
                    _buildSectionHeader('Form Actions'),
                    _buildDualShortcutRow('Save Form', winKeys: ['Ctrl', 'S'], macKeys: ['⌘ Cmd', 'S']),
                    _buildDualShortcutRow('Save (ERP)', winKeys: ['Alt', 'Enter'], macKeys: ['⌥ Option', 'Enter']),
                    _buildDualShortcutRow('Save & New', winKeys: ['Shift', 'Enter'], macKeys: ['Shift', 'Enter']),
                    _buildDualShortcutRow('Add Item', winKeys: ['Shift', 'M'], macKeys: ['Shift', 'M']),
                    _buildDualShortcutRow('Add Party / Customer', winKeys: ['Shift', 'Y'], macKeys: ['Shift', 'Y']),
                    _buildDualShortcutRow('Cancel / Close Modal', winKeys: ['Escape'], macKeys: ['Escape']),
                    _buildDualShortcutRow('Go to next field', winKeys: ['Tab'], macKeys: ['Tab']),
                    _buildDualShortcutRow('Go to previous field', winKeys: ['Shift', 'Tab'], macKeys: ['Shift', 'Tab']),

                    const SizedBox(height: 20),

                    // ── ERP Navigation ──
                    _buildSectionHeader('ERP Module Navigation (Windows & Mac)'),
                    _buildDualShortcutRow('Dashboard', winKeys: ['Alt', 'D'], macKeys: ['⌥ Option', 'D']),
                    _buildDualShortcutRow('Sales Invoices & Orders', winKeys: ['Alt', 'S'], macKeys: ['⌥ Option', 'S']),
                    _buildDualShortcutRow('Purchase Invoices', winKeys: ['Alt', 'P'], macKeys: ['⌥ Option', 'P']),
                    _buildDualShortcutRow('Quotations', winKeys: ['Alt', 'Q'], macKeys: ['⌥ Option', 'Q']),
                    _buildDualShortcutRow('Production Planning', winKeys: ['Alt', 'B'], macKeys: ['⌥ Option', 'B']),
                    _buildDualShortcutRow('Item Requirements Master', winKeys: ['Alt', 'M'], macKeys: ['⌥ Option', 'M']),
                    _buildDualShortcutRow('Raw Material Check', winKeys: ['Alt', 'R'], macKeys: ['⌥ Option', 'R']),
                    _buildDualShortcutRow('Tool Master Inventory', winKeys: ['Alt', 'T'], macKeys: ['⌥ Option', 'T']),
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

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 4),
      child: TextWidget(
        text: title,
        fontsize: bodyMedium,
        fontWeight: bold,
        color: priText,
      ),
    );
  }

  Widget _buildDualShortcutRow(
    String actionLabel, {
    required List<String> winKeys,
    required List<String> macKeys,
  }) {
    final bool isSame = winKeys.join('+') == macKeys.join('+');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: TextWidget(
              text: actionLabel,
              fontsize: bodyMedium,
              fontWeight: normal,
              color: priText,
            ),
          ),
          if (isSame) ...[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: winKeys.map((key) => _buildKeyPill(key)).toList(),
            ),
          ] else ...[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: BoxDecoration(
                    color: pri.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: TextWidget(
                    text: 'Win',
                    fontsize: 10,
                    fontWeight: bold,
                    color: pri,
                  ),
                ),
                const SizedBox(width: 4),
                ...winKeys.map((key) => _buildKeyPill(key)),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6B7280).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: TextWidget(
                    text: 'Mac',
                    fontsize: 10,
                    fontWeight: bold,
                    color: const Color(0xFF374151),
                  ),
                ),
                const SizedBox(width: 4),
                ...macKeys.map((key) => _buildKeyPill(key)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static Widget _buildKeyPill(String keyLabel) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: lightBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: dividerColor),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.05),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: TextWidget(
        text: keyLabel,
        fontsize: bodySmall,
        fontWeight: semiBold,
        color: priText,
      ),
    );
  }
}
