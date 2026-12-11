import 'package:flutter/material.dart';
import '../models.dart';
import '../services/api.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'results_screen.dart';

/// Daily / weekly / monthly performance reports (inside the Results tab).
class ReportsView extends StatefulWidget {
  final bool elite;
  const ReportsView({super.key, required this.elite});
  @override
  State<ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends State<ReportsView> {
  String _period = 'daily';
  final Map<String, ReportsData> _cache = {};
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool force = false}) async {
    if (!force && _cache.containsKey(_period)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final period = _period;
    try {
      final d = await Api.instance.reports(period, eliteOnly: widget.elite);
      if (mounted) setState(() => _cache[period] = d);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _cache[_period];
    return RefreshIndicator(
      color: AppColors.green,
      onRefresh: () => _load(force: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (data != null) ...[
            _SummaryStrip(summary: data.summary),
            const SizedBox(height: 16),
          ],
          PeriodChips(
            items: const [('daily', 'Daily'), ('weekly', 'Weekly'), ('monthly', 'Monthly')],
            value: _period,
            onChanged: (v) {
              setState(() => _period = v);
              _load();
            },
          ),
          const SizedBox(height: 14),
          if (data == null && _loading)
            const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
          if (data == null && !_loading && _error != null) ErrorRetry(message: _error!, onRetry: () => _load(force: true)),
          if (data != null) ...[
            for (final r in data.items)
              Padding(padding: const EdgeInsets.only(bottom: 10), child: _ReportRowCard(row: r, period: _period, elite: widget.elite)),
            const SizedBox(height: 6),
            Text(
              'Periods use ${data.timezone} time. Daily reports cover trading days (Mon–Fri). '
              'Results count signals closed in the period; "new" counts signals published.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.faint, fontSize: 11, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  final ReportSummary summary;
  const _SummaryStrip({required this.summary});

  @override
  Widget build(BuildContext context) {
    Widget tile(String label, Agg a) => Expanded(
          child: Panel(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(fmtPips(a.pips),
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        fontFeatures: tabular,
                        color: a.pips >= 0 ? AppColors.green : AppColors.red)),
              ),
              const SizedBox(height: 2),
              Text('${a.wins}W · ${a.losses}L', style: const TextStyle(color: AppColors.faint, fontSize: 12)),
            ]),
          ),
        );
    return Column(children: [
      Row(children: [
        tile('Today', summary.today),
        const SizedBox(width: 8),
        tile('This week', summary.week),
        const SizedBox(width: 8),
        tile('This month', summary.month),
      ]),
      const SizedBox(height: 10),
      Panel(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          const Icon(Icons.verified_rounded, color: AppColors.gold, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'All time: ${summary.allClosed} signals · ${summary.allWinRate.toStringAsFixed(0)}% win rate'
              '${summary.since != null ? ' · since ${_date(summary.since!)}' : ''}',
              style: const TextStyle(fontSize: 12.5, color: AppColors.text),
            ),
          ),
          Text(fmtPips(summary.allPips),
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontFeatures: tabular,
                  color: summary.allPips >= 0 ? AppColors.green : AppColors.red)),
        ]),
      ),
    ]);
  }
}

String _date(DateTime t) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${t.day} ${m[t.month - 1]} ${t.year}';
}

class _ReportRowCard extends StatelessWidget {
  final ReportRow row;
  final String period;
  final bool elite;
  const _ReportRowCard({required this.row, required this.period, required this.elite});

  @override
  Widget build(BuildContext context) {
    final color = row.pips > 0 ? AppColors.green : (row.pips < 0 ? AppColors.red : AppColors.faint);
    final total = row.wins + row.losses;
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      onTap: row.closed == 0
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ReportPeriodScreen(row: row, period: period, elite: elite))),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(row.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
              const SizedBox(height: 3),
              Text(
                row.closed == 0
                    ? (row.opened == 0 ? 'No signals' : '${row.opened} new · none closed yet')
                    : '${row.wins} won · ${row.losses} lost · ${row.opened} new',
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(row.closed == 0 ? '—' : fmtPips(row.pips),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, fontFeatures: tabular, color: color)),
            if (row.closed > 0 && row.winRate != null)
              Text('${row.winRate!.toStringAsFixed(0)}% win', style: const TextStyle(color: AppColors.faint, fontSize: 11)),
          ]),
          if (row.closed > 0) ...[
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: AppColors.faint, size: 20),
          ],
        ]),
        if (total > 0) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Row(children: [
              if (row.wins > 0) Expanded(flex: row.wins, child: Container(height: 5, color: AppColors.green)),
              if (row.losses > 0) Expanded(flex: row.losses, child: Container(height: 5, color: AppColors.red)),
            ]),
          ),
        ],
      ]),
    );
  }
}

/// Every signal closed in one report period.
class ReportPeriodScreen extends StatefulWidget {
  final ReportRow row;
  final String period;
  final bool elite;
  const ReportPeriodScreen({super.key, required this.row, required this.period, required this.elite});
  @override
  State<ReportPeriodScreen> createState() => _ReportPeriodScreenState();
}

class _ReportPeriodScreenState extends State<ReportPeriodScreen> {
  final List<Signal> _items = [];
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _more();
  }

  Future<void> _more() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    try {
      final page = await Api.instance.signals(
        scope: 'history',
        eliteOnly: widget.elite,
        limit: 30,
        beforeId: _items.isEmpty ? null : _items.last.id,
        from: widget.row.start,
        to: widget.row.end,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(page);
        _hasMore = page.length == 30;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.row;
    final title = {'daily': 'Daily report', 'weekly': 'Weekly report', 'monthly': 'Monthly report'}[widget.period]!;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _more();
          return false;
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            Text(r.label, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            Panel(
              borderColor: AppColors.green.withValues(alpha: 0.28),
              gradient: const LinearGradient(colors: [Color(0xFF0F2019), Color(0xFF12151E)]),
              child: Row(children: [
                for (final (label, value, color) in [
                  ('Pips', fmtPips(r.pips), r.pips >= 0 ? AppColors.green : AppColors.red),
                  ('Win rate', r.winRate == null ? '–' : '${r.winRate!.toStringAsFixed(0)}%', AppColors.gold),
                  ('Won / lost', '${r.wins}/${r.losses}', AppColors.text),
                  ('New', '${r.opened}', AppColors.text),
                ])
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(value,
                            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, fontFeatures: tabular, color: color)),
                      ),
                      const SizedBox(height: 2),
                      Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
                    ]),
                  ),
              ]),
            ),
            if (r.bestPair != null) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _Note(Icons.trending_up_rounded, AppColors.green, 'Best: ${r.bestPair} ${fmtPips(r.bestPips ?? 0)}')),
                const SizedBox(width: 8),
                Expanded(child: _Note(Icons.trending_down_rounded, AppColors.red, 'Worst: ${r.worstPair} ${fmtPips(r.worstPips ?? 0)}')),
              ]),
            ],
            const SectionTitle('Closed signals'),
            if (_error != null && _items.isEmpty) _Note(Icons.error_outline, AppColors.red, _error!),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Column(children: [
                for (final s in _items) ResultRow(s: s),
                if (_loading)
                  const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
                if (!_loading && _items.isEmpty && _error == null)
                  const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No closed signals', style: TextStyle(color: AppColors.muted))),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _Note(this.icon, this.color, this.text);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 12.5, fontWeight: FontWeight.w600))),
        ]),
      );
}
