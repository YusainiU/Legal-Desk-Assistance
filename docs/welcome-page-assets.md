# Welcome page screenshots

Place genuine screenshots in `public/images/welcome/` using these filenames:

| Filename | Screen |
| --- | --- |
| `dashboard.webp` | Dashboard |
| `case-register.webp` | Case Register |
| `case-workflow.webp` | Case workflow |
| `legal-research.webp` | AI legal research |
| `knowledge-base.webp` | Knowledge Base |
| `activity-audit.webp` | Activity audit |

Use fictitious demonstration data only. Remove personal information, client records, credentials, API keys and other confidential material before publishing. Capture consistent desktop screenshots, preferably around 1600 × 900 pixels, and export as WebP. Aim for under 300 KB per image where legibility permits.

The welcome page displays only files that exist at these fixed paths. No gallery appears if none exist. Clicking an image opens its full-size version. These are public assets, not private case documents.

After adding files, review the welcome page on desktop and mobile and verify image links under the deployed application subpath. Commit the approved images to the website redesign branch.

## Public marketing settings

Set `APP_URL` to the actual public application base URL, including any deployment subpath. Set `WELCOME_INDEXABLE=true` only for a public marketing installation. The default is false; the robots meta tag is not an access control. Existing private installations should leave it disabled.

Set `WELCOME_DEMO_URL` to the HTTPS URL of an isolated, restricted demonstration environment, or leave it empty. The link does not provision a demo or grant access. Use fictitious data, restrict privileges and outbound email/AI, and reset demo data periodically. Never publish credentials or point visitors at real client records.

For social sharing, place an approved 1200 × 630 PNG at `public/images/welcome/social-preview.png`. The page adds image metadata only when this file exists. Ensure the image is publicly accessible at the configured APP_URL subpath.

After changing environment settings, run `php artisan optimize:clear` (and `php artisan config:cache` for production). Verify page source, canonical URL, robots metadata and demo links. Submit only the public marketing URL to search engines; do not submit private application routes.
