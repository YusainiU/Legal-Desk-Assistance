<?php

use Illuminate\Foundation\Http\MaintenanceModeBypassCookie;
use Simplydigital\SecurityAuditor\Models\Remediation;
use Simplydigital\SecurityAuditor\Reporting\{AuditorPackageGuard, DeploymentLock, LiveRecoveryState, MaintenanceIdentity, OrchestrationRepository, WorkerPermissions};

// Called under both updater locks. Never adopt another operator's maintenance.
function ensure(bool $condition): void
{
    if (!$condition) {
        throw new RuntimeException('Deployment guard refused.');
    }
}

function health(?string $secret): void
{
    require __DIR__.'/verify-assets.php';
    $url = rtrim(config('app.url'), '/');
    ensure((bool) preg_match('~^http://127[.]0[.]0[.]1:[0-9]{1,5}$~D', $url));
    $get = static function (string $path) use ($url, $secret): string {
        $curl = curl_init($url.$path);
        curl_setopt_array($curl, [
            CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 10, CURLOPT_PROXY => '',
            CURLOPT_HTTPHEADER => [$path === '/up' ? 'Accept: application/json' : 'Accept: */*'],
        ]);
        if ($secret !== null) {
            curl_setopt($curl, CURLOPT_COOKIE, 'laravel_maintenance='.rawurlencode(MaintenanceModeBypassCookie::create($secret)->getValue()));
        }
        $body = curl_exec($curl);
        ensure(curl_getinfo($curl, CURLINFO_RESPONSE_CODE) === 200 && is_string($body) && $body !== '');
        return $body;
    };
    ensure((json_decode($get('/up'), true)['status'] ?? '') === 'up');
    ensure(str_contains($get('/'), '/build/'.$manifest['resources/css/app.css']['file']));
    foreach (new RecursiveIteratorIterator(new RecursiveDirectoryIterator($build, FilesystemIterator::SKIP_DOTS)) as $asset) {
        ensure(!$asset->isLink() && $asset->isFile());
        if ($asset->getPathname() === $build.'/manifest.json') {
            continue;
        }
        $path = substr($asset->getPathname(), strlen($build));
        ensure(hash_file('sha256', $asset->getPathname()) === hash('sha256', $get('/build'.$path)));
    }
}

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
            health(null);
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
            health($app->maintenanceMode()->data()['secret']);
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
