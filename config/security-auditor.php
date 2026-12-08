<?php
return [
    'rollback' => ['enabled' => env('SECURITY_AUDITOR_ROLLBACK_ENABLED', false)],
    'web_enabled' => env('SECURITY_AUDITOR_WEB_ENABLED', false),
    'remediation' => [
        'enabled' => env(
            'SECURITY_AUDITOR_REMEDIATION_ENABLED',
            false
        ),
        'allow_production' => env(
            'SECURITY_AUDITOR_ALLOW_PRODUCTION_REMEDIATION',
            false
        ),
        'connection' => env(
            'SECURITY_AUDITOR_QUEUE_CONNECTION',
            'database'
        ),
    ],
    	'orchestration' => [
    	'enabled' => env('SECURITY_AUDITOR_ORCHESTRATION_ENABLED', false),
    	'service_uid' => env('SECURITY_AUDITOR_ORCHESTRATION_SERVICE_UID'),
    ],    
    'executables' => [
        'composer' => env('SECURITY_AUDITOR_COMPOSER'),
        'node' => env('SECURITY_AUDITOR_NODE'),
        'npm' => env('SECURITY_AUDITOR_NPM'),
    ],
    'environment' => [
        'COMPOSER_HOME' => env('SECURITY_AUDITOR_COMPOSER_HOME'),
        'COMPOSER_CACHE_DIR' => env('SECURITY_AUDITOR_COMPOSER_CACHE_DIR'),
        'npm_config_cache' => env('SECURITY_AUDITOR_NPM_CACHE'),
    ],
    'verification' => [
        'enabled' => env('SECURITY_AUDITOR_TEST_ENABLED', false),
        'isolated_host' => env('SECURITY_AUDITOR_TEST_ISOLATED_HOST', false),
        'timeout' => (int) env('SECURITY_AUDITOR_TEST_TIMEOUT', 120),
    ],
    
];
