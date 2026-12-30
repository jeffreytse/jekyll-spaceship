// The `more` and `infinite` styles of {% pagination %} (jekyll-spaceship):
// the page links become a "Load more" button that appends the next page's
// items in place. Without this script the links work as they are.
(() => {
  'use strict';

  const start = () => {
    const navs = document.querySelectorAll('nav[data-paginate-style]');
    const list = document.querySelector('[data-paginate-items]');
    if (!navs.length || !list || !window.fetch || !window.DOMParser || !window.URL) return;
    // with several navigations of the list, the last one gets the button
    enhance(navs[navs.length - 1], list);
  };

  // Only links of the page's own site are followed
  const sameOrigin = (link) => {
    if (!link) return null;
    const url = new URL(link.getAttribute('href'), location.href);
    return url.origin === location.origin ? url : null;
  };

  const lastNav = (doc) => {
    const navs = doc.querySelectorAll('nav[data-paginate-style]');
    return navs[navs.length - 1] || null;
  };

  const enhance = (nav, list) => {
    const nextUrl = () => sameOrigin(nav.querySelector('a[rel~="next"]'));
    if (!nextUrl()) return;

    const data = (name) => nav.getAttribute('data-paginate-' + name) || '';
    const prefix = nav.className.split(/\s+/)[0] || 'pagination';
    const label = data('button');
    let pages = nav.querySelector(':scope > ul');

    const box = document.createElement('div');
    box.className = prefix + '-more';
    const button = document.createElement('button');
    button.type = 'button';
    button.className = prefix + '-more-button';
    button.textContent = label;
    // a polite live region, in the page before anything is said in it
    const status = document.createElement('p');
    status.className = prefix + '-status';
    status.setAttribute('role', 'status');
    box.append(button, status);
    nav.append(box);
    if (pages) pages.hidden = true;

    let busy = false;
    let auto = 0;
    let observer = null;

    const say = (values) => data('loaded').replace(/:(count|shown|total)\b/g, (_, key) => values[key]);

    const done = () => {
      busy = false;
      list.removeAttribute('aria-busy');
      button.textContent = label;
    };

    const stopAuto = () => {
      auto = 0;
      if (observer) observer.disconnect();
    };

    // The next page, read as HTML: its items (the children of its
    // [data-paginate-items]) are copied in, and its page links replace
    // these, so the next "next" is its own
    const load = (byUser) => {
      const url = nextUrl();
      if (busy || !url) return;
      busy = true;
      list.setAttribute('aria-busy', 'true');
      button.textContent = data('loading');

      fetch(url.href, { credentials: 'same-origin', headers: { Accept: 'text/html' } })
        .then((response) => {
          if (!response.ok || new URL(response.url || url.href).origin !== location.origin) {
            throw new Error('cannot load ' + url.href);
          }
          return response.text();
        })
        .then((text) => {
          const doc = new DOMParser().parseFromString(text, 'text/html');
          const items = doc.querySelector('[data-paginate-items]');
          if (!items) throw new Error('no [data-paginate-items] in ' + url.href);
          items.querySelectorAll('script').forEach((script) => script.remove());
          const added = Array.from(items.children, (item) => list.appendChild(document.importNode(item, true)));

          const next = lastNav(doc);
          const links = next && next.querySelector(':scope > ul');
          if (links && pages) {
            const copy = document.importNode(links, true);
            copy.hidden = true;
            pages.replaceWith(copy);
            pages = copy;
          } else if (pages) {
            pages.querySelectorAll('a[rel~="next"]').forEach((link) => link.removeAttribute('rel'));
          }
          nav.setAttribute('data-paginate-shown', next ? next.getAttribute('data-paginate-shown') || '' : data('total'));

          // a real page: reload and bookmarks land on it, and Back leaves
          // the list as it does after any change made in place
          history.replaceState(history.state, '', url.href);
          done();
          status.textContent = say({ count: added.length, shown: data('shown'), total: data('total') });

          const focused = document.activeElement === button;
          const more = nextUrl() !== null;
          if (!more) {
            stopAuto();
            button.remove();
          }
          // focus follows the reader's own action, never a scroll
          if (added[0] && (byUser || (focused && !more))) {
            added[0].setAttribute('tabindex', '-1');
            added[0].focus();
          }
          if (more && observer && auto > 0) {
            // the button may still be in view
            observer.unobserve(button);
            observer.observe(button);
          }
        })
        .catch(() => {
          done();
          if (byUser) {
            location.assign(url.href);
          } else {
            stopAuto();
          }
        });
    };

    button.addEventListener('click', () => load(true));

    if (nav.getAttribute('data-paginate-style') === 'infinite' && 'IntersectionObserver' in window) {
      auto = Number(data('loads')) || 0;
      if (auto > 0) {
        observer = new IntersectionObserver((entries) => {
          if (busy || auto <= 0 || !entries.some((entry) => entry.isIntersecting)) return;
          auto -= 1;
          // after the last one, the button stays: the footer can be reached
          if (auto <= 0) observer.disconnect();
          load(false);
        }, { rootMargin: '0px 0px 200px 0px' });
        observer.observe(button);
      }
    }
  };

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', start);
  } else {
    start();
  }
})();
