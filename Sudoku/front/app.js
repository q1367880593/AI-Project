// 数独存档前端：卡片式展示，中英切换，完成状态与用时（存后端 status.json）
const grid = document.getElementById('grid');
const metaEl = document.getElementById('meta');
const qEl = document.getElementById('q');
const refreshBtn = document.getElementById('refresh');
const authorChipsEl = document.getElementById('authorChips');
const statusChipsEl = document.getElementById('statusChips');
const langSeg = document.getElementById('langSeg');
const sortSeg = document.getElementById('sortSeg');
const dialog = document.getElementById('solveDialog');
const solveTitle = document.getElementById('solveTitle');
const solveMin = document.getElementById('solveMin');
const solveSec = document.getElementById('solveSec');

let ROWS = [];
let authorFilter = '';
let statusFilter = '';   // '' | 'done' | 'todo'
let lang = 'cn';         // 'cn' | 'en'
let sortDir = 'asc';      // 'asc' 正序 | 'desc' 倒序
let query = '';
let solveDate = '';      // 当前待标记的日期

const esc = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const fmtTime = sec => `${Math.floor(sec / 60)}:${String(sec % 60).padStart(2, '0')}`;

function toast(msg) {
  const t = document.getElementById('toast');
  t.textContent = msg;
  t.classList.add('show');
  setTimeout(() => t.classList.remove('show'), 2600);
}

function render() {
  const q = query.trim().toLowerCase();
  const ordered = sortDir === 'desc' ? [...ROWS].reverse() : ROWS;
  const rows = ordered.filter(r => {
    if (authorFilter && r.author !== authorFilter) return false;
    if (statusFilter === 'done' && !r.done) return false;
    if (statusFilter === 'todo' && r.done) return false;
    if (q && !(r.date + ' ' + r.author + ' ' + r.title + ' ' + r.theme + ' ' + r.rules_en + ' ' + r.rules_cn).toLowerCase().includes(q)) return false;
    return true;
  });
  if (!rows.length) {
    grid.innerHTML = '<div class="empty">没有匹配的题目</div>';
    return;
  }
  grid.innerHTML = rows.map((r, i) => {
    const [y, m, d] = r.date.split('/');
    const rules = lang === 'cn'
      ? (r.rules_cn ? esc(r.rules_cn) : '<span class="pending">（待翻译）</span>')
      : esc(r.rules_en);
    const stamp = r.done
      ? `<div class="stamp-wrap"><button class="stamp done" data-date="${esc(r.date)}" title="已完成，点击取消">已解</button>${r.time_sec > 0 ? `<div class="stime">${fmtTime(r.time_sec)}</div>` : ''}</div>`
      : `<div class="stamp-wrap"><button class="stamp" data-date="${esc(r.date)}" title="标记为已完成">未解</button></div>`;
    return `
      <article class="card" style="animation-delay:${Math.min(i, 20) * 22}ms">
        <div class="card-head">
          <div class="date">
            <span class="d">${esc(d)}</span>
            <span class="ym">${esc(y)}.${esc(m)}</span>
          </div>
          ${stamp}
        </div>
        <h2>${r.link ? `<a href="${esc(r.link)}" target="_blank" rel="noopener">${esc(r.title)}</a>` : esc(r.title)}</h2>
        ${r.theme ? `<div class="theme">${esc(r.theme)}</div>` : ''}
        <div class="card-body">
          <div class="rules">${rules}</div>
          ${r.img ? `<img class="thumb" loading="lazy" src="${esc(r.img)}" alt="${esc(r.title)}">` : ''}
        </div>
        <div class="card-foot">
          <span class="author">${esc(r.author)}</span>
          ${r.link ? `<a class="ext" href="${esc(r.link)}" target="_blank" rel="noopener">SudokuPad ↗</a>` : ''}
        </div>
      </article>`;
  }).join('');
}

function renderChips() {
  const authors = [...new Set(ROWS.map(r => r.author))];
  authorChipsEl.innerHTML = [{ n: '', l: '全部' }, ...authors.map(a => ({ n: a, l: a }))]
    .map(c => `<span class="chip${authorFilter === c.n ? ' active' : ''}" data-type="author" data-value="${esc(c.n)}">${esc(c.l)}</span>`).join('');
  const total = ROWS.length, cnt = ROWS.filter(r => r.done).length;
  statusChipsEl.innerHTML = [
    { n: '', l: `全部 ${total}` },
    { n: 'done', l: `已解 ${cnt}` },
    { n: 'todo', l: `未解 ${total - cnt}` },
  ].map(c => `<span class="chip${statusFilter === c.n ? ' active' : ''}" data-type="status" data-value="${esc(c.n)}">${esc(c.l)}</span>`).join('');
}

