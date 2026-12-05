// Copy buttons: a button carrying data-cedar-copy puts that text on the
// clipboard and says so for two seconds. Where the browser refuses (an older
// browser, a page not served securely), the text is copied from a hidden
// field instead, and the button says when even that fails.
document.addEventListener('click', function (event) {
  var button = event.target.closest && event.target.closest('[data-cedar-copy]');
  if (!button) return;
  var text = button.getAttribute('data-cedar-copy');
  var say = function (label) {
    if (!button.dataset.cedarCopyLabel) button.dataset.cedarCopyLabel = button.textContent;
    button.textContent = label;
    setTimeout(function () { button.textContent = button.dataset.cedarCopyLabel; }, 2000);
  };
  var byHand = function () {
    var area = document.createElement('textarea');
    area.value = text;
    area.setAttribute('readonly', '');
    area.className = 'cedar-copy-buffer';
    document.body.appendChild(area);
    area.select();
    var copied = false;
    try { copied = document.execCommand('copy'); } catch (e) { copied = false; }
    document.body.removeChild(area);
    say(copied ? 'Copied' : 'Copying was refused: select the question instead');
  };
  if (navigator.clipboard && window.isSecureContext) {
    navigator.clipboard.writeText(text).then(function () { say('Copied'); }, byHand);
  } else {
    byHand();
  }
});
