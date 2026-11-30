/* Velox Gambling — NextGen Visuals & Particle FX Engine (fx.js) */
(() => {
  const canvas = document.createElement('canvas')
  canvas.id = 'vx-fx-canvas'
  Object.assign(canvas.style, {
    position: 'fixed',
    inset: '0',
    width: '100%',
    height: '100%',
    pointerEvents: 'none',
    zIndex: '90'
  })
  document.addEventListener('DOMContentLoaded', () => document.body.appendChild(canvas))

  const ctx = canvas.getContext('2d')
  let particles = []
  let rafId = null

  function resize() {
    const dpr = Math.min(window.devicePixelRatio || 1, 2)
    canvas.width = Math.floor(window.innerWidth * dpr)
    canvas.height = Math.floor(window.innerHeight * dpr)
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0)
  }
  window.addEventListener('resize', resize)
  resize()

  function tick() {
    ctx.clearRect(0, 0, window.innerWidth, window.innerHeight)
    for (let i = particles.length - 1; i >= 0; i--) {
      const p = particles[i]
      p.x += p.vx
      p.y += p.vy
      p.vy += p.g
      p.vx *= 0.985
      p.rot += p.vr
      p.life -= p.decay
      if (p.life <= 0) {
        particles.splice(i, 1)
        continue
      }
      ctx.save()
      ctx.globalAlpha = Math.max(0, p.life)
      ctx.translate(p.x, p.y)
      ctx.rotate(p.rot)
      ctx.fillStyle = p.color
      if (p.shape === 'circle') {
        ctx.beginPath()
        ctx.arc(0, 0, p.size, 0, Math.PI * 2)
        ctx.fill()
      } else {
        ctx.fillRect(-p.size, -p.size * 0.55, p.size * 2, p.size * 1.1)
      }
      ctx.restore()
    }
    if (particles.length > 0) {
      rafId = requestAnimationFrame(tick)
    } else {
      rafId = null
      ctx.clearRect(0, 0, window.innerWidth, window.innerHeight)
    }
  }

  function burst(x, y, count = 28, palette = ['#22d3ee', '#34d399', '#facc15', '#f472b6', '#ffffff']) {
    if (window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches) return
    const cx = x ?? window.innerWidth / 2
    const cy = y ?? window.innerHeight / 2
    for (let i = 0; i < count; i++) {
      const ang = (Math.PI * 2 * i) / count + (Math.random() - 0.5) * 0.5
      const spd = 2.5 + Math.random() * 6.5
      particles.push({
        x: cx,
        y: cy,
        vx: Math.cos(ang) * spd,
        vy: Math.sin(ang) * spd - 2.2,
        g: 0.16 + Math.random() * 0.08,
        size: 2.5 + Math.random() * 3.5,
        rot: Math.random() * Math.PI * 2,
        vr: (Math.random() - 0.5) * 0.25,
        life: 1,
        decay: 0.015 + Math.random() * 0.014,
        color: palette[Math.floor(Math.random() * palette.length)],
        shape: Math.random() > 0.45 ? 'rect' : 'circle'
      })
    }
    if (!rafId) rafId = requestAnimationFrame(tick)
  }

  function floatText(text, targetEl, color = '#34d399') {
    const el = document.createElement('div')
    el.textContent = text
    const r = targetEl ? targetEl.getBoundingClientRect() : { left: window.innerWidth / 2, top: window.innerHeight / 2, width: 0 }
    Object.assign(el.style, {
      position: 'fixed',
      left: `${r.left + r.width / 2}px`,
      top: `${Math.max(24, r.top - 6)}px`,
      transform: 'translate(-50%, 0)',
      color,
      fontWeight: '900',
      fontSize: '15px',
      textShadow: '0 2px 10px rgba(0,0,0,0.85)',
      pointerEvents: 'none',
      zIndex: '95',
      animation: 'vxFloatUp 1.1s cubic-bezier(.16,1,.3,1) forwards'
    })
    document.body.appendChild(el)
    setTimeout(() => el.remove(), 1150)
  }

  // Subtle button ripple on click
  document.addEventListener('pointerdown', e => {
    const btn = e.target.closest('.btn')
    if (!btn || btn.disabled) return
    const r = btn.getBoundingClientRect()
    const rip = document.createElement('span')
    const size = Math.max(r.width, r.height) * 1.4
    Object.assign(rip.style, {
      position: 'absolute',
      width: `${size}px`,
      height: `${size}px`,
      left: `${e.clientX - r.left - size / 2}px`,
      top: `${e.clientY - r.top - size / 2}px`,
      borderRadius: '9999px',
      background: 'radial-gradient(circle, rgba(255,255,255,0.28) 0%, transparent 70%)',
      transform: 'scale(0)',
      pointerEvents: 'none',
      animation: 'vxRipple .45s ease-out forwards'
    })
    if (getComputedStyle(btn).position === 'static') btn.style.position = 'relative'
    btn.style.overflow = 'hidden'
    btn.appendChild(rip)
    setTimeout(() => rip.remove(), 480)
  }, { passive: true })

  // Observe #msg for win celebrations + #view for smooth entrance
  window.addEventListener('DOMContentLoaded', () => {
    const msgEl = document.getElementById('msg')
    if (msgEl) {
      let lastMsg = ''
      new MutationObserver(() => {
        const txt = (msgEl.textContent || '').trim()
        if (!txt || txt === lastMsg) return
        lastMsg = txt
        if (msgEl.style.color === 'rgb(52, 211, 153)' || /🎉|BIG WIN|MEGA WIN|JACKPOT/i.test(txt)) {
          const r = msgEl.getBoundingClientRect()
          const isBig = /BIG|MEGA|JACKPOT/i.test(txt)
          burst(r.left + r.width / 2, r.top + r.height / 2, isBig ? 48 : 22)
          floatText(txt.slice(0, 28), msgEl, isBig ? '#facc15' : '#34d399')
        }
      }).observe(msgEl, { childList: true, characterData: true, subtree: true })
    }

    const viewEl = document.getElementById('view')
    if (viewEl) {
      new MutationObserver(() => {
        viewEl.classList.remove('vx-view-in')
        void viewEl.offsetWidth
        viewEl.classList.add('vx-view-in')
      }).observe(viewEl, { childList: true })
    }
  })

  window.VeloxFX = { burst, floatText }
})()

