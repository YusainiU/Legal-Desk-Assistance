# Public website release checklist

## Local verification

- Run `php artisan optimize:clear`, `npm run build`, `php artisan view:cache` and `vendor/bin/phpunit`.
- Run `vendor/bin/phpunit --filter PublicWelcomePageTest` for the public landing page regression suite.
- Check guest sign-in and authenticated workspace links.
- Check at 320, 375, 768, 1024 and 1440 CSS pixels, including 200% zoom; ensure no horizontal scrolling or clipped content.
- Navigate with Tab, Shift+Tab and Enter; verify skip link, visible focus, FAQ disclosure and screenshot links.
- Check reduced-motion preference, screen-reader landmarks, heading order and colour contrast using browser accessibility tools.
- Run Lighthouse on desktop and mobile; investigate accessibility, performance and SEO findings rather than treating scores as certification.

## Public deployment

- Set APP_URL to the real HTTPS base URL including subpath. Enable WELCOME_INDEXABLE only on the public marketing installation.
- Check canonical URL, robots meta, Open Graph metadata and structured data in rendered HTML.
- Add approved screenshot and social preview assets as described in welcome-page-assets.md.
- Verify the optional demo is isolated, uses fictitious records, has restricted privileges and has controlled email/AI usage and resets.
- Review the domain-root robots.txt with the hosting administrator. A robots.txt inside an application subpath is not authoritative for the domain. Do not block the public welcome URL if indexing is intended; robots rules are not access controls.
- If publishing a sitemap, list only the canonical public marketing URL and submit it through the domain's webmaster tools. Never list authenticated routes or client records.
- Verify HTTPS, asset paths, links, browser console and network errors on the actual deployed subpath.
- Confirm private routes remain authenticated and existing security regression tests pass.
- Review the branch diff before merging; deploy using the documented update procedure and retain a rollback plan.

These checks require execution in the local or deployed environment; this checklist does not certify that they have passed.