async function loadData() {
  const [metaRes, puzzleRes] = await Promise.all([fetch('/api/meta'), fetch('/api/puzzles')]);
  const meta = await metaRes.json();
  ROWS = await puzzleRes.json();
  metaEl.textContent = `共 ${meta.total} 题 · ${meta.min_date} — ${meta.max_date}`;
  renderChips();
  render();
}

async function refresh() {
  refreshBtn.disabled = true;
  refreshBtn.textContent = '刷新中…';
  try {
    const r = await (await fetch('/api/refresh', { method: 'POST' })).json();
    if (r.error) { toast('刷新失败：' + r.error); return; }
    await loadData();
    toast(`已更新：共 ${r.total} 题${r.untranslated?.length ? `，${r.untranslated.length} 题待翻译` : ''}`);
  } catch (e) {
    toast('刷新失败：' + e.message);
  } finally {
    refreshBtn.disabled = false;
    refreshBtn.textContent = '刷新';
  }
}

async function setStatus(date, done, timeSec) {
  try {
    await fetch('/api/status', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ date, done, time_sec: timeSec }),
    });
    const row = ROWS.find(r => r.date === date);
    if (row) { row.done = done; row.time_sec = timeSec; }
    renderChips();
    render();
  } catch (e) {
    toast('保存失败：' + e.message);
  }
}

function openSolveDialog(date) {
  solveDate = date;
  const row = ROWS.find(r => r.date === date);
  solveTitle.textContent = row ? `${date} · ${row.title}` : date;
  solveMin.value = 0;
  solveSec.value = 0;
  dialog.style.display = 'flex';
  setTimeout(() => solveMin.focus(), 50);
}

qEl.addEventListener('input', e => { query = e.target.value; render(); });
langSeg.addEventListener('click', e => {
  const btn = e.target.closest('button[data-lang]');
  if (!btn || btn.classList.contains('active')) return;  // 已是当前语言则不刷新
  lang = btn.dataset.lang;
  langSeg.querySelectorAll('button').forEach(b => b.classList.toggle('active', b === btn));
  render();
});
sortSeg.addEventListener('click', e => {
  const btn = e.target.closest('button[data-sort]');
  if (!btn || btn.classList.contains('active')) return;  // 已是当前排序则不刷新
  sortDir = btn.dataset.sort;
  sortSeg.querySelectorAll('button').forEach(b => b.classList.toggle('active', b === btn));
  render();
});
authorChipsEl.addEventListener('click', e => {
  const chip = e.target.closest('.chip');
  if (!chip || chip.classList.contains('active')) return;  // 已是当前筛选则不刷新
  authorFilter = chip.dataset.value;
  authorChipsEl.querySelectorAll('.chip').forEach(x => x.classList.toggle('active', x === chip));
  render();
});
statusChipsEl.addEventListener('click', e => {
  const chip = e.target.closest('.chip');
  if (!chip || chip.classList.contains('active')) return;  // 已是当前筛选则不刷新
  statusFilter = chip.dataset.value;
  statusChipsEl.querySelectorAll('.chip').forEach(x => x.classList.toggle('active', x === chip));
  render();
});
grid.addEventListener('click', e => {
  const stamp = e.target.closest('.stamp');
  if (stamp) {
    const date = stamp.dataset.date;
    const row = ROWS.find(r => r.date === date);
    row && row.done ? setStatus(date, false, 0) : openSolveDialog(date);
    return;
  }
  const img = e.target.closest('.thumb');
  if (img) {
    const lb = document.getElementById('lightbox');
    document.getElementById('lightbox-img').src = img.src;
    lb.style.display = 'flex';
  }
});
// 完成对话框
document.getElementById('solveOk').addEventListener('click', () => {
  const sec = Math.max(0, +solveMin.value) * 60 + Math.min(59, Math.max(0, +solveSec.value));
  setStatus(solveDate, true, sec);
  dialog.style.display = 'none';
});
document.getElementById('solveCancel').addEventListener('click', () => { dialog.style.display = 'none'; });
dialog.addEventListener('click', e => { if (e.target === dialog) dialog.style.display = 'none'; });
document.addEventListener('keydown', e => {
  if (e.key === 'Escape') dialog.style.display = 'none';
  if (e.key === 'Enter' && dialog.style.display === 'flex') document.getElementById('solveOk').click();
});
document.getElementById('lightbox').addEventListener('click', () => {
  document.getElementById('lightbox').style.display = 'none';
});
refreshBtn.addEventListener('click', refresh);

// 页面加载时拉取数据
loadData().catch(e => toast('加载失败：' + e.message));
