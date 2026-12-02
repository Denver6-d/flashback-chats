# Deploying the website to Cloudflare Pages

You deploy it yourself. Nothing in this repository can deploy it: there is no
token, key or account id in the repository, and none must ever be added. The
site is a folder of static files (`app/build/web`); Cloudflare only hosts
them. It never sees a chat: chats are analysed in the visitor's browser.

- Project name: **flashback-chats**
- Address: **https://flashback-chats.pages.dev** (the free `pages.dev`
  subdomain)

## 0. Before every deploy

From the repository folder, in PowerShell:

```
dart run tool/build_web.dart
```

It must end with `build_web: OK (app/build/web)`. Deploy only a build made
from a commit whose CI run is green (all checks, including the website's
privacy tests).

## Option A: from the command line (recommended)

Needs Node.js (already installed for the tests). `wrangler` is Cloudflare's
command-line tool; `npx` runs it without installing it.

1. Log in (once). This opens your browser; log in to Cloudflare yourself and
   allow access:

   ```
   npx wrangler@4.162.0 login
   ```

   Wrangler keeps the login in your Windows user profile, outside the
   repository.

2. Create the project (once):

   ```
   npx wrangler@4.162.0 pages project create flashback-chats --production-branch main
   ```

3. Deploy (every time):

   ```
   npx wrangler@4.162.0 pages deploy app/build/web --project-name flashback-chats --branch main
   ```

   It prints the address when it is done.

## Option B: in the Cloudflare dashboard (no command line)

1. Log in at dash.cloudflare.com.
2. **Workers & Pages** → **Create** (or **Create application**) → the
   **Pages** tab → **Upload assets** (Cloudflare renames these buttons from
   time to time; look for "Pages" and "upload").
3. Project name: `flashback-chats` → **Create project**.
4. Drag the folder `app/build/web` (the folder itself, with `index.html`
   inside) onto the upload area → **Deploy site**.
5. Later deploys: open the project → **Create deployment** → upload the
   folder again.

Either way, the file `_headers` inside `app/build/web` is uploaded with the
site, and Cloudflare sends its security headers (Content-Security-Policy and
the others) with every file.

## After the first deploy: settings to leave OFF

In the project, and for your account, keep these **off**:

- **Web Analytics** (Cloudflare's analytics script). The site must not load
  any script that is not its own; the Content-Security-Policy would block it
  anyway, and the end-to-end test would fail on it.
- Do not connect a Git repository for automatic builds: deploy the folder you
  built and tested.
- If you later add a custom domain, keep **Rocket Loader**, **Email Address
  Obfuscation**, **Zaraz** and any other feature that changes or injects
  scripts **off** for it.

## Check the deploy

1. On the PC:

   ```
   curl.exe -sI https://flashback-chats.pages.dev/
   ```

   The answer must contain `content-security-policy: default-src 'self'; …`,
   `referrer-policy: no-referrer` and `permissions-policy: camera=(), …`.

2. On the iPhone, in Safari, open https://flashback-chats.pages.dev and run the
   whole WhatsApp flow with a test chat. Check:
   - picking the `.zip` from the Files app;
   - the card, the bottom sheets;
   - **Share to story** opens the iPhone share sheet (Instagram Story, Save
     Image);
   - Share → **Add to Home Screen**, then open it from the home screen;
   - with **Airplane Mode** on after the page has loaded, the flow still
     works.

## Taking it down

Workers & Pages → flashback-chats → Settings → **Delete project**. The address
stops working at once.
