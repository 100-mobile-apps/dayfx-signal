import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../models.dart';
import '../services/api.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'reports_view.dart';
import 'signal_detail_screen.dart';

/// Track record: an Overview (rankings, growth, breakdowns) and daily/weekly/monthly Reports.
class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});
  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  int _view = 0;
  bool _elite = false;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text('Track record', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Text('Every signal, tracked automatically against live prices. Wins and losses.',
                style: TextStyle(color: AppColors.muted, fontSize: 13)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(children: [
              Expanded(child: _Toggle(labels: const ['Overview', 'Reports'], index: _view, onTap: (i) => setState(() => _view = i))),
              const SizedBox(width: 10),
              _EliteChip(on: _elite, onTap: () => setState(() => _elite = !_elite)),
            ]),
          ),
          Expanded(
            child: IndexedStack(index: _view, children: [
              _Overview(key: ValueKey('o$_elite'), elite: _elite),
              ReportsView(key: ValueKey('r$_elite'), elite: _elite),
            ]),
          ),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onTap;
  const _Toggle({required this.labels, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onTap(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: index == i ? AppColors.surface2 : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: index == i ? AppColors.border : Colors.transparent),
                  ),
                  child: Text(labels[i],
                      style: TextStyle(fontWeight: FontWeight.w700, color: index == i ? AppColors.text : AppColors.faint)),
                ),
              ),
            ),
        ]),
      );
}

class _EliteChip extends StatelessWidget {
  final bool on;
  final VoidCallback onTap;
  const _EliteChip({required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: on ? AppColors.gold.withValues(alpha: 0.16) : AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? AppColors.gold : AppColors.border),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.workspace_premium_rounded, size: 16, color: on ? AppColors.gold : AppColors.muted),
            const SizedBox(width: 6),
            Text('Elite', style: TextStyle(fontWeight: FontWeight.w700, color: on ? AppColors.gold : AppColors.muted)),
          ]),
        ),
      );
}

/// Period chips shared by Overview and Reports.
class PeriodChips extends StatelessWidget {
  final List<(String, String)> items;
  final String value;
  final ValueChanged<String> onChanged;
  const PeriodChips({super.key, required this.items, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (v, label) in items)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: GestureDetector(
                onTap: () => onChanged(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: value == v ? AppColors.green : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: value == v ? AppColors.green : AppColors.border),
                  ),
                  child: Text(label,
                      style: TextStyle(fontWeight: FontWeight.w700, color: value == v ? AppColors.bg : AppColors.muted)),
                ),
              ),
            ),
          ),
      ]);
}

/// A rounded card in the app's style.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? borderColor;
  final Gradient? gradient;
  final VoidCallback? onTap;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.borderColor, this.gradient, this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Ink(
            padding: padding,
            decoration: BoxDecoration(
              color: gradient == null ? AppColors.surface : null,
              gradient: gradient,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor ?? AppColors.border),
            ),
            child: child,
          ),
        ),
      );
}

String fmtPips(double p) => '${p >= 0 ? '+' : ''}${p.toStringAsFixed(1)}';

class _Overview extends StatefulWidget {
  final bool elite;
  const _Overview({super.key, required this.elite});
  @override
  State<_Overview> createState() => _OverviewState();
}

