<?php
/**
 * Run every 15 minutes, 1 minute after the candle closes.
 * cPanel > Cron Jobs:   1,16,31,46 * * * *   /usr/local/bin/php /home/USER/dayfx/cron.php >/dev/null 2>&1
 */
declare(strict_types=1);
require __DIR__ . '/lib/bootstrap.php';
require __DIR__ . '/lib/MarketData.php';
require __DIR__ . '/lib/Engine.php';
require __DIR__ . '/lib/Tracker.php';
require_once __DIR__ . '/lib/Notifier.php';

if (PHP_SAPI !== 'cli' && !hash_equals((string)cfg('cron_secret'), (string)($_GET['key'] ?? ''))) {
    http_response_code(403);
    exit('forbidden');
}
set_time_limit(240);

// Markets are open Sun 21:00 -> Fri 21:00 UTC. Run until Fri 23:00 so open trades get settled.
$dow = (int)gmdate('N'); $h = (int)gmdate('G'); $min = (int)gmdate('i');
$weekend = ($dow === 6) || ($dow === 7 && $h < 21) || ($dow === 5 && $h >= 23);
if ($weekend) exit("idle\n");
// Overnight (21:00-06:00 UTC) check every 30 min instead of 15 to stay inside Twelve Data's 800 requests/day.
$overnight = $h >= 21 || $h < 6;
$skipTwelveData = $overnight && in_array(intdiv($min, 15), [1, 3], true);

$lock = fopen(sys_get_temp_dir() . '/dayfx_cron.lock', 'c');
if (!flock($lock, LOCK_EX | LOCK_NB)) exit("already running\n");

News::refresh();
$prices = kv_get('last_prices', []);
$expiryHours = (int)(cfg('signal_expiry_hours') ?? 72);

$pairsCfg = cfg('pairs');
$tdCalls = 0;
// Also settle open trades on markets that were removed from the list (tracking only, no new signals).
// BTC/ETH swing trades are tracked by cron_crypto.php (Binance data, 24/7), never here.
$orphans = db()->query("SELECT DISTINCT pair FROM signals WHERE status IN ('ACTIVE','TP1') AND pair NOT IN ('BTC/USD','ETH/USD')")->fetchAll(PDO::FETCH_COLUMN);
foreach (array_values(array_unique(array_merge($pairsCfg, $orphans))) as $pair) {
    $trackOnly = !in_array($pair, $pairsCfg, true);
    if (MarketData::usesTwelveData($pair)) {
        if ($skipTwelveData) continue;
        if ($tdCalls++ > 0) sleep(8); // Twelve Data free tier: 8 requests/minute
    }
    $m15 = MarketData::m15($pair);
    if (!$m15 || count($m15) < 100) continue;

    $last = end($m15);
    $prev = $m15[count($m15) - 97] ?? $m15[0]; // ~24h ago
    if (!$trackOnly) $prices[$pair] = [
        'price' => $last['c'],
        'change_pct' => round(($last['c'] - $prev['c']) / $prev['c'] * 100, 2),
        'time' => gmdate('c', $last['t'] + 900),
    ];

    // 1) settle open trades
    foreach (Tracker::update($pair, $m15) as $changed) {
        Notifier::statusChange($changed);
    }

    if ($trackOnly || !can_publish(time(), $pair)) continue;
    // No new entries overnight (21:00-06:00 UTC): since 30 Nov 2026 they hit the stop 83-86% of the time.
    // Open trades above are still tracked and settled.
    if ($overnight) continue;

    // 2) look for a new setup — one open trade per pair, 60-min cooldown, max 3 per pair per day
    $open = db()->prepare("SELECT COUNT(*) FROM signals WHERE pair = ? AND status IN ('ACTIVE','TP1')");
    $open->execute([$pair]);
    if ((int)$open->fetchColumn() > 0) continue;
    $recent = db()->prepare("SELECT COUNT(*) FROM signals WHERE pair = ? AND created_at > ?");
    $recent->execute([$pair, gmdate('Y-m-d H:i:s', time() - 3600)]);
    if ((int)$recent->fetchColumn() > 0) continue;
    $today = db()->prepare("SELECT COUNT(*) FROM signals WHERE pair = ? AND created_at >= ?");
    $today->execute([$pair, gmdate('Y-m-d 00:00:00')]);
    if ((int)$today->fetchColumn() >= 3) continue;

    $sig = (new Engine($pair, $m15))->run();
    if (!$sig) continue;
    // Trend pullbacks scored 70-79 lost 60% of the time (3 weeks to 1 Dec 2026): require 80+ for them.
    if ($sig['strategy'] === 'trend_pullback' && $sig['score'] < (int)(cfg('trend_pullback_min_score') ?? 80)) {
        log_engine('info', "SKIP {$pair} trend_pullback score {$sig['score']} below the trend pullback minimum");
        continue;
    }

    $closes = gmdate('Y-m-d H:i:s', strtotime($sig['created_at'] . ' UTC') + $expiryHours * 3600); // like FX: up to 72h
    db()->prepare(
        'INSERT INTO signals (pair, direction, strategy, tier, score, entry, sl, tp1, tp2, reasons, created_at, closes_at)
         VALUES (?,?,?,?,?,?,?,?,?,?,?,?)'
    )->execute([
        $sig['pair'], $sig['direction'], $sig['strategy'], $sig['tier'], $sig['score'],
        $sig['entry'], $sig['sl'], $sig['tp1'], $sig['tp2'],
        json_encode($sig['reasons']), $sig['created_at'], $closes,
    ]);
    $sig['id'] = (int)db()->lastInsertId();
    log_engine('info', "NEW {$sig['direction']} {$pair} {$sig['strategy']} score {$sig['score']}");
    Notifier::newSignal($sig);
}

kv_set('last_prices', $prices);
kv_set('engine_heartbeat', time());
echo "ok\n";
