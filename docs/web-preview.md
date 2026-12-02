# Previewing the website locally (Windows → iPhone on the same Wi-Fi)

This runs the built site on your Windows PC and opens it from your iPhone over
your home Wi-Fi. Nothing is uploaded anywhere: the iPhone talks only to your
PC, and your PC only serves the site's files (it has no other route and logs
nothing).

## 1. Build the site (on the PC)

From the repository folder, in PowerShell:

```
dart run tool/build_web.dart
```

It ends with `build_web: OK (app/build/web)`. Run it again after every
change.

## 2. Start the local server

The first time only, install the test tools (they include the small server):

```
cd e2e
npm ci
```

Then, every time:

```
cd e2e
node server.mjs 8080 --host 0.0.0.0
```

It prints `Serving … on http://0.0.0.0:8080/`. It sends the same security
headers as Cloudflare will (`app/web/_headers`). Leave the window open; press
**Ctrl+C** to stop it, and stop it when you are done.

The first time, Windows asks whether Node.js may use the network: allow it on
**Private networks** only.

## 3. Find the PC's address

In another PowerShell window:

```
ipconfig
```

Under your Wi-Fi adapter, note the **IPv4 Address**, for example
`192.168.1.23`.

## 4. Open it on the iPhone

The iPhone must be on the same Wi-Fi. In **Safari**, open:

```
http://192.168.1.23:8080/
```

(with your own address). On the PC itself, `http://localhost:8080/` works too.

## What is different on plain `http://`

Safari treats an `http://` address on the local network as **not secure**.
Some browser features are then switched off; on the real site (`https://`,
see `docs/deploy-cloudflare.md`) they work:

| Feature | On `http://192.168…` | On the real `https://` site |
|---|---|---|
| Picking the chat (Files app) | works | works |
| Analysis in the Web Worker | works | works |
| **"Share to story"** | the Web Share sheet is not available: the PNG is **downloaded** instead (Safari shows it under Downloads, in the Files app) | opens the iPhone share sheet (Instagram Story, WhatsApp Status, Save Image…) |
| "Copy the link" (unsupported-browser screen) | may not copy | works |
| Add to Home Screen | opens as a bookmark | opens as an app, full screen |

`http://localhost` on the PC itself counts as secure, so desktop Chrome can
show its own share dialog there.

**The real test is after the deploy, on `https://flashback-chats.pages.dev`**,
on the iPhone: share to story, add to home screen, and the whole flow.

## If something does not load

- Check that the server window still runs and shows no error.
- Check that the iPhone is on the same Wi-Fi, not on mobile data.
- Some routers isolate devices from each other ("AP isolation" or "guest
  network"); use the main network.
- After a rebuild, reload the page in Safari (the server sends
  `Cache-Control: no-cache`).
