# Deploying the Dibs site

From the dibs folder: `bash site/build.sh && npx wrangler@4 deploy` (or `bash site/build.sh scroll`). Only `site/dist/` is uploaded, to the Cloudflare Worker `dibs` at https://dibs.straybug.com. Lab files stay out.

- Live site files: index.html (one.html or the scroll page), privacy.html, credits.html, style.css, glass.js, fonts/, img/, plus the home page's own scripts.
- Lab only, never deployed: lab.html, tuner.js.
- lab.js and lab.css are NOT lab-only: one.html runs on them.
- Meta tags assume https://dibs.straybug.com/ (canonical, og:url, og:image).
- Cloudflare serves pages without `.html` (`/privacy.html` redirects to `/privacy`), so links and canonicals use the short form.
