// Click-to-load players of the media processor (jekyll-spaceship): a
// button showing the video's thumbnail is replaced with the player kept in
// the <template> after it. Without this script the button does nothing and
// the link in the <noscript> after it leads to the video.
(() => {
  'use strict';

  document.addEventListener('click', (event) => {
    const target = event.target;
    const button = target && target.closest ? target.closest('button[data-spaceship-facade]') : null;
    const template = button && button.nextElementSibling;
    if (!template || template.tagName !== 'TEMPLATE') return;

    const player = template.content.firstElementChild;
    if (!player) return;
    button.replaceWith(player);
    template.remove();
    player.focus();
  });
})();
