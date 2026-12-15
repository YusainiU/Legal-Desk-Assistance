<?php

use App\Support\DeploymentRuntime;
use Illuminate\Foundation\Http\MaintenanceModeBypassCookie;

function health(string $url, ?string $secret): void
{
    require __DIR__.'/verify-assets.php';
    // Only the disposable loopback listener may receive a maintenance cookie.
    ensure(preg_match('~^https?://127[.]0[.]0[.]1:([1-9][0-9]{0,4})(?:/[a-zA-Z0-9_-]+)*/?$~D', $url, $match) === 1
        && (int) $match[1] <= 65535);
    $url = rtrim($url, '/');
    $get = static function (string $path) use ($url, $secret): string {
        $curl = curl_init($url.$path);
        ensure(curl_setopt_array($curl, [
            CURLOPT_SSL_VERIFYPEER => true, CURLOPT_SSL_VERIFYHOST => 2, CURLOPT_FOLLOWLOCATION => false,
            CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 10, CURLOPT_PROXY => '',
        ]));
        if ($path === '/up') {
            $challenge = bin2hex(random_bytes(32));
            $proofs = [];
            ensure(curl_setopt_array($curl, [
                CURLOPT_HTTPHEADER => ['Accept: application/json', 'Cache-Control: no-cache', 'X-Deployment-Challenge: '.$challenge],
                CURLOPT_HEADERFUNCTION => static function ($handle, string $line) use (&$proofs): int {
                    if (stripos($line, 'X-Deployment-Runtime:') === 0) {
                        $proofs[] = trim(substr($line, strlen('X-Deployment-Runtime:')));
                    }
                    return strlen($line);
                },
            ]));
        }
        if ($secret !== null) {
            ensure(curl_setopt($curl, CURLOPT_COOKIE, 'laravel_maintenance='.rawurlencode(MaintenanceModeBypassCookie::create($secret)->getValue())));
        }
        $body = curl_exec($curl);
        ensure(curl_getinfo($curl, CURLINFO_RESPONSE_CODE) === 200 && is_string($body) && $body !== '');
        if ($path === '/up') {
            ensure($proofs === [DeploymentRuntime::expected(getcwd(), $challenge)]);
        }
        return $body;
    };
    ensure((json_decode($get('/up'), true)['status'] ?? '') === 'up');
    $css = $url.'/build/'.$manifest['resources/css/app.css']['file'];
    $page = new DOMDocument();
    ensure($page->loadHTML($get('/'), LIBXML_NONET | LIBXML_NOERROR | LIBXML_NOWARNING));
    $linked = false;
    foreach ($page->getElementsByTagName('link') as $link) {
        if ($link->getAttribute('rel') === 'stylesheet' && $link->getAttribute('href') === $css) {
            $linked = true;
            break;
        }
    }
    ensure($linked);
    foreach (new RecursiveIteratorIterator(new RecursiveDirectoryIterator($build, FilesystemIterator::SKIP_DOTS)) as $asset) {
        ensure(!$asset->isLink() && $asset->isFile());
        if ($asset->getPathname() === $build.'/manifest.json') {
            continue;
        }
        $path = substr($asset->getPathname(), strlen($build));
        ensure(hash_file('sha256', $asset->getPathname()) === hash('sha256', $get('/build'.$path)));
    }
}
