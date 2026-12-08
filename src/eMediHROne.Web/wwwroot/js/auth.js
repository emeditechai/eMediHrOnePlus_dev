// Sign-in pages (as in ecare360plus): background slideshow, show / hide password, Caps Lock hint, remember e-mail, busy button.
(function () {
  // background: cross-fade to the next image every 7 s; paused while the tab is hidden. Each image brings its own panel
  // set (People / Time / Payroll) and lights up the matching module tile on the card.
  const slides = document.querySelectorAll('.auth-slide');
  const sets = document.querySelectorAll('.hd-set');
  const tiles = document.querySelectorAll('.auth-login .al-mod');
  const show = (n) => {
    sets.forEach((s, k) => s.classList.toggle('on', k === n % sets.length));
    tiles.forEach((t, k) => t.classList.toggle('is-on', k === n % tiles.length));
  };
  show(0);
  if (slides.length > 1) {
    let i = 0, timer = null;
    const next = () => { slides[i].classList.remove('on'); i = (i + 1) % slides.length; slides[i].classList.add('on'); show(i); };
    const start = () => { if (!timer) timer = setInterval(next, 7000); };
    const stop = () => { clearInterval(timer); timer = null; };
    document.addEventListener('visibilitychange', () => (document.hidden ? stop() : start()));
    start();
  }

  const form = document.getElementById('loginForm');
  if (!form) return;
  const email = form.querySelector('input[name="Email"]');
  const pw = document.getElementById('passwordInput');
  const remember = document.getElementById('rememberMe');

  // show / hide password
  document.getElementById('eyeBtn')?.addEventListener('click', () => {
    const show = pw.type === 'password';
    pw.type = show ? 'text' : 'password';
    document.getElementById('eyeIcon').className = show ? 'bi bi-eye-slash' : 'bi bi-eye';
    const b = document.getElementById('eyeBtn');
    b.title = b.ariaLabel = show ? 'Hide password' : 'Show password';
    pw.focus();
  });

  // Caps Lock hint
  const warn = document.getElementById('capsWarn');
  const caps = (e) => { if (e.getModifierState) warn.hidden = !e.getModifierState('CapsLock'); };
  pw.addEventListener('keydown', caps);
  pw.addEventListener('keyup', caps);
  pw.addEventListener('blur', () => { warn.hidden = true; });

  // "Remember me": only the e-mail is kept, in this browser
  const KEY = 'hr.rememberedEmail';
  let saved = null;
  try { saved = localStorage.getItem(KEY); } catch { /* storage blocked */ }
  if (saved && !email.value) { email.value = saved; remember.checked = true; pw.focus(); }
  remember.addEventListener('change', () => {
    if (remember.checked) return;
    try { localStorage.removeItem(KEY); } catch { /* storage blocked */ }
  });

  // empty validation summary takes no space
  const sum = document.querySelector('.ar-summary');
  if (sum && !(sum.querySelector('li') && sum.textContent.trim())) sum.style.display = 'none';

  form.addEventListener('submit', (e) => {
    if (!email.value.trim() || !pw.value) { e.preventDefault(); (email.value.trim() ? pw : email).focus(); return; }
    try { remember.checked ? localStorage.setItem(KEY, email.value.trim()) : localStorage.removeItem(KEY); } catch { /* storage blocked */ }
    const b = document.getElementById('signInBtn');
    setTimeout(() => { b.disabled = true; b.innerHTML = '<span class="spinner-border spinner-border-sm me-2"></span>Signing in...'; }, 0);
  });
})();
