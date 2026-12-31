import 'package:flutter/material.dart';
import 'report_theme.dart';

class ReportKpiItem {
  final String label;
  final String value;
  final IconData icon;
  final Color? color;

  const ReportKpiItem({
    required this.label,
    required this.value,
    required this.icon,
    this.color,
  });
}

class ReportRowData {
  final String title;
  final String? subtitle;
  final String amountText;
  final Color? amountColor;
  final String? badgeText;

  const ReportRowData({
    required this.title,
    this.subtitle,
    required this.amountText,
    this.amountColor,
    this.badgeText,
  });
}

class ReportSummaryHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<ReportKpiItem> kpis;
  final VoidCallback? onShareWhatsApp;
  final VoidCallback? onPrintPdf;

  const ReportSummaryHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.kpis,
    this.onShareWhatsApp,
    this.onPrintPdf,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [SaqyakTheme.primaryDark, SaqyakTheme.primary],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.86),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (onPrintPdf != null)
                IconButton(
                  tooltip: 'طباعة',
                  onPressed: onPrintPdf,
                  icon: const Icon(Icons.print_outlined, color: Colors.white),
                ),
              if (onShareWhatsApp != null)
                IconButton(
                  tooltip: 'واتساب',
                  onPressed: onShareWhatsApp,
                  icon: const Icon(Icons.chat_outlined, color: Colors.white),
                ),
            ],
          ),
          if (kpis.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in kpis)
                  Container(
                    constraints: const BoxConstraints(minWidth: 135),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(k.icon, size: 18, color: k.color ?? Colors.white),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                k.label,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.84),
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                k.value,
                                style: TextStyle(
                                  color: k.color ?? Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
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
          ],
        ],
      ),
    );
  }
}

class ReportSectionCard extends StatelessWidget {
  final String sectionTitle;
  final List<ReportRowData> rows;
  final String emptyText;

  const ReportSectionCard({
    super.key,
    required this.sectionTitle,
    required this.rows,
    this.emptyText = 'لا توجد بيانات',
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              sectionTitle,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: SaqyakTheme.textPrimary,
              ),
            ),
            const Divider(height: 16, color: SaqyakTheme.borderColor),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: Text(
                    emptyText,
                    style: const TextStyle(color: SaqyakTheme.textMuted),
                  ),
                ),
              )
            else
              for (var i = 0; i < rows.length; i++) ...[
                _RowTile(data: rows[i]),
                if (i < rows.length - 1)
                  const Divider(height: 12, color: SaqyakTheme.borderColor),
              ],
          ],
        ),
      ),
    );
  }
}

class _RowTile extends StatelessWidget {
  final ReportRowData data;
  const _RowTile({required this.data});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: SaqyakTheme.textPrimary,
                ),
              ),
              if (data.subtitle != null && data.subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  data.subtitle!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: SaqyakTheme.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              data.amountText,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: data.amountColor ?? SaqyakTheme.primaryDark,
              ),
            ),
            if (data.badgeText != null && data.badgeText!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFFE1F5FE),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  data.badgeText!,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: SaqyakTheme.primaryDark,
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
