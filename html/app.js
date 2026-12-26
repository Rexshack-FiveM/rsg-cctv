// The camera pages: the owner's cameras, the police page, and what is written over the picture. The server decides everything.
const app = document.getElementById('app')
const viewBox = document.getElementById('view')
const placeBox = document.getElementById('place')
const S = { labels: {}, lang: 'en', mode: 'mine', data: null, tab: 'cams', text: '', found: '', evidence: null, seen: null, near: null, nearFor: null, naming: null, confirm: null, why: '', whyFor: null, matches: {}, busy: false }

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null || v === false) continue
    if (k === 'class') el.className = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-')) el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids.flat(Infinity)) if (kid !== null && kid !== undefined && kid !== false) el.append(kid)
  return el
}

const NS = 'http://www.w3.org/2000/svg'
const PATHS = { camera: 'M3 7l13-3 2 6-13 4zM18 7l3 1-1 3-2-1M8 13v4H3M3 14v6', close: 'M6 6l12 12M18 6L6 18' }
function icon(name) {
  const svg = document.createElementNS(NS, 'svg')
  svg.setAttribute('viewBox', '0 0 24 24')
  svg.setAttribute('aria-hidden', 'true')
  const path = document.createElementNS(NS, 'path')
  path.setAttribute('d', PATHS[name])
  svg.append(path)
  return svg
}

const list = (x) => (Array.isArray(x) ? x : []) // an empty Lua table can arrive as an object
const has = (key) => S.labels[key] !== undefined
const t = (key, ...args) => args.reduce((text, a) => text.replace('%s', () => a), S.labels[key] ?? key)
const money = (n) => '$' + Number(n || 0).toLocaleString('en-US')
const locale = () => { try { return Intl.getCanonicalLocales(S.lang)[0] } catch { return 'en' } }
const day = (s) => new Date(s * 1000).toLocaleString(locale(), { weekday: 'short', day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' })

async function post(name, data = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(data) })
    return (await res.json()) || { ok: false, err: 'err_generic' }
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}

function toast(text, good) {
  app.querySelector('.toast')?.remove()
  const el = h('div', { class: good ? 'toast good' : 'toast', role: 'alert' }, text)
  app.append(el)
  setTimeout(() => el.remove(), 4500)
}

// One request at a time. Returns the answer, or null after showing what went wrong.
async function ask(name, data) {
  if (S.busy) return null
  S.busy = true
  draw()
  const res = await post(name, data)
  S.busy = false
  if (!res.ok) { draw(); toast(t(res.err || 'err_generic', res.arg)); return null }
  return res
}
// Changes that answer with the page as it is now.
async function change(name, data) {
  const res = await ask(name, data)
  if (!res) return
  Object.assign(S, { data: res, naming: null, confirm: null, near: null, nearFor: null, whyFor: null, why: '' })
  draw()
  toast(t('done'), true)
}

const typing = { onfocus: () => post('typing', { on: true }), onblur: () => post('typing', { on: false }) }
const button = (cls, text, onclick, disabled) => h('button', { class: ('btn ' + cls).trim(), onclick, disabled: disabled || S.busy }, text)
const watch = (id) => { if (!S.busy) post('watch', { id }) }
// Asks once more before something is taken down.
function sure(id, cls, text, run) {
  return S.confirm === id ? button('stop', t('confirm'), run) : button(cls, text, () => { S.confirm = id; draw() })
}

const state = (c) => (c.works ? h('span', { class: 'chip good' }, t('cam_live')) : h('span', { class: 'chip bad' }, t(c.broken ? 'cam_broken' : 'cam_dark')))
const camRow = (c, ...more) => h('div', { class: 'cam' }, h('span', { class: 'name' }, c.name), state(c), button('go', t('watch'), () => watch(c.id), !c.works), more)

