// Removes the loading icon (#splash in index.html) once Flutter has drawn
// its first frame. Nothing else: no network, no storage.
(function () {
  window.addEventListener('flutter-first-frame', function () {
    var splash = document.getElementById('splash');
    if (!splash) return;
    splash.classList.add('gone');
    setTimeout(function () { splash.remove(); }, 250);
  }, { once: true });
})();
