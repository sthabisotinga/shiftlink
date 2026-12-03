import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/officer_repository.dart';
import 'payslip_viewer_screen.dart';
import '../../state/app_controller.dart';
import '../../theme/brand.dart';
import '../../widgets/common.dart';

/// The officer's payslips, month by month, as published from CADRE Payroll. Tap one to open it.
class PayslipsScreen extends StatefulWidget {
  const PayslipsScreen({super.key});

  @override
  State<PayslipsScreen> createState() => _PayslipsScreenState();
}

class _PayslipsScreenState extends State<PayslipsScreen> {
  late Future<List<Payslip>> _load = AppScope.read(context).repository.payslips();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final month = DateFormat('MMMM yyyy', 'en_ZA');
    final range = DateFormat('d MMM', 'en_ZA');
    final money = NumberFormat.currency(locale: 'en_ZA', symbol: 'R ');
    return Scaffold(
      appBar: AppBar(title: const Text('My payslips')),
      body: RefreshIndicator(
        onRefresh: () async {
          final next = AppScope.read(context).repository.payslips();
          setState(() {
            _load = next;
          });
          try {
            await next;
          } catch (_) {
            // Shown as "No payslips yet" by the list below.
          }
        },
        child: FutureBuilder<List<Payslip>>(
          future: _load,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            final list = snap.hasError ? const <Payslip>[] : (snap.data ?? const []);
            if (list.isEmpty) {
              return const CustomScrollView(physics: AlwaysScrollableScrollPhysics(), slivers: [
                SliverToBoxAdapter(child: SizedBox(height: 16)),
                PagePad(child: EmptyState(icon: Icons.receipt_long_outlined, title: 'No payslips yet', message: 'Your payslips appear here once payroll sends them.')),
              ]);
            }
            return CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
              PagePad(
                child: SLCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(children: [
                    for (final p in list)
                      ListTile(
                        leading: const Icon(Icons.picture_as_pdf_outlined, color: Brand.navy),
                        title: Text(month.format(p.to), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                        subtitle: Text('${range.format(p.from)} – ${range.format(p.to)}', style: t.bodySmall),
                        trailing: Text(p.net == null ? 'Open' : money.format(p.net), style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PayslipViewerScreen(payslip: p, title: month.format(p.to)))),
                      ),
                  ]),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}