/* evidence */
const kinds = (r) => list(r.kinds).map((k) => (has('kind_' + k) ? t('kind_' + k) : k)).join(', ')
function clothes(r) {
  const c = r.clothes || {}
  const piece = (part, none) => (Array.isArray(c[part]) && c[part][0] !== none ? `${t('part_' + part)} ${c[part][0]}-${c[part][1]}` : null)
  return [piece('hat', -1), piece('glasses', -1), piece('mask', 0), piece('torso'), piece('legs'), piece('shoes'), piece('bag', 0)].filter(Boolean).join(', ')
}
function entry(r, police) {
  const facts = [[t('ev_cameras'), list(r.cams).join(', ')], [t('ev_person'), r.sex === undefined ? null : t(r.sex === 1 ? 'sex_1' : 'sex_0')], [t('ev_clothes'), clothes(r)],
    [t('ev_weapon'), r.weapon ? r.weapon.replace(/^weapon_/, '').replace(/_/g, ' ') : null],
    [t('ev_car'), r.plate ? [r.plate, r.car, r.carAt ? t('ev_car_at', r.carAt) : null].filter(Boolean).join(', ') : null]]
  const m = S.matches[r.id]
  return h('div', { class: 'card' },
    h('div', { class: 'top' }, h('div', { class: 'name' }, kinds(r), h('small', {}, `${r.label} · ${day(r.at)}`)),
      r.name ? h('span', { class: 'chip good' }, r.name) : h('span', { class: 'chip bad' }, t(r.covered ? 'ev_covered' : 'ev_unknown'))),
    h('dl', { class: 'facts' }, facts.filter(([, v]) => v).map(([k, v]) => [h('dt', {}, k), h('dd', {}, v)])),
    police ? h('div', { class: 'acts' }, S.nearFor === 'ev' + r.id
      ? (list(S.near).length ? list(S.near).map((p) => button('', p.name, () => compare(r, p.id))) : h('span', { class: 'empty' }, t('nobody')))
      : button('', t('compare'), () => nearby('ev' + r.id)), m ? h('span', {}, m) : null) : null)
}
async function nearby(key) {
  const res = await ask('people')
  if (!res) return
  Object.assign(S, { near: list(res.near), nearFor: key })
  draw()
}
async function compare(r, target) {
  const res = await ask('compare', { id: r.id, target })
  if (!res) return
  S.matches[r.id] = t('compare_result', res.name, res.same, res.total) + (res.sex ? '' : ' ' + t('compare_sex'))
  S.near = S.nearFor = null
  draw()
}
function pager(r, go) {
  return r.page > 1 || r.more ? h('div', { class: 'pager' }, button('', t('newer'), () => go(r.page - 1), r.page <= 1), h('span', {}, String(r.page)), button('', t('older'), () => go(r.page + 1), !r.more)) : null
}

/* the owner's page */
async function loadSeen(key, page) {
  const res = await ask('seen', { key, page })
  if (res) S.seen = Object.assign(res, { key })
  draw()
}
function ownCam(c) {
  if (S.naming === c.id) {
    const input = h('input', { type: 'text', maxLength: 30, value: c.name, 'aria-label': t('rename'), ...typing, onkeydown: (e) => { if (e.key === 'Enter') change('rename', { id: c.id, name: input.value }) } })
    return h('div', { class: 'cam' }, input, button('go', t('save'), () => change('rename', { id: c.id, name: input.value })), button('', t('cancel'), () => { S.naming = null; draw() }))
  }
  return camRow(c, c.broken ? button('', t('repair', money(S.data.repair)), () => change('repair', { id: c.id })) : null,
    button('', t('rename'), () => { S.naming = c.id; draw() }), sure('rm' + c.id, '', t('remove'), () => change('remove', { id: c.id })))
}
function sitePage(s) {
  if (S.seen && S.seen.key === s.key) {
    return h('div', { class: 'card' }, h('div', { class: 'top' }, h('div', { class: 'name' }, `${s.label}: ${t('recordings')}`), button('', t('back'), () => { S.seen = null; draw() })),
      list(S.seen.rows).length ? list(S.seen.rows).map((r) => entry(r, false)) : h('p', { class: 'empty' }, t('no_evidence', S.data.days)), pager(S.seen, (n) => loadSeen(s.key, n)))
  }
  const people = list(s.people)
  return h('div', { class: 'card' },
    h('div', { class: 'top' }, h('div', { class: 'name' }, s.label, s.mine ? null : h('small', {}, t('guest'))), button('', t('recordings'), () => loadSeen(s.key, 1))),
    list(s.cams).map((c) => (s.mine ? ownCam(c) : camRow(c))),
    s.warrant ? h('p', { class: 'help', style: 'margin:12px 0 0' }, '! ' + t('warrant_note', s.warrant.by, day(s.warrant.till), s.warrant.why)) : null,
    s.mine ? h('div', { class: 'people' },
      h('div', { class: 'person' }, h('span', {}, t('police_access'), h('small', {}, t(s.share ? 'police_on' : 'police_off'))), button('', t(s.share ? 'turn_off' : 'turn_on'), () => change('share', { key: s.key, on: !s.share }))),
      h('div', { class: 'person' }, h('span', {}, t('may_watch'), h('small', {}, `${people.length} / ${S.data.max}`)), S.nearFor === s.key ? null : button('', t('add_person'), () => nearby(s.key), people.length >= S.data.max)),
      S.nearFor === s.key ? h('div', { class: 'acts', style: 'margin:4px 0' }, list(S.near).length ? S.near.map((p) => button('', p.name, () => change('invite', { key: s.key, target: p.id }))) : h('span', { class: 'empty' }, t('nobody'))) : null,
      people.map((p) => h('div', { class: 'person' }, h('span', {}, p.name), sure('p' + s.key + p.cid, '', t('remove_person'), () => change('revoke', { key: s.key, cid: p.cid }))))) : null)
}
function minePage() {
  const sites = list(S.data.sites)
  return sites.length ? sites.map(sitePage) : h('p', { class: 'empty' }, t('no_cameras'))
}

