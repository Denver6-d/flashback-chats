// Arabic browsers get the Arabic web manifest and page title
// ("فلاش باك"); everyone else keeps "Flashback Chats".
// No network call is made here: it only switches a link on this page.
(function () {
  var langs = navigator.languages && navigator.languages.length
      ? navigator.languages
      : [navigator.language || ''];
  if (String(langs[0] || '').toLowerCase().indexOf('ar') !== 0) return;
  var link = document.getElementById('manifest');
  if (link) link.setAttribute('href', 'manifest-ar.json');
  document.title = 'فلاش باك';
  document.documentElement.setAttribute('lang', 'ar');
  document.documentElement.setAttribute('dir', 'rtl');
})();
