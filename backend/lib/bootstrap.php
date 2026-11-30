<?php
declare(strict_types=1);
date_default_timezone_set('UTC');

function cfg(?string $key = null)
{
    static $config = null;
    if ($config === null) {
        $path = dirname(__DIR__) . '/config.php';
        if (!is_file($path)) {
            throw new RuntimeException('config.php missing — copy config.sample.php to config.php');
        }
        $config = require $path;
    }
    return $key === null ? $config : ($config[$key] ?? null);
}

function db(): PDO
{
    static $pdo = null;
    if ($pdo === null) {
        $c = cfg('db');
        $pdo = new PDO(
            "mysql:host={$c['host']};dbname={$c['name']};charset=utf8mb4",
            $c['user'],
            $c['pass'],
            [
                PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
                PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
                PDO::ATTR_EMULATE_PREPARES => false,
            ]
        );
        $pdo->exec("SET time_zone = '+00:00'");
    }
    return $pdo;
}

function now_utc(): string
{
    return gmdate('Y-m-d H:i:s');
}

function log_engine(string $level, string $msg): void
{
    try {
        db()->prepare('INSERT INTO engine_log (level, message) VALUES (?, ?)')->execute([$level, $msg]);
    } catch (Throwable $e) {
        error_log("[dayfx] $level: $msg");
    }
}

function kv_get(string $k, $default = null)
{
    $st = db()->prepare('SELECT v FROM kv_store WHERE k = ?');
    $st->execute([$k]);
    $v = $st->fetchColumn();
    return $v === false ? $default : json_decode($v, true);
}

function kv_set(string $k, $v): void
{
    db()->prepare('INSERT INTO kv_store (k, v) VALUES (?, ?) ON DUPLICATE KEY UPDATE v = VALUES(v)')
        ->execute([$k, json_encode($v)]);
}

/** Pip size for a symbol like EUR/USD, USD/JPY, XAU/USD */
function pip_size(string $pair): float
{
    return match (true) {
        str_starts_with($pair, 'BTC/XAU') => 0.01,
        str_starts_with($pair, 'BTC') => 1.0,   // same pip sizes as Forex Signals Live
        str_starts_with($pair, 'ETH') => 0.1,
        str_starts_with($pair, 'XAU') => 0.1,
        str_starts_with($pair, 'XAG') => 0.01,
        str_starts_with($pair, 'XPD') => 0.1,
        $pair === 'USOIL' || $pair === 'UKOIL' => 0.01,
        str_starts_with($pair, 'XNG') => 0.001,
        $pair === 'USTEC' => 1.0,
        str_contains($pair, 'JPY') => 0.01,
        default => 0.0001,
    };
}

function price_decimals(string $pair): int
{
    return match (true) {
        str_starts_with($pair, 'BTC/XAU') => 4,
        str_starts_with($pair, 'BTC'), str_starts_with($pair, 'ETH'), str_starts_with($pair, 'XAU'),
        str_starts_with($pair, 'XPD'), $pair === 'USOIL', $pair === 'UKOIL', $pair === 'USTEC' => 2,
        str_starts_with($pair, 'XAG'), str_starts_with($pair, 'XNG'), str_contains($pair, 'JPY') => 3,
        default => 5,
    };
}

/**
 * Same publication window as Forex Signals Live: Monday 00:00 to Friday 21:00 UTC.
 * Crypto trades every day.
 */
function can_publish(int $now, string $pair): bool
{
    if (str_starts_with($pair, 'BTC/USD') || str_starts_with($pair, 'ETH/')) return true;
    $weekday = (int)gmdate('N', $now);
    return $weekday <= 4 || ($weekday === 5 && (int)gmdate('G', $now) < 21);
}

function http_get_json(string $url, int $timeout = 20): ?array
{
    $ch = curl_init($url);
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_TIMEOUT => $timeout,
        CURLOPT_USERAGENT => 'DayFX-Signals/1.0',
        CURLOPT_FOLLOWLOCATION => true,
    ]);
    $body = curl_exec($ch);
    $code = curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);
    if ($body === false || $code >= 400) return null;
    $data = json_decode($body, true);
    return is_array($data) ? $data : null;
}

require_once __DIR__ . '/accounts.php';