/* the police page */
const match = (s) => s.label.toLowerCase().includes(S.text.toLowerCase())
function publicPage() {
  const results = h('div')
  const fill = () => {
    const found = list(S.data.public).filter(match)
    results.replaceChildren(...(found.length ? found.map((s) => h('div', { class: 'card' }, h('div', { class: 'top' }, h('div', { class: 'name' }, s.label)), list(s.cams).map((c) => camRow(c)))) : [h('p', { class: 'empty' }, t('nothing_found'))]))
  }
  const input = h('input', { type: 'text', maxLength: 40, value: S.text, placeholder: t('search_place'), 'aria-label': t('search_place'), ...typing, oninput: () => { S.text = input.value; fill() } })
  fill()
  return [h('div', { class: 'bar' }, input, button('', t('refresh'), refresh)), results]
}
async function refresh() {
  const res = await ask(S.mode)
  if (res) S.data = res
  draw()
}
async function loadEvidence(page) {
  const res = await ask('evidence', { page, text: S.found })
  if (res) S.evidence = res
  draw()
}
function evidencePage() {
  const input = h('input', { type: 'text', maxLength: 40, value: S.found, placeholder: t('search_evidence'), 'aria-label': t('search_evidence'), ...typing, oninput: () => { S.found = input.value }, onkeydown: (e) => { if (e.key === 'Enter') loadEvidence(1) } })
  const r = S.evidence
  return [h('p', { class: 'help' }, t('evidence_help', S.data.days)), h('div', { class: 'bar' }, input, button('', t('search'), () => loadEvidence(1))),
    r ? (list(r.rows).length ? [list(r.rows).map((x) => entry(x, true)), pager(r, loadEvidence)] : h('p', { class: 'empty' }, t('nothing_found'))) : null]
}
function privatePage() {
  const sites = list(S.data.private)
  return [h('p', { class: 'help' }, t('private_help', S.data.metres)), sites.length ? sites.map((s) => h('div', { class: 'card' },
    h('div', { class: 'top' }, h('div', { class: 'name' }, s.label, h('small', {}, s.open ? (s.share ? t('open_share') : t('open_warrant', day(s.till), s.why)) : t('closed_site', s.count))),
      s.open || S.whyFor === s.key ? null : button('', t('warrant'), () => { S.whyFor = s.key; S.why = ''; draw() }, !S.data.warrants)),
    list(s.cams).map((c) => camRow(c)),
    !s.open && !S.data.warrants ? h('small', {}, t('err_rank')) : null,
    S.whyFor === s.key ? whyBox(s) : null)) : h('p', { class: 'empty' }, t('no_private'))]
}
function whyBox(s) {
  const input = h('input', { type: 'text', maxLength: 120, value: S.why, placeholder: t('warrant_why'), 'aria-label': t('warrant_why'), ...typing, oninput: () => { S.why = input.value } })
  return h('div', { class: 'bar', style: 'margin:12px 0 0' }, input, button('go', t('warrant_give', S.data.minutes), () => change('warrant', { key: s.key, why: S.why })), button('', t('cancel'), () => { S.whyFor = null; draw() }))
}

