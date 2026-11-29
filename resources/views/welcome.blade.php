@php
    $demoUrl = config('welcome.demo_url');
    $demoUrl = is_string($demoUrl) && filter_var($demoUrl, FILTER_VALIDATE_URL) && strtolower((string) parse_url($demoUrl, PHP_URL_SCHEME)) === 'https' && !parse_url($demoUrl, PHP_URL_USER) && !parse_url($demoUrl, PHP_URL_PASS) ? $demoUrl : null;
    $indexable = config('welcome.indexable') === true;
    $canonicalUrl = rtrim(config('app.url'), '/').'/';
    $socialImage = is_file(public_path('images/welcome/social-preview.png')) ? $canonicalUrl.'images/welcome/social-preview.png' : null;
@endphp
<!doctype html>
<html lang="{{ str_replace('_', '-', app()->getLocale()) }}" class="dark motion-safe:scroll-smooth">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="description" content="Open-source, self-hosted legal practice management software for cases, documents, teams, legal knowledge and optional AI-assisted research.">
    <meta property="og:type" content="website">
    <meta property="og:title" content="Legal Desk Assistance | Open-source legal practice management">
    <meta property="og:description" content="Your legal practice. Simplified. Manage cases and build your firm's legal knowledge on your own infrastructure.">
    <meta property="og:url" content="{{ $canonicalUrl }}">
    <meta property="og:site_name" content="Legal Desk Assistance">
    <meta name="robots" content="{{ $indexable ? 'index, follow' : 'noindex, nofollow' }}">
    <meta name="twitter:title" content="Legal Desk Assistance | Open-source legal practice management">
    <meta name="twitter:description" content="Manage cases, documents and legal knowledge on your own infrastructure.">
    @if ($socialImage)
        <meta property="og:image" content="{{ $socialImage }}">
        <meta property="og:image:alt" content="Legal Desk Assistance — open-source legal practice management">
        <meta name="twitter:image" content="{{ $socialImage }}">
    @endif
    <meta name="twitter:card" content="{{ $socialImage ? 'summary_large_image' : 'summary' }}">
    <link rel="canonical" href="{{ $canonicalUrl }}">
    <title>Legal Desk Assistance | Open-Source Legal Practice Management</title>
    <script type="application/ld+json">{!! json_encode([
        (chr(64).'context') => 'https://schema.org',
        (chr(64).'type') => 'SoftwareApplication',
        'name' => 'Legal Desk Assistance',
        'url' => $canonicalUrl,
        'applicationCategory' => 'BusinessApplication',
        'operatingSystem' => 'Linux',
        'description' => 'Open-source, self-hosted legal practice management software.',
        'license' => 'https://www.gnu.org/licenses/gpl-3.0.html',
        'isAccessibleForFree' => true,
    ], JSON_HEX_TAG | JSON_HEX_AMP | JSON_HEX_APOS | JSON_HEX_QUOT | JSON_UNESCAPED_SLASHES) !!}</script>
    <style>
        :focus-visible { outline: 2px solid #fcd34d; outline-offset: 4px; }
    </style>
    @vite(['resources/css/app.css'])
</head>
<body class="min-h-screen bg-[#091327] font-sans text-slate-100 antialiased">
    <a href="#main-content" class="sr-only focus:not-sr-only focus:fixed focus:z-50 focus:bg-white focus:p-4 focus:text-slate-950">Skip to content</a>
    <div class="overflow-hidden bg-[radial-gradient(ellipse_at_20%_0%,#213c68_0%,transparent_48%),radial-gradient(ellipse_at_90%_35%,#10354b_0%,transparent_42%)]">
        <header class="mx-auto flex max-w-7xl flex-wrap items-center justify-between gap-4 px-5 py-6 sm:px-8">
            <a href="{{ route('welcome') }}" class="flex min-w-0 items-center gap-3 font-semibold tracking-tight">
                <span aria-hidden="true" class="grid size-11 shrink-0 place-items-center rounded-xl border border-amber-400/40 bg-amber-400/10 text-amber-300">
                    <svg viewBox="0 0 48 48" class="size-9" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M24 4 41 10v13c0 10-7 16-17 21C14 39 7 33 7 23V10L24 4Z"/><path d="M24 13v21m-8 0h16M12 18h24M16 18l-5 10h10l-5-10Zm16 0-5 10h10l-5-10Z"/></svg>
                </span>
                <span class="min-w-0 text-lg sm:text-xl">Legal Desk <span class="text-amber-300">Assistance</span></span>
            </a>
            <nav aria-label="Main navigation" class="flex flex-wrap items-center gap-3 sm:gap-6">
                <a href="#features" class="hidden text-sm text-slate-300 hover:text-white sm:inline">Features</a>
                <a href="#workflow" class="hidden text-sm text-slate-300 hover:text-white sm:inline">Workflow</a>
                <a href="#research" class="hidden text-sm text-slate-300 hover:text-white lg:inline">AI Research</a>
                <a href="#security" class="hidden text-sm text-slate-300 hover:text-white lg:inline">Security</a>
                @auth
                    <a href="{{ route('dashboard') }}" class="rounded-lg bg-amber-300 px-4 py-2.5 text-sm font-bold text-slate-950 hover:bg-amber-200">Open workspace</a>
                @else
                    <a href="{{ route('login') }}" class="rounded-lg bg-amber-300 px-4 py-2.5 text-sm font-bold text-slate-950 hover:bg-amber-200">Sign in</a>
                @endauth
                <a href="#installation" class="hidden text-sm text-slate-300 hover:text-white lg:inline">Installation</a>
            </nav>
        </header>
        <nav aria-label="Section navigation" class="mx-auto flex max-w-7xl flex-wrap gap-x-5 gap-y-3 px-5 pb-4 text-sm text-slate-300 sm:px-8 lg:hidden"><a href="#features">Features</a><a href="#workflow">Workflow</a><a href="#research">Research</a><a href="#security">Security</a><a href="#installation">Installation</a></nav>

        <main id="main-content" tabindex="-1">
            <section class="mx-auto grid max-w-7xl items-center gap-12 px-5 pb-20 pt-14 sm:px-8 lg:grid-cols-2 lg:py-24">
                <div class="space-y-7">
                    <p class="inline-flex rounded-full border border-amber-300/30 bg-amber-300/10 px-4 py-2 text-xs font-semibold uppercase tracking-[.16em] text-amber-200">Open source · Self-hosted · Legal technology</p>
                    <h1 class="text-4xl font-extrabold leading-[1.12] tracking-tight sm:text-5xl xl:text-6xl">Your legal practice. Simplified. <span class="text-amber-300">Your data. Your control.</span></h1>
                    <p class="max-w-xl text-lg leading-8 text-slate-300">Organise every case. Track every stage. Build your firm's legal knowledge. Bring client records, tasks, documents, legal references and case progress into one structured workspace.</p>
                    <div class="flex flex-wrap gap-3">
                        @if ($demoUrl)
                            <a href="{{ $demoUrl }}" class="rounded-xl bg-amber-300 px-6 py-3 font-semibold text-slate-950 hover:bg-amber-200">Explore live demo</a>
                        @endif
                        @auth
                            <a href="{{ route('dashboard') }}" class="rounded-xl bg-amber-300 px-6 py-3 font-semibold text-slate-950 hover:bg-amber-200">Go to dashboard</a>
                        @else
                            <a href="{{ route('login') }}" class="rounded-xl bg-amber-300 px-6 py-3 font-semibold text-slate-950 hover:bg-amber-200">Sign in to your workspace</a>
                        @endauth
                        <a href="https://github.com/YusainiU/Legal-Desk-Assistance" class="rounded-xl border border-slate-500/60 px-6 py-3 font-semibold hover:border-amber-300 hover:text-amber-200">View on GitHub</a>
                        <a href="#features" class="rounded-xl border border-slate-500/60 px-6 py-3 font-semibold hover:border-amber-300 hover:text-amber-200">Explore features</a>
                    </div>
                    <p class="text-sm text-slate-400">GNU GPL v3 · No proprietary software licence fees · Hosting and optional AI costs may apply.</p>
                </div>
                <div class="relative rounded-3xl border border-slate-600/50 bg-slate-800/70 p-5 shadow-2xl shadow-black/40 sm:p-7">
                    <div class="mb-5 flex items-center justify-between border-b border-slate-600/60 pb-4">
                        <div><p class="text-xs uppercase tracking-widest text-amber-300">Case overview</p><h2 class="mt-1 text-xl font-bold">Your legal workspace</h2></div>
                        <span class="rounded-full bg-teal-400/15 px-3 py-1 text-xs font-semibold text-teal-200">In progress</span>
                    </div>
                    <div class="grid grid-cols-2 gap-3">
                        <div class="rounded-xl bg-[#121e35] p-4"><p class="text-xs text-slate-400">Case register</p><p class="mt-2 text-lg font-semibold">Centralised</p></div>
                        <div class="rounded-xl bg-[#121e35] p-4"><p class="text-xs text-slate-400">Workflow</p><p class="mt-2 text-lg font-semibold">9 stages</p></div>
                        <div class="rounded-xl bg-[#121e35] p-4"><p class="text-xs text-slate-400">Knowledge Base</p><p class="mt-2 text-lg font-semibold">Searchable</p></div>
                        <div class="rounded-xl bg-[#121e35] p-4"><p class="text-xs text-slate-400">Legal research</p><p class="mt-2 text-lg font-semibold text-amber-200">AI assisted</p></div>
                    </div>
                    <div class="mt-5 rounded-xl border border-teal-400/30 bg-teal-400/5 p-4">
                        <div class="flex items-center justify-between gap-3"><span class="font-semibold">Case progress</span><span class="text-xs text-teal-200">Structured workflow</span></div>
                        <div class="mt-4 grid grid-cols-9 gap-1.5" role="img" aria-label="Illustration of nine workflow stages, with four highlighted">@for ($i = 1; $i <= 9; $i++)<span class="h-2 rounded-full {{ $i <= 4 ? 'bg-teal-400' : 'bg-slate-600' }}"></span>@endfor</div>
                        <p class="mt-3 text-xs text-slate-400">Illustrative interface overview — not live case data.</p>
                    </div>
                </div>
            </section>

            <section id="benefits" class="mx-auto max-w-7xl px-5 pb-20 sm:px-8">
                <p class="text-sm font-bold uppercase tracking-widest text-amber-300">Why Legal Desk Assistance?</p>
                <h2 class="mt-3 text-3xl font-bold sm:text-4xl">Built around your practice, not a subscription.</h2>
                <div class="mt-8 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
                    @foreach ([
                        ['Open source', 'Inspect, adapt and extend the software under GNU GPL v3.'],
                        ['Self-hosted', 'Choose your infrastructure and manage your own database and backups.'],
                        ['Legal-first workflow', 'Connect case stages, documents, tasks and legal references.'],
                        ['Reusable knowledge', 'Build a searchable library of authorised judgments and internal research.'],
                    ] as [$heading, $description])
                        <article class="rounded-2xl border border-amber-300/20 bg-slate-800/50 p-6">
                            <h3 class="text-lg font-semibold text-amber-200">{{ $heading }}</h3>
                            <p class="mt-3 leading-7 text-slate-300">{{ $description }}</p>
                        </article>
                    @endforeach
                </div>
            </section>

            @php
                $screenshots = [
                    ['dashboard.webp', 'Dashboard', 'Review active cases, tasks and deadlines.'],
                    ['case-register.webp', 'Case Register', 'Organise matters and track progress.'],
                    ['case-workflow.webp', 'Case workflow', 'Follow the structured legal workflow.'],
                    ['legal-research.webp', 'AI legal research', 'Explore potential legal authorities.'],
                    ['knowledge-base.webp', 'Knowledge Base', 'Find reusable legal resources.'],
                    ['activity-audit.webp', 'Activity audit', 'Review recorded case activity.'],
                ];
                $screenshots = array_filter($screenshots, fn ($shot) => is_file(public_path('images/welcome/'.$shot[0])));
            @endphp
            @if (count($screenshots))
                <section id="screenshots" class="mx-auto max-w-7xl px-5 pb-20 sm:px-8">
                    <p class="text-sm font-bold uppercase tracking-widest text-amber-300">Product tour</p>
                    <h2 class="mt-3 text-3xl font-bold sm:text-4xl">See the workspace in action.</h2>
                    <p class="mt-4 text-slate-300">Select a screenshot to view it at full size.</p>
                    <div class="mt-8 grid gap-6 sm:grid-cols-2 lg:grid-cols-3">
                        @foreach ($screenshots as [$filename, $heading, $description])
                            <figure class="overflow-hidden rounded-2xl border border-slate-700 bg-slate-800/50">
                                <a href="{{ asset('images/welcome/'.$filename) }}" class="block focus-visible:outline-2 focus-visible:outline-amber-300">
                                    <img src="{{ asset('images/welcome/'.$filename) }}" alt="{{ $heading }} application screenshot" loading="lazy" decoding="async" class="aspect-video w-full object-contain bg-slate-950">
                                </a>
                                <figcaption class="p-5"><h3 class="font-semibold text-amber-200">{{ $heading }}</h3><p class="mt-2 text-sm text-slate-300">{{ $description }}</p></figcaption>
                            </figure>
                        @endforeach
                    </div>
                </section>
            @endif

            <section id="features" class="border-y border-white/10 bg-slate-950/35 py-20 scroll-mt-10">
                <div class="mx-auto max-w-7xl px-5 sm:px-8">
                    <p class="text-sm font-bold uppercase tracking-widest text-amber-300">One connected workspace</p>
                    <h2 class="mt-3 max-w-3xl text-3xl font-bold sm:text-4xl">Tools to keep your practice and casework organised.</h2>
                    <div class="mt-10 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
                        @foreach ([
                            ['Case management', 'Maintain client, party, case owner, team and progress information in one case record.', '01'],
                            ['Structured workflow', 'Follow nine defined stages with checklists, notes and clear next actions.', '02'],
                            ['AI Legal Search', 'Explore potential legal authorities with AI assistance and verify original sources.', '03'],
                            ['Legal Knowledge Base', 'Save and search judgments, legal references, research notes and case-linked resources.', '04'],
                            ['Teams and tasks', 'Assign responsibilities, organise staff and track outstanding work.', '05'],
                            ['Documents and case history', 'Attach private documents, review case history and keep important decisions connected to the case.', '06'],
                            ['Time and charges', 'Log time, review charges and export records for further processing.', '07'],
                            ['Court Judgement Builder', 'Index judgment text from authorised sources for reference and future research.', '08'],
                            ['Dashboard and deadlines', 'Review open cases, workflow totals, upcoming deadlines and outstanding tasks.', '09'],
                            ['Contacts and correspondence', 'Maintain a shared address book and send case emails using firm-branded templates and the sender’s signature.', '10'],
                            ['Final decisions', 'Record the outcome before closure and optionally publish the decision to the Knowledge Base.', '11'],
                            ['PDF reports and exports', 'Print case summaries and legal reference reports, and export time and charge records as CSV.', '12'],
                            ['Archive and restore', 'Remove cases from the active register without deleting their records or changing their workflow status.', '13'],
                            ['Firm and user administration', 'Manage firm settings, staff accounts, access grants and operational teams.', '14'],
                            ['Permission groups', 'Configure page and operation access for individual staff and groups, subject to existing role restrictions.', '15'],
                        ] as [$heading, $description, $number])
                            <article class="rounded-2xl border border-slate-700/70 bg-slate-800/60 p-6">
                                <span class="text-sm font-bold text-amber-300">{{ $number }}</span>
                                <h3 class="mt-4 text-xl font-semibold">{{ $heading }}</h3>
                                <p class="mt-3 leading-7 text-slate-300">{{ $description }}</p>
                            </article>
                        @endforeach
                    </div>
                </div>
            </section>

            <section id="workflow" class="mx-auto max-w-7xl px-5 py-20 sm:px-8 scroll-mt-10">
                <p class="text-sm font-bold uppercase tracking-widest text-amber-300">Case workflow</p>
                <h2 class="mt-3 text-3xl font-bold sm:text-4xl">From the first interview to file closure.</h2>
                <p class="mt-4 max-w-3xl leading-7 text-slate-300">A consistent nine-stage process helps your firm see where a case stands, what has been recorded and what remains to be done.</p>
                <ol class="mt-10 grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
                    @foreach (['Interview client', 'Analyse the facts', 'Decide whether to take the case', 'Warrant to act & retainer', 'Attend to the case', 'Interim invoices', 'Update the client', 'Conclude & issue final invoice', 'Close the file'] as $stage)
                        <li class="flex items-center gap-4 rounded-xl border border-slate-700/70 bg-slate-800/50 p-4"><span class="grid size-10 shrink-0 place-items-center rounded-lg bg-amber-300/15 font-bold text-amber-300">{{ $loop->iteration }}</span><span class="font-medium">{{ $stage }}</span></li>
                    @endforeach
                </ol>
            </section>

            <section id="research" class="border-y border-amber-300/15 bg-gradient-to-br from-[#12284a] to-[#0a1528] py-20 scroll-mt-10">
                <div class="mx-auto grid max-w-7xl gap-10 px-5 sm:px-8 lg:grid-cols-2 lg:items-center">
                    <div>
                        <p class="text-sm font-bold uppercase tracking-widest text-amber-300">Knowledge Base + AI Legal Search</p>
                        <h2 class="mt-3 text-3xl font-bold leading-tight sm:text-4xl">Discover. Verify. Organise. Reuse.</h2>
                        <p class="mt-5 text-lg leading-8 text-slate-300">Explore public legal sources with AI assistance, build a searchable library of legal research, index authorised court judgments and link relevant references to individual cases.</p>
                        <p class="mt-5 rounded-xl border border-amber-300/30 bg-amber-300/10 p-4 text-sm leading-6 text-amber-100">AI research is optional and requires administrator enablement, provider configuration and confidentiality acknowledgement. Do not submit confidential information without authorisation. Verify citations and legal propositions against original sources.</p>
                    </div>
                    <div class="grid gap-3">
                        @foreach ([['AI-assisted discovery', 'Ask research questions and explore potential authorities.'], ['Court judgments and citations', 'Keep authorised judgment records and relevant citations organised.'], ['Reusable legal knowledge', 'Retain research notes and case references in a searchable library.'], ['Case-linked references', 'Connect relevant resources to the matters they support.'], ['Final decision library', 'Reuse published case outcomes as internal references.'], ['Indexed judgment analysis', 'Explore selected judgment excerpts with optional AI assistance.']] as [$title, $detail])
                            <div class="rounded-xl border border-slate-500/40 bg-slate-950/40 p-5"><h3 class="font-semibold text-amber-200">{{ $title }}</h3><p class="mt-2 text-sm leading-6 text-slate-300">{{ $detail }}</p></div>
                        @endforeach
                    </div>
                </div>
            </section>

            <section id="security" class="border-b border-white/10 bg-slate-950/35 py-20 scroll-mt-10">
                <div class="mx-auto max-w-7xl px-5 sm:px-8">
                    <p class="text-sm font-bold uppercase tracking-widest text-amber-300">Security and accountability</p>
                    <h2 class="mt-3 text-3xl font-bold sm:text-4xl">Manage access and protect your firm's records.</h2>
                    <p class="mt-4 max-w-3xl leading-7 text-slate-300">Built-in controls support responsible administration, document handling and oversight. Secure hosting and appropriate firm policies remain essential.</p>
                    <div class="mt-10 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
                        @foreach ([
                            ['Account security', 'Administrator-managed accounts, restricted public registration, password recovery and optional multi-factor authentication.'],
                            ['Granular access controls', 'Role-based administration and configurable page and operation permissions for staff and groups.'],
                            ['Private document storage', 'Authorised preview and download, optional ClamAV scanning and retryable file deletion cleanup.'],
                            ['Safe rich-text content', 'Centralised HTML sanitisation for legal content and final decisions.'],
                            ['Login audit log', 'Review recorded sign-in activity with configurable retention and scheduled cleanup.'],
                            ['Case Activity Audit', 'Super Administrators can filter recorded case changes and document access events, review details and configure retention.'],
                            ['Email safeguards', 'Per-user and firm-wide case email quotas help limit excessive outbound correspondence.'],
                            ['AI research safeguards', 'Explicit enablement, confidentiality acknowledgement and shared request quotas help govern external AI use.'],
                            ['Scheduled maintenance', 'Configured scheduler tasks support document cleanup, quota expiry and audit retention.'],
                        ] as [$heading, $description])
                            <article class="rounded-2xl border border-slate-700/70 bg-slate-800/60 p-6">
                                <h3 class="text-xl font-semibold text-amber-200">{{ $heading }}</h3>
                                <p class="mt-3 leading-7 text-slate-300">{{ $description }}</p>
                            </article>
                        @endforeach
                    </div>
                    <p class="mt-8 rounded-xl border border-slate-600/60 p-5 text-sm leading-6 text-slate-300">Legal Desk Assistance is a self-hosted, single-firm application. Case records are shared among eligible staff; permissions do not provide individual confidential-case isolation. Audit records are not tamper-resistant or comprehensive. These controls do not constitute regulatory compliance certification.</p>
                </div>
            </section>

            @if ($demoUrl)
                <section id="demo" class="mx-auto max-w-7xl px-5 py-16 sm:px-8">
                    <div class="rounded-3xl border border-amber-300/30 bg-slate-800/60 px-6 py-12 text-center sm:px-12">
                        <p class="text-sm font-bold uppercase tracking-widest text-amber-300">Product demonstration</p>
                        <h2 class="mt-3 text-3xl font-bold sm:text-4xl">Experience Legal Desk Assistance.</h2>
                        <p class="mx-auto mt-4 max-w-2xl leading-7 text-slate-300">Explore the demonstration before installing the application. Use fictitious information only; never enter real client records or confidential material.</p>
                        <a href="{{ $demoUrl }}" class="mt-8 inline-block rounded-xl bg-amber-300 px-7 py-3.5 font-bold text-slate-950 hover:bg-amber-200">Launch live demonstration</a>
                    </div>
                </section>
            @endif

            <section id="installation" class="mx-auto max-w-7xl px-5 py-20 sm:px-8">
                <p class="text-sm font-bold uppercase tracking-widest text-amber-300">Getting started</p>
                <h2 class="mt-3 text-3xl font-bold sm:text-4xl">Deploy on your own infrastructure.</h2>
                <p class="mt-4 max-w-3xl leading-7 text-slate-300">Follow the repository's deployment documentation and guided installer. Review the requirements before installing.</p>
                <ol class="mt-8 grid gap-4 sm:grid-cols-3">
                    @foreach ([
                        ['Prepare your environment', 'Use a compatible Linux environment, including Ubuntu WSL for local development on Windows.'],
                        ['Install the application', 'Follow the GitHub installation guide to configure dependencies, the database and application settings.'],
                        ['Configure your practice', 'Set up staff accounts, permissions, backups and optional AI research before handling real client data.'],
                    ] as [$heading, $description])
                        <li class="rounded-2xl border border-slate-700 bg-slate-800/50 p-6">
                            <span class="text-sm font-bold text-amber-300">STEP {{ $loop->iteration }}</span>
                            <h3 class="mt-3 text-xl font-semibold">{{ $heading }}</h3>
                            <p class="mt-3 leading-7 text-slate-300">{{ $description }}</p>
                        </li>
                    @endforeach
                </ol>
                <div class="mt-8 flex flex-wrap gap-4">
                    <a href="https://github.com/YusainiU/Legal-Desk-Assistance#readme" class="rounded-xl bg-amber-300 px-6 py-3 font-semibold text-slate-950 hover:bg-amber-200">Installation and documentation</a>
                    <a href="https://learn.microsoft.com/en-us/windows/wsl/install" class="rounded-xl border border-slate-500 px-6 py-3 font-semibold hover:text-amber-200">Install Ubuntu WSL</a>
                </div>
            </section>
            <section id="community" class="border-t border-white/10 py-20">
                <div class="mx-auto max-w-7xl px-5 sm:px-8">
                    <p class="text-sm font-bold uppercase tracking-widest text-amber-300">Open-source community</p>
                    <h2 class="mt-3 text-3xl font-bold sm:text-4xl">Built with modern web technologies.</h2>
                    <p class="mt-4 max-w-3xl leading-7 text-slate-300">Explore the source code, report issues and help shape the future of Legal Desk Assistance.</p>
                    <div class="mt-8 grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-6">
                        @foreach (['Laravel', 'Livewire', 'PHP', 'MySQL', 'Tailwind CSS', 'Alpine.js'] as $technology)
                            <div class="rounded-xl border border-slate-700 bg-slate-800/50 p-4 text-center font-semibold text-slate-200">{{ $technology }}</div>
                        @endforeach
                    </div>
                    <div class="mt-8 flex flex-wrap gap-4">
                        <a href="https://github.com/YusainiU/Legal-Desk-Assistance" class="rounded-xl bg-amber-300 px-6 py-3 font-semibold text-slate-950 hover:bg-amber-200">Explore source code</a>
                        <a href="https://github.com/YusainiU/Legal-Desk-Assistance/issues" class="rounded-xl border border-slate-500 px-6 py-3 font-semibold hover:text-amber-200">Report an issue or suggest a feature</a>
                    </div>
                </div>
            </section>
            <section id="faq" class="border-y border-white/10 bg-slate-950/35 py-20">
                <div class="mx-auto max-w-4xl px-5 sm:px-8">
                    <h2 class="text-3xl font-bold sm:text-4xl">Frequently asked questions</h2>
                    <div class="mt-8 space-y-4">
                        @foreach ([
                            ['Is the software free?', 'The source code is available under GNU GPL v3 without proprietary licence fees. Hosting, maintenance and optional external AI services may incur costs.'],
                            ['Where is my data stored?', 'The application uses your configured infrastructure. You are responsible for securing it, managing access and maintaining backups. Optional external AI services may process submitted information.'],
                            ['Do I need AI to use the application?', 'No. AI research is optional and requires administrator configuration. Always verify legal authorities against original sources.'],
                            ['Can I contribute?', 'Yes. Visit the GitHub repository to report issues, suggest improvements or contribute code.'],
                        ] as [$question, $answer])
                            <details class="rounded-xl border border-slate-700 bg-slate-800/50 p-5">
                                <summary class="cursor-pointer font-semibold text-amber-200">{{ $question }}</summary>
                                <p class="mt-3 leading-7 text-slate-300">{{ $answer }}</p>
                            </details>
                        @endforeach
                    </div>
                </div>
            </section>

            <section class="mx-auto max-w-4xl px-5 py-24 text-center sm:px-8">
                <h2 class="text-3xl font-bold sm:text-4xl">Ready to modernise your legal practice?</h2>
                <p class="mx-auto mt-5 max-w-2xl text-lg leading-8 text-slate-300">Move from scattered files and disconnected research to a clearer, more organised way of working. Self-host Legal Desk Assistance on your own infrastructure under the GNU GPL v3 licence.</p>
                <div class="mt-8">
                    <a href="{{ auth()->check() ? route('dashboard') : route('login') }}" class="inline-block rounded-xl bg-amber-300 px-7 py-3.5 font-bold text-slate-950 hover:bg-amber-200">{{ auth()->check() ? 'Open your workspace' : 'Sign in to Legal Desk Assistance' }}</a>
                    <a href="https://github.com/YusainiU/Legal-Desk-Assistance" class="mt-4 inline-block rounded-xl border border-slate-500/60 px-7 py-3.5 font-semibold hover:border-amber-300 hover:text-amber-200">Source code and deployment guide</a>
                </div>
            </section>
        </main>
        <footer class="border-t border-white/10 px-5 py-7 text-center text-sm text-slate-400"><div class="mx-auto flex max-w-7xl flex-wrap items-center justify-between gap-4"><span>© {{ date('Y') }} Legal Desk Assistance · GNU GPL v3</span><nav aria-label="Footer navigation" class="flex flex-wrap gap-5"><a href="#features" class="hover:text-white">Features</a><a href="#security" class="hover:text-white">Security</a><a href="#faq" class="hover:text-white">FAQ</a><a href="https://github.com/YusainiU/Legal-Desk-Assistance" class="hover:text-white">GitHub</a></nav></div></footer>
    </div>
</body>
</html>