class _OverviewState extends State<_Overview> {
  String _period = 'month';
  Stats? _stats;
  List<Signal> _latest = const [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        Api.instance.stats(_period, eliteOnly: widget.elite),
        Api.instance.signals(scope: 'history', eliteOnly: widget.elite, limit: 8),
      ]);
      if (mounted) {
        setState(() {
          _stats = results[0] as Stats;
          _latest = results[1] as List<Signal>;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.green,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          PeriodChips(
            items: const [('today', 'Today'), ('week', 'Week'), ('month', 'Month'), ('all', 'All')],
            value: _period,
            onChanged: (v) {
              setState(() => _period = v);
              _load();
            },
          ),
          const SizedBox(height: 16),
          if (_loading && s == null)
            const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator())),
          if (_error != null && s == null) ErrorRetry(message: _error!, onRetry: _load),
          if (s != null && s.summary.total == 0)
            const EmptyState(
              icon: Icons.hourglass_empty_rounded,
              title: 'No closed signals in this period',
              message: 'Results appear here as soon as signals hit their target or stop.',
            ),
          if (s != null && s.summary.total > 0) ..._content(s),
          if (_latest.isNotEmpty) ...[
            const SectionTitle('Latest results'),
            Panel(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
              child: Column(children: [for (final x in _latest) ResultRow(s: x)]),
            ),
          ],
          const SectionTitle('How results are counted'),
          const Panel(
            child: Text(
              '• Win: TP1 reached (half closed at +1R, stop moved to entry). Reaching TP2 adds the second half at +2R.\n'
              '• Loss: stop loss hit before TP1. If a single candle touches both, it is counted as a loss.\n'
              '• End of day: trades still open at 21:00 UTC are closed at market.\n'
              '• Prices are mid-market without spread or commission. Signals are never edited or deleted. '
              'Past results do not guarantee future results.',
              style: TextStyle(color: AppColors.muted, height: 1.6, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _content(Stats s) => [
        _Hero(s: s),
        const SizedBox(height: 12),
        _StatGrid(s: s),
        if (s.equity.length > 1) ...[
          const SizedBox(height: 12),
          Panel(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Growth in pips', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 2),
              const Text('Cumulative result of every closed signal', style: TextStyle(color: AppColors.muted, fontSize: 12)),
              const SizedBox(height: 16),
              SizedBox(height: 170, child: _EquityChart(s.equity)),
            ]),
          ),
        ],
        if (s.monthly.length > 1) ...[
          const SizedBox(height: 12),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Monthly pips', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 14),
              _MonthlyBars(s.monthly),
            ]),
          ),
        ],
        if (s.byPair.isNotEmpty) ...[
          const SectionTitle('Market ranking'),
          Panel(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 2),
            child: Column(children: [
              for (var i = 0; i < s.byPair.length; i++) _RankRow(rank: i + 1, a: s.byPair[i]),
            ]),
          ),
        ],
        if (s.byStrategy.isNotEmpty) ...[
          const SectionTitle('By strategy'),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final x in [...s.byStrategy]..sort((a, b) => b.pips.compareTo(a.pips))) _AggRow(x.name ?? x.key, x)
            ]),
          ),
        ],
        if (s.byTier.isNotEmpty) ...[
          const SectionTitle('By tier'),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(children: [for (final x in s.byTier) _AggRow(tierLabel(x.key), x, color: tierColor(x.key))]),
          ),
        ],
        const SectionTitle('Daily pips · last 30 days'),
        Panel(
          padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
          child: SizedBox(height: 150, child: _DailyChart(s.daily)),
        ),
      ];
}

class _Hero extends StatelessWidget {
  final Stats s;
  const _Hero({required this.s});

  @override
  Widget build(BuildContext context) {
    final a = s.summary;
    return Panel(
      padding: const EdgeInsets.all(20),
      borderColor: AppColors.green.withValues(alpha: 0.28),
      gradient: const LinearGradient(
        colors: [Color(0xFF0F2019), Color(0xFF10141E)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      child: Row(children: [
        _WinRing(percent: a.winRate ?? 0, size: 112),
        const SizedBox(width: 20),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('TOTAL PIPS', style: TextStyle(color: AppColors.muted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(fmtPips(a.pips),
                  style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      fontFeatures: tabular,
                      color: a.pips >= 0 ? AppColors.green : AppColors.red)),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 14, runSpacing: 6, children: [
              _Dot(color: AppColors.green, text: '${a.wins} wins'),
              _Dot(color: AppColors.red, text: '${a.losses} losses'),
              if (a.breakeven > 0) _Dot(color: AppColors.muted, text: '${a.breakeven} BE'),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _Dot extends StatelessWidget {
  final Color color;
  final String text;
  const _Dot({required this.color, required this.text});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(text, style: const TextStyle(fontSize: 13, color: AppColors.text)),
      ]);
}

class _WinRing extends StatelessWidget {
  final double percent;
  final double size;
  const _WinRing({required this.percent, required this.size});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: percent.clamp(0, 100) / 100),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => CustomPaint(
            painter: _RingPainter(v),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${percent.toStringAsFixed(0)}%',
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, fontFeatures: tabular)),
                const Text('win rate', style: TextStyle(color: AppColors.muted, fontSize: 11)),
              ]),
            ),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  final double v;
  _RingPainter(this.v);
  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 10.0;
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    canvas.drawArc(r, 0, math.pi * 2, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = AppColors.red.withValues(alpha: 0.22));
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * v, false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..shader = const SweepGradient(colors: [AppColors.green, Color(0xFF86EFAC), AppColors.green]).createShader(rect));
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v;
}

class _StatGrid extends StatelessWidget {
  final Stats s;
  const _StatGrid({required this.s});

