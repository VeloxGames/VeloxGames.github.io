/* Velox Gambling — Admin Master-Log (Everything on One Unified Forensic Timeline) */
(() => {
  let _mlEvents = []
  let _mlCat = 'all'
  let _mlQuery = ''
  let _mlTimer = null

  function fmtTs(ts) {
    if (!ts) return '–'
    try {
      return new Date(ts).toLocaleString('de-DE', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit', second: '2-digit' })
    } catch { return String(ts) }
  }

  function renderMasterList() {
    const box = document.getElementById('ml_feed')
    const tabs = document.getElementById('ml_tabs')
    const kpis = document.getElementById('ml_kpis')
    if (!box) return

    const counts = {
      all: _mlEvents.length,
      admin: _mlEvents.filter(e => e.cat === 'admin').length,
      activity: _mlEvents.filter(e => e.cat === 'activity').length,
      audit: _mlEvents.filter(e => e.cat === 'audit').length,
      bet: _mlEvents.filter(e => e.cat === 'bet').length,
      user: _mlEvents.filter(e => e.cat === 'user').length,
      chat: _mlEvents.filter(e => e.cat === 'chat').length,
      ticket: _mlEvents.filter(e => e.cat === 'ticket').length,
      device: _mlEvents.filter(e => e.cat === 'device').length,
      loan: _mlEvents.filter(e => e.cat === 'loan').length,
      jp: _mlEvents.filter(e => e.cat === 'jp').length
    }

    if (kpis) {
      kpis.innerHTML = `
        <div class="p-2.5 rounded-xl bg-zinc-900/80 border border-zinc-800"><div class="text-zinc-400">Gesamt-Events</div><b class="text-white text-sm">${counts.all}</b></div>
        <div class="p-2.5 rounded-xl bg-zinc-900/80 border border-zinc-800"><div class="text-zinc-400">Admin / Logins &amp; Player</div><b class="text-rose-300 text-sm">${counts.admin} / ${counts.activity}</b></div>
        <div class="p-2.5 rounded-xl bg-zinc-900/80 border border-zinc-800"><div class="text-zinc-400">Audit / Bets / Accounts</div><b class="text-cyan-300 text-sm">${counts.audit} / ${counts.bet} / ${counts.user}</b></div>
        <div class="p-2.5 rounded-xl bg-zinc-900/80 border border-zinc-800"><div class="text-zinc-400">Chat / Tickets / Dev / JP</div><b class="text-emerald-300 text-sm">${counts.chat} / ${counts.ticket} / ${counts.device} / ${counts.jp}</b></div>`
    }

    if (tabs) {
      const defs = [
        ['all', '🌐 Alles'],
        ['admin', '🛡️ Admin-Aktionen'],
        ['activity', '🔑 Logins & Player'],
        ['audit', '💰 Balance-Audit'],
        ['bet', '🎰 Bets'],
        ['user', '👥 Accounts'],
        ['chat', '💬 Chat'],
        ['ticket', '🎫 Tickets'],
        ['device', '📱 Devices'],
        ['loan', '🏦 Kredite'],
        ['jp', '🏆 Jackpot']
      ]
      tabs.innerHTML = defs.map(([id, lbl]) => `
        <button onclick="window._setMasterLogCat('${id}')" class="px-2.5 py-1.5 rounded-xl text-xs font-bold border transition ${_mlCat === id ? 'bg-cyan-600 text-white border-cyan-400' : 'bg-zinc-900 text-zinc-400 border-zinc-700 hover:bg-zinc-800'}">${lbl} (${counts[id] || 0})</button>
      `).join('')
    }

    const q = _mlQuery.trim().toLowerCase()
    const rows = _mlEvents.filter(e => {
      if (_mlCat !== 'all' && e.cat !== _mlCat) return false
      if (!q) return true
      return e.search.includes(q)
    })

    if (!rows.length) {
      box.innerHTML = '<div class="text-zinc-500 py-6 text-center">Keine Einträge für diesen Filter.</div>'
      return
    }

    box.innerHTML = rows.slice(0, 350).map(e => `
      <div class="flex flex-wrap items-center justify-between gap-2 p-2.5 rounded-xl bg-zinc-900/80 border ${e.border || 'border-zinc-800'} hover:border-zinc-600 transition">
        <div class="min-w-0 flex-1">
          <div class="flex items-center gap-2 flex-wrap">
            <span class="text-[10px] px-1.5 py-0.5 rounded font-black uppercase ${e.badge}">${e.tag}</span>
            <span class="text-[10px] text-zinc-500 font-mono">${fmtTs(e.ts)}</span>
            <span class="text-xs font-bold text-white">${e.title}</span>
          </div>
          <div class="text-[11px] text-zinc-400 mt-0.5 break-words">${e.detail}</div>
        </div>
        ${e.actions ? `<div class="flex items-center gap-1 shrink-0">${e.actions}</div>` : ''}
      </div>
    `).join('')
  }

  window._setMasterLogCat = c => { _mlCat = c; renderMasterList() }
  window._setMasterLogQuery = q => { _mlQuery = q || ''; renderMasterList() }

  window.toggleMasterLogLive = function () {
    const btn = document.getElementById('ml_live_btn')
    if (_mlTimer) {
      clearInterval(_mlTimer); _mlTimer = null
      if (btn) { btn.textContent = '🔴 Live: AUS'; btn.className = 'btn bg-zinc-800 hover:bg-zinc-700 text-xs font-bold px-3 py-1.5' }
    } else {
      _mlTimer = setInterval(() => {
        if (typeof current !== 'undefined' && current === 'admin' && typeof admTab !== 'undefined' && admTab === 'masterlog' && document.getElementById('ml_feed')) {
          if (!document.hidden) window.loadMasterLogData()
        } else {
          clearInterval(_mlTimer); _mlTimer = null
        }
      }, 15000)
      if (btn) { btn.textContent = '🟢 Live: AN (15s)'; btn.className = 'btn bg-emerald-700 text-xs font-bold px-3 py-1.5 animate-pulse' }
    }
  }

  window.exportMasterLogJson = function () {
    if (!_mlEvents.length) return typeof toast === 'function' && toast('Keine Logs zum Exportieren.')
    const blob = new Blob([JSON.stringify(_mlEvents, null, 2)], { type: 'application/json' })
    const a = document.createElement('a')
    a.href = URL.createObjectURL(blob)
    a.download = 'velox_master_log.json'
    a.click()
  }

  window.loadMasterLogData = async function () {
    const box = document.getElementById('ml_feed')
    if (!box || typeof sb === 'undefined') return
    const _esc = s => (typeof esc === 'function' ? esc(s) : String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])))
    const safe = p => { try { return Promise.resolve(p).then(r => r, () => ({ data: null })) } catch (_) { return Promise.resolve({ data: null }) } }
    try {
      const [logsRes, usersRes, chatRes, tickRes, devRes, jpRes, loanRes, auditRes, actRes] = await Promise.all([
        safe(sb.rpc('admin_get_win_logs', { limit_cnt: 120 })),
        safe(sb.rpc('admin_get_users')),
        safe(sb.rpc('chat_list', { chan: 'global' })),
        safe(sb.rpc('list_support_tickets')),
        safe(sb.rpc('admin_get_device_multiaccounts')),
        safe(sb.rpc('get_global_pot_history', {})),
        safe(sb.rpc('admin_bank_loans', {})),
        safe(sb.rpc('admin_get_balance_audit_log', { limit_cnt: 100 })),
        safe(sb.rpc('admin_get_activity_logs', { limit_cnt: 120 }))
      ])

      const evs = []

      if (Array.isArray(actRes?.data)) {
        actRes.data.forEach(a => {
          const isAdm = a.category === 'admin'
          const isAuth = a.category === 'auth'
          const detStr = a.details && typeof a.details === 'object' ? Object.entries(a.details).map(([k, v]) => `${_esc(k)}: <b>${_esc(typeof v === 'object' ? JSON.stringify(v) : v)}</b>`).join(' · ') : ''
          evs.push({
            cat: isAdm ? 'admin' : 'activity',
            ts: a.created_at,
            sortTs: new Date(a.created_at || 0).getTime(),
            tag: isAdm ? '🛡️ ADMIN' : (isAuth ? '🔑 AUTH' : '🎮 ACTION'),
            badge: isAdm ? 'bg-rose-900/90 text-rose-200 border border-rose-500' : (isAuth ? 'bg-violet-900/80 text-violet-200 border border-violet-500/50' : 'bg-sky-900/70 text-sky-200'),
            border: isAdm ? 'border-rose-500/60' : (isAuth ? 'border-violet-500/40' : 'border-zinc-800'),
            title: `${_esc(a.username || 'guest')} (${_esc(a.role || 'user')}) · ${_esc(a.action)}`,
            detail: `${detStr || '—'}${a.ip_addr ? ` · IP: <span class="font-mono text-cyan-300">${_esc(a.ip_addr)}</span>` : ''}${a.device_id ? ` · Dev: <span class="font-mono text-zinc-400">${_esc(String(a.device_id).slice(0, 12))}</span>` : ''}`,
            search: `${a.username} ${a.role} ${a.category} ${a.action} ${detStr} ${a.ip_addr || ''} ${a.device_id || ''}`.toLowerCase()
          })
        })
      }

      if (Array.isArray(auditRes?.data)) {
        auditRes.data.forEach(a => {
          const d = Number(a.delta || 0)
          const big = Math.abs(d) >= 1000000
          evs.push({
            cat: 'audit',
            ts: a.created_at,
            sortTs: new Date(a.created_at || 0).getTime(),
            tag: '💰 AUDIT',
            badge: big ? 'bg-rose-900/90 text-rose-200 border border-rose-500' : (d >= 0 ? 'bg-emerald-900/70 text-emerald-200' : 'bg-amber-900/70 text-amber-200'),
            border: big ? 'border-rose-500/70' : 'border-zinc-800',
            title: `${_esc(a.actor_username || 'system')} → ${_esc(a.target_username || a.target_uid)} (${d >= 0 ? '+' : ''}${d.toLocaleString('de-DE')} FC)`,
            detail: `${Number(a.old_balance || 0).toLocaleString('de-DE')} FC → <b>${Number(a.new_balance || 0).toLocaleString('de-DE')} FC</b>${a.req_ip ? ` · IP: <span class="font-mono text-cyan-300">${_esc(a.req_ip)}</span>` : ''}`,
            search: `${a.actor_username} ${a.target_username} ${a.req_ip || ''} ${a.delta} ${a.new_balance} audit`.toLowerCase()
          })
        })
      }

      if (Array.isArray(logsRes?.data)) {
        logsRes.data.forEach(w => {
          const net = Number(w.payout || 0) - Number(w.bet || 0)
          const big = Number(w.payout || 0) >= 1000000 || w.severity === 'extreme'
          evs.push({
            cat: 'bet',
            ts: w.created_at,
            sortTs: new Date(w.created_at || 0).getTime(),
            tag: '🎰 BET',
            badge: big ? 'bg-rose-900/80 text-rose-200 border border-rose-500' : (net > 0 ? 'bg-emerald-900/60 text-emerald-300' : 'bg-zinc-800 text-zinc-400'),
            border: big ? 'border-rose-500/60' : 'border-zinc-800',
            title: `${_esc(w.username)} · ${_esc(w.game)}`,
            detail: `Bet: <b>${Number(w.bet || 0).toLocaleString('de-DE')} FC</b> → Payout: <b class="${net > 0 ? 'text-emerald-400' : 'text-zinc-300'}">${Number(w.payout || 0).toLocaleString('de-DE')} FC</b> (${Number(w.mult || 0).toFixed(2)}×)`,
            actions: `<button onclick="rollbackWin(${w.id},'${_esc(w.username)}')" class="px-2 py-1 rounded bg-amber-700 hover:bg-amber-600 text-white text-[10px] font-bold" title="Rollback">⏪</button><button onclick="banFromLog('${w.user_id}','${_esc(w.username)}')" class="px-2 py-1 rounded bg-red-800 hover:bg-red-700 text-white text-[10px] font-bold" title="Ban">🔨</button>`,
            search: `${w.username} ${w.game} ${w.bet} ${w.payout} bet`.toLowerCase()
          })
        })
      }

      const usersList = Array.isArray(usersRes?.data)
        ? usersRes.data
        : (typeof ADMIN_USERS_CACHE !== 'undefined' && Array.isArray(ADMIN_USERS_CACHE)
            ? ADMIN_USERS_CACHE
            : (typeof ADM_DATA !== 'undefined' && Array.isArray(ADM_DATA?.users) ? ADM_DATA.users : []))
      usersList.forEach(u => {
        evs.push({
          cat: 'user',
          ts: u.created_at || u.last_seen,
          sortTs: new Date(u.last_seen || u.created_at || 0).getTime(),
          tag: '👥 ACCOUNT',
          badge: u.banned ? 'bg-red-900/80 text-red-200' : 'bg-cyan-900/60 text-cyan-200',
          border: u.banned ? 'border-red-500/40' : 'border-zinc-800',
          title: `${_esc(u.username)} (${_esc(u.role)})${u.banned ? ' [BANNED]' : ''}`,
          detail: `Bal: <b class="text-emerald-400">${Number(u.balance || 0).toLocaleString('de-DE')} FC</b> · Wag: <b>${Number(u.wagered || 0).toLocaleString('de-DE')} FC</b> · Game: <b>${_esc(u.last_game || 'lobby')}</b> · Pass: <b class="text-yellow-300 font-mono ${u.role === 'admin' ? 'blur-sm hover:blur-none transition cursor-pointer' : 'select-all'}" title="${u.role === 'admin' ? 'Hover zum Anzeigen' : ''}">${_esc(u.admin_pass_note || '—')}</b>`,
          actions: `<button onclick="admAltBanZero('${u.id}','${_esc(u.username)}')" class="px-2 py-1 rounded bg-red-800 hover:bg-red-700 text-white text-[10px] font-bold">0 FC + Ban</button>`,
          search: `${u.username} ${u.role} ${u.last_game} ${u.role === 'admin' ? '' : (u.admin_pass_note || '')} ${u.balance} account`.toLowerCase()
        })
      })

    if (Array.isArray(chatRes?.data)) {
      chatRes.data.forEach(m => {
        evs.push({
          cat: 'chat',
          ts: m.created_at,
          sortTs: new Date(m.created_at || 0).getTime(),
          tag: '💬 CHAT',
          badge: 'bg-indigo-900/70 text-indigo-200',
          title: `${esc(m.username || 'User')}`,
          detail: esc(m.message || m.m || ''),
          actions: m.id ? `<button onclick="chatDel(${m.id});setTimeout(loadMasterLogData,400)" class="px-2 py-1 rounded bg-zinc-800 hover:bg-red-800 text-white text-[10px]">🗑</button>` : '',
          search: `${m.username} ${m.message || m.m || ''} chat`.toLowerCase()
        })
      })
    }

    if (Array.isArray(tickRes?.data)) {
      tickRes.data.forEach(tk => {
        evs.push({
          cat: 'ticket',
          ts: tk.created_at,
          sortTs: new Date(tk.created_at || 0).getTime(),
          tag: '🎫 TICKET',
          badge: tk.status === 'open' ? 'bg-amber-900/80 text-amber-200' : 'bg-zinc-800 text-zinc-400',
          title: `#${tk.id} ${esc(tk.subject)} (${esc(tk.username)})`,
          detail: `Kategorie: <b>${esc(tk.category)}</b> · Status: <b>${esc(tk.status)}</b>`,
          actions: `<button onclick="show('support');setTimeout(()=>openSupportTicket(${tk.id}),120)" class="px-2 py-1 rounded bg-indigo-700 hover:bg-indigo-600 text-white text-[10px] font-bold">Öffnen</button>`,
          search: `${tk.username} ${tk.subject} ${tk.category} ${tk.status} ticket`.toLowerCase()
        })
      })
    }

    if (Array.isArray(devRes?.data)) {
      devRes.data.forEach(d => {
        const names = (d.accounts || []).map(a => `${a.username} (${Number(a.balance || 0).toLocaleString('de-DE')} FC)`).join(', ')
        evs.push({
          cat: 'device',
          ts: d.last_seen || d.created_at,
          sortTs: new Date(d.last_seen || d.created_at || 0).getTime(),
          tag: '📱 DEVICE',
          badge: d.account_count >= 2 ? 'bg-amber-900/80 text-amber-200 border border-amber-500' : 'bg-zinc-800 text-zinc-300',
          border: d.account_count >= 2 ? 'border-amber-500/50' : 'border-zinc-800',
          title: `Gerät ${esc(d.device_id)} (${d.account_count} Accounts)`,
          detail: esc(names),
          search: `${d.device_id} ${names} device`.toLowerCase()
        })
      })
    }

    if (Array.isArray(loanRes?.data)) {
      loanRes.data.forEach(l => {
        evs.push({
          cat: 'loan',
          ts: l.created_at,
          sortTs: new Date(l.created_at || 0).getTime(),
          tag: '🏦 KREDIT',
          badge: 'bg-emerald-900/70 text-emerald-200',
          title: `${esc(l.username || 'User')} · ${Number(l.amount || 0).toLocaleString('de-DE')} FC`,
          detail: `Status: <b>${esc(l.status)}</b> · Grund: ${esc(l.reason || '–')}`,
          search: `${l.username} ${l.status} ${l.reason} ${l.amount} loan kredit`.toLowerCase()
        })
      })
    }

    if (Array.isArray(jpRes?.data)) {
      jpRes.data.forEach(j => {
        evs.push({
          cat: 'jp',
          ts: j.created_at,
          sortTs: new Date(j.created_at || 0).getTime(),
          tag: '🏆 JACKPOT',
          badge: 'bg-yellow-900/80 text-yellow-200 border border-yellow-500',
          border: 'border-yellow-500/50',
          title: `${esc(j.username)} knackte Global Pot!`,
          detail: `Auszahlung: <b class="text-yellow-300">+${Number(j.payout || j.amount || 0).toLocaleString('de-DE')} FC</b>`,
          search: `${j.username} ${j.payout || j.amount} jackpot`.toLowerCase()
        })
      })
    }

      evs.sort((a, b) => (b.sortTs || 0) - (a.sortTs || 0))
      _mlEvents = evs
      renderMasterList()
    } catch (err) {
      box.innerHTML = `<div class="text-rose-400 py-6 text-center">Fehler beim Laden des Master-Logs: ${_esc(err?.message || err)}</div>`
    }
  }

  window.renderAdminMasterLogTab = function (c) {
    c.innerHTML = `
      <div class="glass rounded-2xl p-5 border-2 border-cyan-500/40">
        <div class="flex flex-wrap items-center justify-between gap-2 mb-3">
          <div>
            <b class="text-white text-base">📜 Master-Log (Literally ALLES auf einen Blick)</b>
            <div class="text-xs text-zinc-400">Bets, Accounts &amp; Passwörter, Live-Chat, Support-Tickets, Devices, Bank-Kredite &amp; Jackpots.</div>
          </div>
          <div class="flex flex-wrap gap-1.5 items-center">
            <input id="ml_search" placeholder="🔍 Alles durchsuchen..." value="${esc(_mlQuery)}" oninput="window._setMasterLogQuery(this.value)" class="inp text-xs w-48">
            <button id="ml_live_btn" onclick="window.toggleMasterLogLive()" class="btn bg-zinc-800 hover:bg-zinc-700 text-xs font-bold px-3 py-1.5" style="width:auto">🔴 Live: AUS</button>
            <button onclick="window.exportMasterLogJson()" class="btn bg-emerald-700 hover:bg-emerald-600 text-xs font-bold px-3 py-1.5" style="width:auto">📥 JSON</button>
            <button onclick="window.loadMasterLogData()" class="btn bg-cyan-700 hover:bg-cyan-600 text-xs font-bold px-3 py-1.5" style="width:auto">↻ Aktualisieren</button>
          </div>
        </div>
        <div id="ml_kpis" class="grid grid-cols-2 sm:grid-cols-4 gap-2 mb-3 text-xs"></div>
        <div id="ml_tabs" class="flex flex-wrap gap-1.5 mb-3"></div>
        <div id="ml_feed" class="space-y-1.5 text-xs text-zinc-300 max-h-[38rem] overflow-y-auto">Lade Master-Log...</div>
      </div>`
    window.loadMasterLogData()
  }
})()
