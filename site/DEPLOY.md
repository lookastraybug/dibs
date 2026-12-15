# Deploying the Dibs site

Run `./build.sh` (or `./build.sh scroll`) and upload only `site/dist/`. Lab files stay out.

- Live site files: index.html (one.html or the scroll page), privacy.html, credits.html, style.css, glass.js, fonts/, img/, plus the home page's own scripts.
- Lab only, never deployed: lab.html, tuner.js, scene-soft.js, scene-sticker.js, scene-voices.js, scene-close.js.
- lab.js and lab.css are NOT lab-only: one.html runs on them.
- Meta tags assume https://dibs.straybug.com/ (canonical, og:url, og:image). Change them if the subdomain differs.
