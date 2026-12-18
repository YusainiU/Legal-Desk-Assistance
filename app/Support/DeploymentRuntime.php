<?php

namespace App\Support;

use Composer\InstalledVersions;
use Illuminate\Foundation\Application;

final class DeploymentRuntime
{
    public static function allowsProbe(string $sapi, bool $opcacheEnabled, array $server): bool
    {
        return ! $opcacheEnabled && ($sapi === 'cli-server' || ($sapi === 'fpm-fcgi'
            && ($server['LEGAL_DESK_DISPOSABLE_PROBE'] ?? null) === '1'
            && ($server['REMOTE_ADDR'] ?? null) === '127.0.0.1'
            && ($server['HTTPS'] ?? null) === 'on'));
    }

    // The updater separately verifies the two locks against the exact Git commit.
    public static function expected(string $root, string $challenge): string
    {
        $lock = json_decode(file_get_contents($root.'/composer.lock'), true, 512, JSON_THROW_ON_ERROR);
        $packages = [];
        foreach ($lock['packages'] as $package) {
            $packages[$package['name']] = [
                $package['version'], $package['source']['reference'] ?? $package['dist']['reference'] ?? null,
            ];
        }

        return self::digest($root, $challenge, ltrim($packages['laravel/framework'][0], 'v'), $packages);
    }

    public static function loaded(string $challenge): string
    {
        $data = InstalledVersions::getRawData();
        $packages = [];
        foreach ($data['versions'] as $name => $package) {
            // Virtual packages and the root project have no runtime lock entry.
            if ($name !== $data['root']['name'] && isset($package['pretty_version'])) {
                $packages[$name] = [$package['pretty_version'], $package['reference'] ?? null];
            }
        }

        return self::digest(base_path(), $challenge, Application::VERSION, $packages);
    }

    private static function digest(string $root, string $challenge, string $framework, array $packages): string
    {
        ksort($packages, SORT_STRING);
        $inputs = [$challenge, $root, $framework, $packages];
        foreach (['composer.lock', 'package-lock.json'] as $file) {
            $hash = hash_file('sha256', $root.'/'.$file);
            if ($hash === false) {
                throw new \RuntimeException('Deployment lockfile unavailable.');
            }
            $inputs[] = $hash;
        }

        return hash('sha256', json_encode($inputs, JSON_THROW_ON_ERROR));
    }
}
