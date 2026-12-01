double _d(dynamic v) => v == null ? 0 : (v as num).toDouble();

class AppUser {
  final int id;
  final String name;
  final String email;
  final bool emailAlerts;
  final bool pushAlerts;
  final bool eliteOnly;
  final bool isPremium;
  final String? refCode;

  AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.emailAlerts,
    required this.pushAlerts,
    required this.eliteOnly,
    this.isPremium = false,
    this.refCode,
  });

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as int,
        name: j['name'] as String,
        email: j['email'] as String,
        emailAlerts: j['email_alerts'] == true,
        pushAlerts: j['push_alerts'] == true,
        eliteOnly: j['elite_only'] == true,
        isPremium: j['is_premium'] == true,
        refCode: j['ref_code'] as String?,
      );
}

class Signal {
  final int id;
  final String pair;
  final String direction;
  final String strategy;
  final String strategyName;
  final String tier;
  final int score;
  final double entry, sl, tp1, tp2;
  final List<String> reasons;
  final String status;
  final double? resultPips;
  final double maxFavorablePips;
  final DateTime createdAt;
  final DateTime closesAt;
  final DateTime? closedAt;
  /// Premium is on and this live signal's levels are hidden for this user (levels are 0).
  final bool locked;

  Signal({
    required this.id,
    required this.pair,
    required this.direction,
    required this.strategy,
    required this.strategyName,
    required this.tier,
    required this.score,
    required this.entry,
    required this.sl,
    required this.tp1,
    required this.tp2,
    required this.reasons,
    required this.status,
    required this.resultPips,
    required this.maxFavorablePips,
    required this.createdAt,
    required this.closesAt,
    required this.closedAt,
    this.locked = false,
  });

  bool get isBuy => direction == 'BUY';
  bool get isOpen => status == 'ACTIVE' || status == 'TP1';
  bool get isElite => tier == 'ELITE';

  double get pipSize => pair.startsWith('XAU') ? 0.1 : (pair.contains('JPY') ? 0.01 : 0.0001);
  int get decimals => pair.startsWith('XAU') ? 2 : (pair.contains('JPY') ? 3 : 5);
  double get riskPips => (entry - sl).abs() / pipSize;
  String fmt(double v) => v.toStringAsFixed(decimals);

  factory Signal.fromJson(Map<String, dynamic> j) => Signal(
        id: j['id'] as int,
        pair: j['pair'] as String,
        direction: j['direction'] as String,
        strategy: j['strategy'] as String,
        strategyName: (j['strategy_name'] ?? j['strategy']) as String,
        tier: j['tier'] as String,
        score: j['score'] as int,
        entry: _d(j['entry']),
        sl: _d(j['sl']),
        tp1: _d(j['tp1']),
        tp2: _d(j['tp2']),
        reasons: (j['reasons'] as List? ?? []).map((e) => e.toString()).toList(),
        status: j['status'] as String,
        resultPips: j['result_pips'] == null ? null : _d(j['result_pips']),
        maxFavorablePips: _d(j['max_favorable_pips']),
        createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
        closesAt: DateTime.parse(j['closes_at'] as String).toLocal(),
        closedAt: j['closed_at'] == null ? null : DateTime.parse(j['closed_at'] as String).toLocal(),
        locked: j['locked'] == true,
      );
}

class NewsEvent {
  final String title, currency, impact;
  final DateTime time;
  final String? forecast, previous;

  NewsEvent({
    required this.title,
    required this.currency,
    required this.impact,
    required this.time,
    this.forecast,
    this.previous,
  });

  factory NewsEvent.fromJson(Map<String, dynamic> j) => NewsEvent(
        title: j['title'] as String,
        currency: j['currency'] as String,
        impact: j['impact'] as String,
        time: DateTime.parse(j['time'] as String).toLocal(),
        forecast: (j['forecast'] as String?)?.isEmpty == true ? null : j['forecast'] as String?,
        previous: (j['previous'] as String?)?.isEmpty == true ? null : j['previous'] as String?,
      );
}

class Agg {
  final String key;
  final String? name;
  final int wins, losses, breakeven, total;
  final double? winRate;
  final double pips;

  Agg({
    required this.key,
    this.name,
    required this.wins,
    required this.losses,
    required this.breakeven,
    required this.total,
    required this.winRate,
    required this.pips,
  });

  factory Agg.fromJson(Map<String, dynamic> j, [String keyField = 'key']) => Agg(
        key: (j[keyField] ?? '').toString(),
        name: j['name'] as String?,
        wins: j['wins'] as int,
        losses: j['losses'] as int,
        breakeven: j['breakeven'] as int,
        total: j['total'] as int,
        winRate: j['win_rate'] == null ? null : _d(j['win_rate']),
        pips: _d(j['pips']),
      );
}

class EquityPoint {
  final DateTime time;
  final double pips;
  EquityPoint(this.time, this.pips);
}

class Stats {
  final Agg summary;
  final List<Agg> byStrategy;
  final List<Agg> byTier;
  final List<Agg> daily;
  final DateTime? engineHeartbeat;

