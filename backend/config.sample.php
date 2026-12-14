<?php
// Copy to config.php and fill in. NEVER commit config.php.
return [
    'db' => [
        'host' => 'localhost',
        'name' => 'cpaneluser_dayfx',
        'user' => 'cpaneluser_dayfx',
        'pass' => 'CHANGE_ME',
    ],

    // Free key from https://twelvedata.com (free plan: 800 credits/day, 8/min)
    'twelvedata_key' => 'CHANGE_ME',

    // Markets. Forex and gold use Twelve Data; silver, oil, Nasdaq 100, natural gas, palladium and BTC/XAU
    // use free Yahoo Finance data (see lib/MarketData.php). BTC/USD and ETH/USD have their own 24/7 swing
    // engine (cron_crypto.php): the forex-tuned M15 stops were too tight for them.
    'pairs' => ['EUR/USD', 'GBP/USD', 'USD/JPY', 'AUD/USD', 'USD/CAD', 'EUR/JPY', 'GBP/JPY', 'XAU/USD',
                'XAG/USD', 'USOIL', 'UKOIL', 'USTEC', 'XNG/USD', 'XPD/USD', 'BTC/XAU'],

    // Signals below this score are never published. Elite = 85+, High = 75+, Standard = MIN_SCORE+
    'min_score' => 70,
    'trend_pullback_min_score' => 80, // trend pullbacks scored 70-79 lost 60% (Nov 2026)
    'min_stop_atr' => 1.2,            // stops at least 1.2 x M15 ATR (backtest: -1.9R -> +12.6R)
    'elite_score' => 85,
    'high_score' => 75,

    // New signals: Mon 00:00 - Fri 21:00 UTC (same as Forex Signals Live). Session timing still affects the score.
    // Open trades are closed at market after 'signal_expiry_hours' (like FX), not at the end of the day.
    'signal_expiry_hours' => 72,

    // Block new signals this many minutes before/after a HIGH impact event on either currency of the pair
    'news_block_minutes' => 30,

    // OPTIONAL. The app gets alerts through WorkManager polling, so you can leave these as they are.
    // Firebase Cloud Messaging (HTTP v1), only if you later add FCM. Service-account JSON from
    // Firebase console > Project settings > Service accounts, upload OUTSIDE public_html.
    'fcm_project_id' => 'your-firebase-project-id',
    'fcm_service_account_path' => '/home/cpaneluser/dayfx-firebase.json',

    // Email
    'mail_from' => 'signals@yourdomain.com',
    'mail_from_name' => 'DayFX Signals',

    // Protects cron.php when called over HTTP (cron via CLI does not need it)
    'cron_secret' => 'CHANGE_ME_LONG_RANDOM',

    // Public address of this folder, no trailing slash. Used for referral links, emails and the Paystack return.
    'base_url' => 'https://yourdomain.com/dayfx',

    // Admin panel (/admin): sign in with a normal DayFX account whose email is listed here.
    // Payout-request emails also go to these addresses.
    'admin_emails' => ['you@yourdomain.com'],

    // Paystack (dashboard.paystack.com > Settings > API Keys & Webhooks).
    // Webhook URL: https://yourdomain.com/dayfx/api/paystack/webhook
    // Premium stays hidden until this key is set AND Premium is switched on in /admin > Settings.
    'paystack_secret_key' => '',   // sk_live_... (or sk_test_... while testing)
];
