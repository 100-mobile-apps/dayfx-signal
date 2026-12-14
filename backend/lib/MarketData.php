<?php
declare(strict_types=1);

/**
 * Closed M15 candles for every market DayFX watches.
 *  - Forex and gold: Twelve Data (free tier, 8 requests/minute, 800/day).
 *  - Silver, oil, Nasdaq 100, natural gas, palladium: Yahoo Finance futures (free, no key).
 *    These are futures prices, so they can differ slightly from a broker's CFD/spot quote.
 *  - BTC/XAU: calculated from Yahoo's BTC-USD and gold futures, candle by candle.
 */
final class MarketData
{
    /** DayFX symbol => Yahoo Finance symbol. */
    public const YAHOO = [
        'XAG/USD' => 'SI=F',  // silver
        'USOIL'   => 'CL=F',  // WTI crude oil
        'UKOIL'   => 'BZ=F',  // Brent crude oil
        'USTEC'   => 'NQ=F',  // Nasdaq 100 (E-mini futures)
        'XNG/USD' => 'NG=F',  // natural gas
        'XPD/USD' => 'PA=F',  // palladium
    ];

    public static function usesTwelveData(string $pair): bool
    {
        return !isset(self::YAHOO[$pair]) && $pair !== 'BTC/XAU';
    }

    /** Returns CLOSED M15 candles, oldest-first, or null on failure. */
    public static function m15(string $pair, int $bars = 1000): ?array
    {
        if ($pair === 'BTC/XAU') return self::ratio('BTC-USD', 'GC=F', $bars);
        if (isset(self::YAHOO[$pair])) return self::yahoo(self::YAHOO[$pair], $bars, $pair);

        $url = 'https://api.twelvedata.com/time_series?' . http_build_query([
            'symbol' => $pair,
            'interval' => '15min',
            'outputsize' => $bars,
            'timezone' => 'UTC',
            'order' => 'ASC',
            'apikey' => cfg('twelvedata_key'),
        ]);
        $data = http_get_json($url, 30);
        if (!$data || ($data['status'] ?? '') !== 'ok' || empty($data['values'])) {
            log_engine('error', "MarketData $pair: " . substr(json_encode($data), 0, 300));
            return null;
        }
        $out = [];
        foreach ($data['values'] as $v) {
            $out[] = [
                't' => strtotime($v['datetime'] . ' UTC'),
                'o' => (float)$v['open'],
                'h' => (float)$v['high'],
                'l' => (float)$v['low'],
                'c' => (float)$v['close'],
            ];
        }
        return self::closedOnly($out);
    }

    /** Yahoo Finance chart API, 15-minute candles (up to 60 days available). */
    private static function yahoo(string $symbol, int $bars, ?string $label = null): ?array
    {
        $url = 'https://query1.finance.yahoo.com/v8/finance/chart/' . rawurlencode($symbol) . '?interval=15m&range=30d';
        $ch = curl_init($url);
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_TIMEOUT => 30,
            CURLOPT_USERAGENT => 'Mozilla/5.0 (compatible; DayFXSignals/1.0)',
        ]);
        $body = curl_exec($ch);
        curl_close($ch);
        $data = $body ? json_decode((string)$body, true) : null;
        $r = $data['chart']['result'][0] ?? null;
        if (!$r || empty($r['timestamp'])) {
            log_engine('error', 'MarketData ' . ($label ?? $symbol) . ' (Yahoo ' . $symbol . '): ' . substr((string)$body, 0, 200));
            return null;
        }
        $q = $r['indicators']['quote'][0];
        $out = [];
        foreach ($r['timestamp'] as $i => $t) {
            $o = $q['open'][$i] ?? null; $h = $q['high'][$i] ?? null; $l = $q['low'][$i] ?? null; $c = $q['close'][$i] ?? null;
            if ($o === null || $h === null || $l === null || $c === null) continue; // gaps in thin hours
            $out[] = ['t' => (int)$t, 'o' => (float)$o, 'h' => (float)$h, 'l' => (float)$l, 'c' => (float)$c];
        }
        $out = self::closedOnly($out);
        return array_slice($out, -$bars);
    }

    /** Synthetic cross (e.g. BTC priced in gold): numerator / denominator on matching candle times. */
    private static function ratio(string $num, string $den, int $bars): ?array
    {
        $a = self::yahoo($num, 5000, 'BTC/XAU');
        $b = self::yahoo($den, 5000, 'BTC/XAU');
        if (!$a || !$b) return null;
        $byT = [];
        foreach ($b as $c) $byT[$c['t']] = $c;
        $out = [];
        foreach ($a as $c) {
            $d = $byT[$c['t']] ?? null;
            if (!$d || $d['c'] <= 0 || $d['h'] <= 0 || $d['l'] <= 0) continue;
            // High of the ratio is at most num-high / den-low; low at least num-low / den-high.
            $o = $c['o'] / $d['o']; $cl = $c['c'] / $d['c'];
            $out[] = [
                't' => $c['t'], 'o' => $o, 'c' => $cl,
                'h' => max($o, $cl, min($c['h'] / $d['l'], max($o, $cl) * 1.02)),
                'l' => min($o, $cl, max($c['l'] / $d['h'], min($o, $cl) * 0.98)),
            ];
        }
        return array_slice($out, -$bars);
    }

    /** Drop the candle that is still forming — never trade an open candle — and sort oldest-first. */
    private static function closedOnly(array $out): array
    {
        $now = time();
        $out = array_values(array_filter($out, fn($c) => $c['t'] % 900 === 0 && $c['t'] + 900 <= $now)); // on the 15-min grid and closed
        usort($out, fn($a, $b) => $a['t'] <=> $b['t']);
        return $out;
    }
}