  /// Markets ranked best first (key = pair). Empty on older servers.
  final List<Agg> byPair;
  final double avgWin, avgLoss;
  final double? profitFactor;
  final String? bestPair;
  final int running;
  final List<EquityPoint> equity;

  /// Totals per close month (key = YYYY-MM).
  final List<Agg> monthly;

  Stats({
    required this.summary,
    required this.byStrategy,
    required this.byTier,
    required this.daily,
    required this.engineHeartbeat,
    this.byPair = const [],
    this.avgWin = 0,
    this.avgLoss = 0,
    this.profitFactor,
    this.bestPair,
    this.running = 0,
    this.equity = const [],
    this.monthly = const [],
  });

  factory Stats.fromJson(Map<String, dynamic> j) => Stats(
        summary: Agg.fromJson({'key': 'all', ...j['summary'] as Map<String, dynamic>}),
        byStrategy: (j['by_strategy'] as List).map((e) => Agg.fromJson(e as Map<String, dynamic>)).toList(),
        byTier: (j['by_tier'] as List).map((e) => Agg.fromJson(e as Map<String, dynamic>)).toList(),
        daily: (j['daily'] as List).map((e) => Agg.fromJson(e as Map<String, dynamic>, 'date')).toList(),
        engineHeartbeat: j['engine_heartbeat'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch((j['engine_heartbeat'] as int) * 1000),
        byPair: (j['by_pair'] as List? ?? []).map((e) => Agg.fromJson(e as Map<String, dynamic>)).toList(),
        avgWin: _d(j['avg_win']),
        avgLoss: _d(j['avg_loss']),
        profitFactor: j['profit_factor'] == null ? null : _d(j['profit_factor']),
        bestPair: j['best_pair'] as String?,
        running: (j['running'] as int?) ?? 0,
        equity: (j['equity'] as List? ?? [])
            .map((e) => EquityPoint(DateTime.parse('${e['t']}Z'.replaceFirst(' ', 'T')).toLocal(), _d(e['v'])))
            .toList(),
        monthly: (j['monthly'] as List? ?? []).map((e) => Agg.fromJson(e as Map<String, dynamic>, 'month')).toList(),
      );
}

/// One day / week / month in the Reports view.
class ReportRow {
  final String label;
  final DateTime start, end;
  final int opened, closed, wins, losses;
  final double pips;
  final double? winRate;
  final String? bestPair, worstPair;
  final double? bestPips, worstPips;

  ReportRow({
    required this.label,
    required this.start,
    required this.end,
    required this.opened,
    required this.closed,
    required this.wins,
    required this.losses,
    required this.pips,
    required this.winRate,
    this.bestPair,
    this.worstPair,
    this.bestPips,
    this.worstPips,
  });

  factory ReportRow.fromJson(Map<String, dynamic> j) => ReportRow(
        label: j['label'] as String,
        start: DateTime.parse(j['start'] as String),
        end: DateTime.parse(j['end'] as String),
        opened: j['opened'] as int,
        closed: j['closed'] as int,
        wins: j['wins'] as int,
        losses: j['losses'] as int,
        pips: _d(j['pips']),
        winRate: j['win_rate'] == null ? null : _d(j['win_rate']),
        bestPair: j['best_pair'] as String?,
        worstPair: j['worst_pair'] as String?,
        bestPips: j['best_pips'] == null ? null : _d(j['best_pips']),
        worstPips: j['worst_pips'] == null ? null : _d(j['worst_pips']),
      );
}

class ReportSummary {
  final Agg today, week, month;
  final int allClosed;
  final double allWinRate, allPips;
  final DateTime? since;

  ReportSummary({
    required this.today,
    required this.week,
    required this.month,
    required this.allClosed,
    required this.allWinRate,
    required this.allPips,
    this.since,
  });

  factory ReportSummary.fromJson(Map<String, dynamic> j) => ReportSummary(
        today: Agg.fromJson({'key': 'today', ...j['today'] as Map<String, dynamic>}),
        week: Agg.fromJson({'key': 'week', ...j['week'] as Map<String, dynamic>}),
        month: Agg.fromJson({'key': 'month', ...j['month'] as Map<String, dynamic>}),
        allClosed: j['all_closed'] as int,
        allWinRate: _d(j['all_win_rate']),
        allPips: _d(j['all_pips']),
        since: j['since'] == null ? null : DateTime.parse(j['since'] as String).toLocal(),
      );
}

class ReportsData {
  final List<ReportRow> items;
  final ReportSummary summary;
  final String timezone;
  ReportsData(this.items, this.summary, this.timezone);

  factory ReportsData.fromJson(Map<String, dynamic> j) => ReportsData(
        (j['items'] as List).map((e) => ReportRow.fromJson(e as Map<String, dynamic>)).toList(),
        ReportSummary.fromJson(j['summary'] as Map<String, dynamic>),
        (j['timezone'] ?? 'UTC') as String,
      );
}

class PriceTick {
  final String pair;
  final double price;
  final double changePct;

  PriceTick(this.pair, this.price, this.changePct);
}
