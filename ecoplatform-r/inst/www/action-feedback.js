(function () {
  'use strict';
  var pending = false;

  function buttonFor(id) {
    if (!id) return null;
    var el = document.getElementById(id);
    if (el && el.tagName === 'BUTTON') return el;
    el = document.getElementById(id + '_button');
    return el && el.tagName === 'BUTTON' ? el : null;
  }

  function regionFor(source, id) {
    var main = source.closest('.workspace-main');
    if (!main) return null;
    if (/-(register|init_config)$/.test(id)) return main.querySelector('.upload-card');
    if (/-(save|detect|inspect)$/.test(id)) return main.querySelector('.reading-configuration .action-row, .reading-configuration');
    if (/-(remove|confirm_remove|restore|undo_remove)$/.test(id)) return main.querySelector('.selection-card');
    if (/-cleaning-/.test(id)) return main.querySelector('.cleaning-workspace, [id$="cleaning-root"]');
    return main.querySelector('.tab-pane.active .guided-review-editor, .tab-pane.active .surface');
  }

  function render(source) {
    var notice = source.querySelector('.alert');
    var copy = source._feedbackCopy;
    var previousButton = source._feedbackButton;
    function unlinkButton() {
      if (!previousButton || !copy) return;
      var ids = (previousButton.getAttribute('aria-describedby') || '').split(/\s+/).filter(function (id) {
        return id && id !== copy.id;
      });
      if (ids.length) previousButton.setAttribute('aria-describedby', ids.join(' '));
      else previousButton.removeAttribute('aria-describedby');
    }
    if (!notice) {
      unlinkButton();
      if (copy) copy.remove();
      source._feedbackCopy = null;
      source._feedbackButton = null;
      return;
    }
    var id = notice.dataset.feedbackFor || '';
    var button = buttonFor(id);
    if (previousButton !== button) unlinkButton();
    source._feedbackButton = button;
    var destination;
    if (button) {
      destination = button.parentElement;
      if (!destination.classList.contains('action-feedback-row')) {
        var row = document.createElement('div');
        row.className = 'action-feedback-row';
        destination.insertBefore(row, button);
        row.appendChild(button);
        destination = row;
      }
    } else {
      destination = regionFor(source, id);
    }
    if (!destination) return;
    if (!copy || source._feedbackMarkup !== notice.outerHTML) {
      if (copy) copy.remove();
      copy = notice.cloneNode(true);
      copy.classList.add('action-feedback-message');
      copy.id = source.id + '-inline';
      source._feedbackCopy = copy;
      source._feedbackMarkup = notice.outerHTML;
    }
    if (copy.parentElement !== destination) destination.appendChild(copy);
    if (button) {
      var descriptions = (button.getAttribute('aria-describedby') || '').split(/\s+/).filter(Boolean);
      if (descriptions.indexOf(copy.id) < 0) {
        descriptions.push(copy.id);
        button.setAttribute('aria-describedby', descriptions.join(' '));
      }
    }
    // Hide only after a local destination is available; no duplicate live region.
    source.hidden = true;
    source.setAttribute('aria-hidden', 'true');
  }

  function refresh() {
    pending = false;
    document.querySelectorAll('.action-feedback-source').forEach(render);
    document.querySelectorAll('.action-feedback-row:empty').forEach(function (row) { row.remove(); });
  }
  function schedule() {
    if (pending) return;
    pending = true;
    queueMicrotask(refresh);
  }
  function start() {
    new MutationObserver(schedule).observe(document.body, { childList: true, subtree: true });
    refresh();
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start);
  else start();
})();
