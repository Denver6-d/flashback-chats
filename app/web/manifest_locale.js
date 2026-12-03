// The page is Arabic for everyone, whatever the browser's language. Only a
// visitor who switched the site to English before gets the English web
// manifest and names. The choice is stored by
// app/lib/platform/language/language_store_web.dart.
// No network call is made here: it only changes this page.
(function () {
  var language = null;
  try {
    language = window.localStorage.getItem('flashback.language');
  } catch (e) { /* storage is switched off in this browser */ }
  if (language !== 'en') return;
  var link = document.getElementById('manifest');
  if (link) link.setAttribute('href', 'manifest.json');
  var app = document.querySelector('meta[name="apple-mobile-web-app-title"]');
  if (app) app.setAttribute('content', 'Flashback Chats');
  document.title = 'Flashback Chats';
  document.documentElement.setAttribute('lang', 'en');
})();
