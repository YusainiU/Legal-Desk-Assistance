<?php

use Simplydigital\SecurityAuditor\Models\Remediation;
use Simplydigital\SecurityAuditor\Reporting\{AuditorPackageGuard, DeploymentLock, LiveRecoveryState, MaintenanceIdentity, OrchestrationRepository, WorkerPermissions};

// Called under both updater locks. Never adopt another operator's maintenance.
function ensure(bool $condition): void
{
    if (!$condition) {
        throw new RuntimeException('Deployment guard refused.');
    }
}

require __DIR__.'/deployment-health.php';

try {
    require 'vendor/autoload.php';
    $app = require 'bootstrap/app.php';
    $app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
    ensure($app->environment('testing') && config('app.maintenance.driver') === 'file');
    $path = DeploymentLock::path();
    $fd = fopen('php://fd/8', 'r');
    $open = fstat($fd);
    $current = lstat($path);
    ensure(WorkerPermissions::safePath($path) && is_file($path) && $open['nlink'] === 1
        && $current['dev'] === $open['dev'] && $current['ino'] === $open['ino'] && flock($fd, LOCK_EX | LOCK_NB));
    (new LiveRecoveryState(storage_path('app/security-auditor/live-recovery'), base_path()))->assertClear();
    ensure(!Remediation::hasBlockingHistory() && (new OrchestrationRepository())->nextRequest() === null);
    $down = storage_path('framework/down');
    ensure(WorkerPermissions::safePath(dirname($down)) && !is_link($down));
    $action = $argv[1];
    if (in_array($action, ['baseline', 'candidate', 'enter'], true)) {
        ensure(!$app->isDownForMaintenance() && !file_exists($down));
        if ($action === 'baseline') {
            health(config('app.url'), null);
        } elseif ($action === 'candidate') {
            AuditorPackageGuard::assertUnchanged(AuditorPackageGuard::entry('composer.lock'), $argv[2]);
        } else {
            $data = json_encode(['status'=>503, 'secret'=>bin2hex(random_bytes(32))], JSON_THROW_ON_ERROR);
            $handle = fopen($down, 'xb');
            ensure($handle && fwrite($handle, $data) === strlen($data) && fflush($handle) && fsync($handle));
            fclose($handle);
            echo MaintenanceIdentity::capture($down);
            exit(0);
        }
    } else {
        ensure($app->isDownForMaintenance() && MaintenanceIdentity::matches($down, $argv[2]));
        if ($action === 'health') {
            health(config('app.url'), $app->maintenanceMode()->data()['secret']);
        } elseif ($action === 'release') {
            ensure(unlink($down) && !$app->isDownForMaintenance());
        } else {
            ensure($action === 'owned');
        }
    }
    echo 'guard-ok';
} catch (Throwable $e) {
    fwrite(STDERR, "Deployment guard or health check failed. Keep writers paused and investigate.\n");
    exit(1);
}