function draw() {
  if (!S.data) return
  const police = S.mode === 'police'
  const top = app.querySelector('.view')?.scrollTop || 0
  const tabs = [['cams', 'tab_public'], ['evidence', 'tab_evidence'], ['private', 'tab_private']]
  const body = police ? { cams: publicPage, evidence: evidencePage, private: privatePage }[S.tab]() : minePage()
  app.replaceChildren(...[
    h('div', { class: 'head' }, h('div', { class: 'logo' }, icon('camera')), h('h1', {}, t(police ? 'title_police' : 'title_mine')),
      h('button', { class: 'x', title: t('close'), 'aria-label': t('close'), onclick: () => post('close') }, icon('close'))),
    police ? h('div', { class: 'tabs' }, tabs.map(([id, key]) => h('button', { class: S.tab === id ? 'tab on' : 'tab', 'aria-current': S.tab === id ? 'page' : null, onclick: () => {
      Object.assign(S, { tab: id, near: null, nearFor: null })
      draw()
      if (id === 'evidence') loadEvidence(1)
    } }, t(key)))) : null,
    h('div', { class: 'view' }, body),
  ].filter(Boolean))
  app.querySelector('.view').scrollTop = top
}

/* over the picture */
const key = (name, text) => h('span', {}, h('kbd', {}, t(name)), t(text))
function drawView(d) {
  viewBox.replaceChildren(
    h('div', { class: 'tag left' }, h('span', { class: 'rec' }), d.place, h('small', {}, d.count > 1 ? `${d.name} (${d.index}/${d.count})` : d.name)),
    h('div', { class: 'tag right' }, h('span', { id: 'clock' }), h('small', { id: 'zoom' }), h('small', { id: 'left' })),
    h('div', { class: 'keys' }, d.count > 1 ? key('key_switch', 'do_switch') : '', key('key_mouse', 'do_look'), key('key_wheel', 'do_zoom'), key('key_exit', 'do_exit')))
  viewBox.hidden = false
}
function drawPlace(d) {
  placeBox.replaceChildren(h('div', { class: 'keys' }, h('span', { class: 'title', id: 'fits' }, `${d.place}: ${t(d.step === 1 ? 'place_wall' : 'place_aim')}`),
    d.step === 1 ? key('key_switch', 'do_turn') : key('key_mouse', 'do_look'), key('key_enter', d.step === 1 ? 'do_next' : 'do_mount'), key('key_exit', 'do_cancel')))
  placeBox.hidden = false
}

window.addEventListener('message', ({ data }) => {
  if (data.labels) S.labels = data.labels
  if (data.action === 'open') {
    const fresh = { mode: data.mode, data: data.data, lang: data.lang, near: null, nearFor: null, naming: null, confirm: null, whyFor: null, why: '', matches: {}, busy: false }
    Object.assign(S, data.again && S.mode === data.mode ? fresh : { ...fresh, tab: 'cams', text: '', found: '', evidence: null, seen: null })
    draw()
    app.hidden = false
  }
  if (data.action === 'close') app.hidden = true
  if (data.action === 'view') drawView(data)
  if (data.action === 'viewInfo' && !viewBox.hidden) {
    document.getElementById('clock').textContent = data.clock
    document.getElementById('zoom').textContent = `x${data.zoom}`
    document.getElementById('left').textContent = data.left === undefined || data.left === null ? '' : t('time_left', data.left)
  }
  if (data.action === 'viewEnd') viewBox.hidden = true
  if (data.action === 'place') drawPlace(data)
  if (data.action === 'placeFits') {
    const el = document.getElementById('fits')
    if (el) {
      el.className = data.ok ? 'title' : 'title bad'
      el.textContent = t(data.ok ? 'place_wall' : 'place_no')
    }
  }
  if (data.action === 'placeEnd') placeBox.hidden = true
})
window.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !app.hidden) post('close') })
