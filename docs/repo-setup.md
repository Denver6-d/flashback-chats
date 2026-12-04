# The repository's page on GitHub

Suggested description, website and topics for
`github.com/Denver6-d/flashback-chats`, as commands for you to run. Nothing
here has been run. They need the GitHub command-line tool `gh`, logged in as
the owner of the repository (`gh auth status`). Commands are for PowerShell.

## Description and website

```
gh repo edit Denver6-d/flashback-chats `
  --description "Wrapped-style stats for one WhatsApp or Instagram chat, on one shareable card. Flutter app for Android and the web; everything is analysed on your device." `
  --homepage "https://flashback-chats.pages.dev"
```

A shorter description, if you prefer one:

```
gh repo edit Denver6-d/flashback-chats `
  --description "The story of one chat, in numbers. Analysed on your device, never uploaded."
```

## Topics

GitHub allows up to 20; these are 14.

```
gh repo edit Denver6-d/flashback-chats `
  --add-topic flutter `
  --add-topic dart `
  --add-topic android `
  --add-topic flutter-web `
  --add-topic web-worker `
  --add-topic privacy `
  --add-topic on-device `
  --add-topic whatsapp `
  --add-topic instagram `
  --add-topic chat-analysis `
  --add-topic arabic `
  --add-topic rtl `
  --add-topic playwright `
  --add-topic cloudflare-pages
```

To remove one later: `gh repo edit Denver6-d/flashback-chats --remove-topic NAME`.

## Check the result

```
gh repo view Denver6-d/flashback-chats --json description,homepageUrl,repositoryTopics
```

## Other things on the page (in the browser, your choice)

- **Social preview** (Settings → General → Social preview): an image shown
  when the link is shared. `docs/media/desktop-home.png` or a card from
  `docs/media/` fits; GitHub recommends 1280 x 640.
- **About → Releases / Packages / Deployments**: untick what you do not use,
  so the side of the page is not empty boxes.
- **Licence**: there is none yet. Without one, others may read the code but
  have no permission to reuse it. That is your decision to make.