  @override
  Widget build(BuildContext context) {
    final tiles = [
      ('Signals', '${s.summary.total}', AppColors.text),
      ('Profit factor', s.profitFactor == null ? '∞' : s.profitFactor!.toStringAsFixed(2), AppColors.gold),
      ('Avg win', '+${s.avgWin.toStringAsFixed(1)}', AppColors.green),
      ('Avg loss', '-${s.avgLoss.toStringAsFixed(1)}', AppColors.red),
      ('Best market', s.bestPair ?? '—', AppColors.text),
      ('Running now', '${s.running}', AppColors.blue),
    ];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.25,
      children: [
        for (final t in tiles)
          Panel(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(t.$2, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, fontFeatures: tabular, color: t.$3)),
              ),
              const SizedBox(height: 4),
              Text(t.$1, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
            ]),
          ),
      ],
    );
  }
}

class _RankRow extends StatelessWidget {
  final int rank;
  final Agg a;
  const _RankRow({required this.rank, required this.a});

  @override
  Widget build(BuildContext context) {
    final medal = switch (rank) { 1 => AppColors.gold, 2 => const Color(0xFFC0C7D1), 3 => const Color(0xFFCD8B4E), _ => null };
    final wr = a.winRate ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: (medal ?? AppColors.surface2).withValues(alpha: medal == null ? 1 : 0.18),
            shape: BoxShape.circle,
            border: Border.all(color: medal ?? AppColors.border),
          ),
          child: Text('$rank', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: medal ?? AppColors.muted)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(a.key, style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              Text('${fmtPips(a.pips)}p',
                  style: TextStyle(
                      fontWeight: FontWeight.w700, fontFeatures: tabular, color: a.pips >= 0 ? AppColors.green : AppColors.red)),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: wr / 100,
                    minHeight: 5,
                    backgroundColor: AppColors.red.withValues(alpha: 0.25),
                    valueColor: const AlwaysStoppedAnimation(AppColors.green),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text('${wr.toStringAsFixed(0)}% · ${a.wins}W ${a.losses}L',
                  style: const TextStyle(color: AppColors.faint, fontSize: 11, fontFeatures: tabular)),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _AggRow extends StatelessWidget {
  final String title;
  final Agg a;
  final Color? color;
  const _AggRow(this.title, this.a, {this.color});
  @override
  Widget build(BuildContext context) {
    final wr = a.winRate ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(children: [
        Row(children: [
          Expanded(child: Text(title, style: TextStyle(fontWeight: FontWeight.w700, color: color))),
          Text(a.winRate == null ? '–' : '${wr.toStringAsFixed(0)}%',
              style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: tabular)),
          const SizedBox(width: 12),
          SizedBox(
            width: 70,
            child: Text('${fmtPips(a.pips)}p',
                textAlign: TextAlign.right,
                style: TextStyle(
                    color: a.pips >= 0 ? AppColors.green : AppColors.red, fontFeatures: tabular, fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: wr / 100,
            minHeight: 6,
            backgroundColor: AppColors.red.withValues(alpha: 0.25),
            valueColor: const AlwaysStoppedAnimation(AppColors.green),
          ),
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: Text('${a.wins}W · ${a.losses}L · ${a.breakeven} BE',
              style: const TextStyle(color: AppColors.faint, fontSize: 11)),
        ),
      ]),
    );
  }
}

class _EquityChart extends StatelessWidget {
  final List<EquityPoint> points;
  const _EquityChart(this.points);

  @override
  Widget build(BuildContext context) {
    final up = points.last.pips >= 0;
    final c = up ? AppColors.green : AppColors.red;
    final spots = [for (var i = 0; i < points.length; i++) FlSpot(i.toDouble(), points[i].pips)];
    return LineChart(LineChartData(
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.border, strokeWidth: 1),
      ),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 44,
            getTitlesWidget: (v, meta) => (v == meta.max || v == meta.min)
                ? const SizedBox.shrink()
                : Text(v.toStringAsFixed(0), style: const TextStyle(color: AppColors.faint, fontSize: 10)),
          ),
        ),
      ),
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          getTooltipColor: (_) => AppColors.surface2,
          getTooltipItems: (spots) => [
            for (final s in spots)
              LineTooltipItem(
                '${fmtPips(s.y)}p\n${_md(points[s.x.toInt()].time)}',
                const TextStyle(color: AppColors.text, fontSize: 12),
              ),
          ],
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: true,
          curveSmoothness: 0.2,
          color: c,
          barWidth: 2.5,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: true,
            gradient: LinearGradient(
              colors: [c.withValues(alpha: 0.28), c.withValues(alpha: 0)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),
      ],
    ));
  }
}

