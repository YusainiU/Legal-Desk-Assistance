<?php

// Run from the application root after the Vite build, without booting Laravel.
$build = getcwd().'/public/build';
$expected = [];
$check = static function (mixed $file) use ($build, &$expected): void {
    if (!is_string($file) || $file === '' || str_contains($file, "\0")) {
        throw new RuntimeException('Invalid Vite asset name.');
    }
    $expected[$file] = true;
    $path = $build.'/'.$file;
    if (realpath($path) !== $path || !is_file($path) || !is_readable($path) || !filesize($path)) {
        throw new RuntimeException('Missing, empty or unsafe Vite asset.');
    }
};

try {
    $check('manifest.json');
    $manifest = json_decode(file_get_contents($build.'/manifest.json'), true, 512, JSON_THROW_ON_ERROR);
    foreach (['resources/css/app.css', 'resources/js/case-summary.js'] as $entry) {
        if (($manifest[$entry]['isEntry'] ?? null) !== true) {
            throw new RuntimeException('Missing Vite entry point.');
        }
    }
    foreach ($manifest as $chunk) {
        $check($chunk['file'] ?? null);
        foreach (['css', 'assets', 'imports', 'dynamicImports'] as $field) {
            $items = $chunk[$field] ?? [];
            if (!is_array($items) || !array_is_list($items)) {
                throw new RuntimeException('Invalid Vite references.');
            }
            foreach ($items as $item) {
                if ($field === 'css' || $field === 'assets') {
                    $check($item);
                } elseif (!is_string($item) || !isset($manifest[$item])) {
                    throw new RuntimeException('Missing Vite import.');
                }
            }
        }
    }
    // Only the signed updater publishes a directory written by the isolated build.
    if (($argv[1] ?? null) === '--deployment') {
        foreach (new FilesystemIterator($build) as $entry) {
            if ($entry->isLink() || !in_array($entry->getFilename(), ['manifest.json', 'assets'], true)) {
                throw new RuntimeException('Unexpected Vite output.');
            }
        }
        foreach (new FilesystemIterator($build.'/assets') as $asset) {
            $name = $asset->getFilename();
            if ($asset->isLink() || !$asset->isFile() || !isset($expected['assets/'.$name])
                || !preg_match('/^[a-zA-Z0-9_-]+[.](css|js|woff2)$/D', $name)) {
                throw new RuntimeException('Unexpected published asset.');
            }
        }
    }
} catch (Throwable $e) {
    fwrite(STDERR, "Vite build verification failed. Check the manifest, entry points and referenced files.\n");
    exit(1);
}
