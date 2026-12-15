<?php

namespace App\Providers;

use App\Models\User;
use App\Support\DeploymentRuntime;
use Illuminate\Foundation\Http\Events\RequestHandled;
use Illuminate\Auth\EloquentUserProvider;
use Illuminate\Contracts\Foundation\Application;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        config(['legal-desk-law-resources.page_middleware' => [\App\Http\Middleware\EnforcePageAccess::class]]);
    }

    public function boot(): void
    {
        // Only the dedicated, uncached disposable PHP listener can answer a probe.
        if ($this->app->environment('testing') && PHP_SAPI === 'cli-server' && ! ini_get('opcache.enable')) {
            $this->app['events']->listen(RequestHandled::class, static function (RequestHandled $event): void {
                $challenge = $event->request->header('X-Deployment-Challenge');
                if ($event->request->is('up') && is_string($challenge) && preg_match('/^[a-f0-9]{64}$/D', $challenge)) {
                    $event->response->headers->set('Cache-Control', 'private, no-store');
                    $event->response->headers->set('X-Deployment-Runtime', DeploymentRuntime::loaded($challenge));
                }
            });
        }

        Auth::provider('active-users', function (Application $app, array $config): EloquentUserProvider {
            return (new EloquentUserProvider($app['hash'], $config['model']))
                ->withQuery(fn (Builder $query) => $query->where('has_access', true)
                    ->where(fn (Builder $q) => $q->whereNull('demo_expires_at')
                        ->orWhere(fn (Builder $demo) => $demo->where('demo_expires_at', '>', now())->whereNull('demo_expired_at'))));
        });

        \Illuminate\Support\Facades\Event::listen(\Illuminate\Auth\Events\Login::class, function ($event): void {
            if ($event->user instanceof User && $event->user->demo_expires_at !== null && request()->hasSession()) {
                request()->session()->put('demo_password_fingerprint', hash('sha256', $event->user->getAuthPassword()));
            }
        });

        foreach ([
            \App\Models\Matter::class,
            \App\Models\MatterEntry::class,
            \App\Models\CaseDocument::class,
            \App\Models\CaseReference::class,
            \App\Models\CaseTimeCharge::class,
        ] as $model) {
            $model::observe(\App\Observers\CaseActivityObserver::class);
        }

        Gate::policy(\App\Models\Matter::class, \App\Policies\MatterPolicy::class);
        Gate::policy(\App\Models\CaseDocument::class, \App\Policies\CaseDocumentPolicy::class);

        \Livewire\Livewire::addPersistentMiddleware([\App\Http\Middleware\EnforcePageAccess::class]);
        Gate::define('access-page', fn (User $user, string $page): bool => \App\Support\PageAccess::allows($user, $page));
        Gate::define('manage-page-permissions', fn (User $user): bool => $user->has_access && ! $user->trashed() && $user->is_super_admin);
        Gate::define('view-case-activity-audit', fn (User $user): bool => $user->has_access && ! $user->trashed() && $user->is_super_admin);
        Gate::define('view-login-audit', fn (User $user): bool => $user->has_access && $user->is_super_admin);
        Gate::define('manage-users', fn (User $user): bool => $user->has_access && ($user->is_super_admin || $user->is_admin));
        Gate::define('manage-user', fn (User $actor, User $target): bool => $actor->has_access
            && ($actor->is_super_admin || $actor->is_admin)
            && ($target->demo_expires_at === null || $actor->is_super_admin)
            && ($actor->is($target) || (! $target->is_super_admin && ($actor->is_super_admin || ! $target->is_admin))));
        Gate::define('grant-admin', fn (User $user): bool => $user->has_access && $user->is_super_admin);
	    Gate::define('update-firm-settings', fn (User $user): bool => $user->has_access && $user->is_super_admin);
	    Gate::define('run-security-audit', fn ($user) => $user->is_super_admin);
	    Gate::define('run-security-remediation', fn ($user) => $user->is_super_admin);
        Gate::define('run-security-rollback', fn ($user) => $user->is_super_admin);        
    }
}