/* VIP Level Progress Bar & Support Unread Badge */
let _lastVipMin = null
window.updateVipProgressBar = function (wagered) {
  const w = Math.max(0, Number(wagered) || 0)
  const tiers = [
    { name: '🥉 Bronze', min: 0, next: 50000 },
    { name: '🥈 Silver', min: 50000, next: 250000 },
    { name: '🥇 Gold', min: 250000, next: 1000000 },
    { name: '💎 Diamond', min: 1000000, next: 5000000 },
    { name: '👑 Velox Legend', min: 5000000, next: 25000000 },
    { name: '⚡ Immortal', min: 25000000, next: 25000000 }
  ]
  let cur = tiers[0]
  for (const t of tiers) { if (w >= t.min) cur = t }
  if (_lastVipMin !== null && cur.min > _lastVipMin) {
    if (window.VeloxFX) VeloxFX.burst(130, 220, 45)
    if (typeof toast === 'function') toast('🎉 LEVEL UP! ' + cur.name + '!')
  }
  _lastVipMin = _lastVipMin === null ? cur.min : Math.max(_lastVipMin, cur.min)
  const pct = cur.next > cur.min ? Math.min(100, Math.round(((w - cur.min) / (cur.next - cur.min)) * 100)) : 100
  const fmtK = n => n >= 1000000 ? (n / 1000000).toFixed(1).replace(/\.0$/, '') + 'M' : n >= 1000 ? Math.round(n / 1000) + 'k' : n
  const lbl = document.getElementById('vip_rank_lbl')
  const nxt = document.getElementById('vip_next_lbl')
  const bar = document.getElementById('vip_bar_fill')
  if (lbl) lbl.textContent = cur.name
  if (nxt) nxt.textContent = cur.next > cur.min ? `${fmtK(w)} / ${fmtK(cur.next)}` : 'MAX'
  if (bar) bar.style.width = `${pct}%`
}

window.refreshSupportUnreadBadge = async function () {
  const dot = document.getElementById('support_unread_dot')
  if (!dot || typeof sb === 'undefined') return
  try {
    const { data, error } = await sb.rpc('list_support_tickets')
    if (error || !Array.isArray(data)) return
    const hasUnread = data.some(tk => (typeof ROLE !== 'undefined' && ROLE === 'admin') ? tk.status === 'open' : tk.status === 'replied')
    dot.classList.toggle('hidden', !hasUnread)
  } catch (_) {}
}