String _md(DateTime t) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${t.day} ${m[t.month - 1]}';
}

class _MonthlyBars extends StatelessWidget {
  final List<Agg> months;
  const _MonthlyBars(this.months);

  @override
  Widget build(BuildContext context) {
    const names = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final maxAbs = months.map((m) => m.pips.abs()).fold<double>(1, math.max);
    return Column(children: [
      for (final m in months)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            SizedBox(
              width: 64,
              child: Text(
                  '${names[int.parse(m.key.substring(5, 7)) - 1]} ${m.key.substring(2, 4)}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (_, c) => Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    height: 14,
                    width: math.max(4, c.maxWidth * m.pips.abs() / maxAbs),
                    decoration: BoxDecoration(
                      color: m.pips >= 0 ? AppColors.green : AppColors.red,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 72,
              child: Text('${fmtPips(m.pips)}p',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontFeatures: tabular,
                      fontSize: 12.5,
                      color: m.pips >= 0 ? AppColors.green : AppColors.red)),
            ),
          ]),
        ),
    ]);
  }
}

class _DailyChart extends StatelessWidget {
  final List<Agg> days;
  const _DailyChart(this.days);
  @override
  Widget build(BuildContext context) {
    if (days.every((d) => d.total == 0)) {
      return const Center(child: Text('No closed trades yet', style: TextStyle(color: AppColors.muted)));
    }
    return BarChart(BarChartData(
      alignment: BarChartAlignment.spaceBetween,
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      titlesData: const FlTitlesData(show: false),
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
          getTooltipColor: (_) => AppColors.surface2,
          getTooltipItem: (g, _, rod, __) => BarTooltipItem(
            '${days[g.x].key.substring(5)}\n${fmtPips(rod.toY)}p',
            const TextStyle(color: AppColors.text, fontSize: 12),
          ),
        ),
      ),
      barGroups: [
        for (var i = 0; i < days.length; i++)
          BarChartGroupData(x: i, barRods: [
            BarChartRodData(
              toY: days[i].pips,
              width: 6,
              color: days[i].pips >= 0 ? AppColors.green : AppColors.red,
              borderRadius: BorderRadius.circular(2),
            ),
          ]),
      ],
    ));
  }
}

/// Compact closed-signal row (pair, direction, result).
class ResultRow extends StatelessWidget {
  final Signal s;
  const ResultRow({super.key, required this.s});

  @override
  Widget build(BuildContext context) {
    final st = statusStyle(s.status, s.resultPips);
    final p = s.resultPips ?? 0;
    final buy = s.direction == 'BUY';
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SignalDetailScreen(signal: s))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
        child: Row(children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: (buy ? AppColors.green : AppColors.red).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(buy ? Icons.north_east_rounded : Icons.south_east_rounded,
                size: 18, color: buy ? AppColors.green : AppColors.red),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${s.pair} · ${s.direction}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('${s.strategyName} · ${s.closedAt != null ? timeAgo(s.closedAt!) : timeAgo(s.createdAt)}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.faint, fontSize: 12)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(s.locked ? '—' : '${fmtPips(p)}p',
                style: TextStyle(
                    fontWeight: FontWeight.w800, fontFeatures: tabular, color: p >= 0 ? AppColors.green : AppColors.red)),
            const SizedBox(height: 3),
            Pill(st.label, color: st.color),
          ]),
        ]),
      ),
    );
  }
}
