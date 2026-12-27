const $ = selector => document.querySelector(selector);
const menu = $('.burger');
function menuState(open) {
  menu.setAttribute('aria-expanded', String(open));
  $('#nav').classList.toggle('open', open);
}
menu.onclick = () => menuState(!$('#nav').classList.contains('open'));
document.addEventListener('click', e => { if (!menu.contains(e.target)) menuState(false); });
document.addEventListener('keydown', e => {
  if(e.key === 'Escape' && $('#nav').classList.contains('open')){
    menuState(false);
    menu.focus();
  }
});

const lights = [...document.querySelectorAll('.lights button')];
let chosen = 'night';
lights.forEach(button => {
  button.onclick = async () => {
    const key = button.dataset.key;
    chosen = key;
    let next = $('.scene[data-key="'+key+'"]');
    if (!next) {
      next = new Image();
      next.className = 'scene';
      next.alt = '';
      next.dataset.key = key;
      next.src = 'assets/'+key+'.webp';
      $('.scenes').insertBefore(next, $('.glow'));
    }
    try { await next.decode(); } catch { return; }
    if (chosen !== key) return;
    document.querySelectorAll('.scene').forEach(el => el.classList.toggle('active',el === next));
    lights.forEach(el => el.setAttribute('aria-pressed', String(el === button)));
    $('#time').textContent = button.title;
  };
});

const audio = $('audio');
const sound = $('.sound');
const video = $('video');
const dialog = $('dialog');
function reflectAudio(){
  sound.setAttribute('aria-pressed',String(!audio.paused));
  $('#sound-label').textContent = audio.paused ? 'Sound off' : 'Sound on';
}
audio.volume = .48;
audio.onplay = audio.onpause = reflectAudio;
sound.onclick = async () => {
  if(!audio.paused) return audio.pause();
  try { await audio.play(); } catch { reflectAudio(); }
};
document.querySelectorAll('[data-film]').forEach(button => {
  button.onclick = () => {
    const name = button.dataset.film;
    $('#film-title').textContent = name === 'Room' ? 'A little tour' : 'Family rooms';
    video.src = 'assets/'+name+'.mp4';
    dialog.showModal();
    video.play().catch(()=>{});
  };
});
$('#close').onclick = () => dialog.close();
dialog.onclick = event => { if(event.target === dialog) dialog.close(); };
dialog.onclose = () => { video.pause(); video.removeAttribute('src'); video.load(); };
document.addEventListener('visibilitychange', () => {
  if(document.hidden) { audio.pause(); video.pause(); }
});
const scenes = {window:'A chair facing a mountain lake at sunset',porch:'A wooden rocking chair on a sunlit porch',dock:'A quiet seat at the edge of a lake'};
const choices = document.querySelectorAll('[data-image]');
choices.forEach(choice => {
  choice.ontoggle = () => {
    if(!choice.open) return;
    choices.forEach(other => { if(other!==choice) other.open = false; });
    $('#story-image').src = 'assets/'+choice.dataset.image+'.webp';
    $('#story-image').alt = scenes[choice.dataset.image];
  };
});

const signup = $('#request');
signup.addEventListener('submit', async event => {
  event.preventDefault();
  const button = signup.querySelector('button');
  if (button.disabled) return;
  const status = $('#response');
  button.disabled = true;
  status.textContent = 'Sending your request…';
  try {
    const response = await fetch(signup.action, {
      method: 'POST', body: new URLSearchParams(new FormData(signup)),
      signal: AbortSignal.timeout(25000)
    });
    if (!response.ok || !(await response.json()).ok) throw new Error();
    signup.reset();
    signup.hidden = true;
    status.textContent = 'Thank you. Your request is on our list. If you’re invited, you’ll hear from TestFlight separately.';
  } catch {
    status.textContent = 'We couldn’t confirm your request. Please try again in a little while.';
  } finally {
    button.disabled = false;
  }
});
