


// ══════════════════════════════════════════════
//  SMART on FHIR + Mock Data Layer
// ══════════════════════════════════════════════

const FHIR_BASE = 'https://r4.smarthealthit.org'; // public sandbox

// Mock DB (simulates SQL stored procedures)
const MOCK_DB = {
  account_summary: {
    'PER-1001': {
      Total_Balance: 1000.50,
      Charges: 8920.00,
      Payments: -6890.00,
      Adj_Refunds: -784.50,
      Ins1: 580.00,
      Ins2: 420.00,
      Ins3: 0.00,
      Self: 245.50,
      Bad_Debt: 0.00,
      Account_Unapplied_Credit: -125.00,
      Encounter_Unapplied_Credit: -85.00
    }
  },
  enc_credit: [
    { seq_nbr: 1, begin_date_of_service: '15/03/2027', service_item_id: 'SVC-99213', amt: 100.00, paid_amt: 144.00, adj_amt: 36.00, chargestotal: 180.00, status: 'PAID' },
    { seq_nbr: 2, begin_date_of_service: '15/03/2027', service_item_id: 'SVC-93000', amt: 45.00, paid_amt: 36.00, adj_amt: 9.00, chargestotal: 45.00, status: 'PAID' },
    { seq_nbr: 3, begin_date_of_service: '22/04/2027', service_item_id: 'SVC-99214', amt: 240.00, paid_amt: 0.00, adj_amt: 0.00, chargestotal: 240.00, status: 'OPEN' },
    { seq_nbr: 4, begin_date_of_service: '22/04/2027', service_item_id: 'SVC-85025', amt: 55.00, paid_amt: 44.00, adj_amt: 11.00, chargestotal: 55.00, status: 'CREDIT' },
    { seq_nbr: 5, begin_date_of_service: '10/05/2027', service_item_id: 'SVC-99395', amt: 320.00, paid_amt: 256.00, adj_amt: 64.00, chargestotal: 320.00, status: 'PARTIAL' },
  ],
  account_credit: [
    { line_type: 'CHG', source_type: 'ENC', source_date: '15/03/2026', source_nbr: '198576', source_name: 'BlueCross', source_desc: 'Office Visit – Est Patient', chg_amt: 180.00, pay_amt: 0, adj_amt: 0, line_item_bal: 180.00, tracking_desc: 'Ins 1', enc_status: 'OPEN' },
    { line_type: 'PMT', source_type: 'INS', source_date: '28/03/2026', source_nbr: '198576', source_name: 'BlueCross', source_desc: 'ERA 842930 – EFT', chg_amt: 0, pay_amt: -144.00, adj_amt: 0, line_item_bal: 36.00, tracking_desc: 'Ins 1', enc_status: 'OPEN' },
    { line_type: 'ADJ', source_type: 'INS', source_date: '28/03/2026', source_nbr: '198576', source_name: 'BlueCross', source_desc: 'CO-45 Contractual', chg_amt: 0, pay_amt: 0, adj_amt: -36.00, line_item_bal: 0.00, tracking_desc: 'Contractual', enc_status: 'CLOSED' },
    { line_type: 'CHG', source_type: 'ENC', source_date: '22/04/2026', source_nbr: '204411', source_name: 'Aetna', source_desc: 'Office Visit – New Patient', chg_amt: 200.00, pay_amt: 0, adj_amt: 0, line_item_bal: 240.00, tracking_desc: 'Ins 1', enc_status: 'OPEN' },
    { line_type: 'PMT', source_type: 'PAT', source_date: '05/05/2026', source_nbr: '204411', source_name: 'Patient', source_desc: 'Patient Payment – CC', chg_amt: 0, pay_amt: -85.00, adj_amt: 0, line_item_bal: 155.00, tracking_desc: 'Self Pay', enc_status: 'OPEN' },
    { line_type: 'CRD', source_type: 'PAT', source_date: '05/05/2026', source_nbr: '204411', source_name: 'Patient', source_desc: 'Unapplied Credit', chg_amt: 0, pay_amt: -85.00, adj_amt: 0, line_item_bal: -85.00, tracking_desc: 'Enc Unapplied', enc_status: 'CREDIT' },
  ],
  encounters: [
    { id: 'ENC-198576', date: '15/03/2027', provider: 'Dr. Sarah Chen', balance: 0.00, credit: 0.00, status: 'CLOSED' },
    { id: 'ENC-204411', date: '22/04/2027', provider: 'Dr. Sarah Chen', balance: 240.00, credit: -85.00, status: 'CREDIT' },
    { id: 'ENC-211823', date: '10/05/2027', provider: 'Dr. Michael Torres', balance: 64.00, credit: 0.00, status: 'PARTIAL' },
  ]
};

let workLog = [];
let selectedEncounter = null;
let fhirPatient = null;
let currentTab = 'account';

// ══ SMART on FHIR Launch ══════════════════════
async function initSMART() {
  // Check for SMART launch context
  const params = new URLSearchParams(window.location.search);
  const launchToken = params.get('launch');
  const iss = params.get('iss');

  if (launchToken && iss) {
    showToast('info', '🔐 SMART Launch detected – authenticating…');
    // In production: exchange launch token for access token via OAuth2
    // For now, fall through to sandbox
  }

  // Try FHIR sandbox
  await loadPatient();
}

async function loadPatient() {
  showToast('info', '📡 Loading patient from FHIR…');

  // Try to fetch from SMART sandbox
  try {
    const res = await fetch(`${FHIR_BASE}/Patient?_count=1`, {
      headers: { 'Accept': 'application/fhir+json' }
    });
    if (res.ok) {
      const bundle = await res.json();
      if (bundle.entry && bundle.entry.length > 0) {
        fhirPatient = bundle.entry[0].resource;
        renderPatientHeader(fhirPatient);
        await loadCoverage(fhirPatient.id);
        await loadAppointments(fhirPatient.id);
        showToast('success', '✅ Patient loaded from FHIR sandbox');
      } else {
        renderMockPatient();
      }
    } else {
      renderMockPatient();
    }
  } catch (e) {
    renderMockPatient();
  }

  // Always load mock financial data
  loadAccountSummary();
  loadTransactions();
  renderEncounterList();
}

function renderMockPatient() {
  document.getElementById('pt-name').textContent = 'Johnson, Robert A.';
  document.getElementById('pt-id').textContent = 'PER-1001';
  document.getElementById('pt-meta').innerHTML = `
    <span class="patient-meta-item"><strong>DOB:</strong> 05/14/1972</span>
    <span class="patient-meta-item"><strong>MRN:</strong> MRN-44821</span>
    <span class="patient-meta-item"><strong>Phone:</strong> (555) 234-8901</span>
    <span class="patient-meta-item"><strong>Insurance:</strong> BlueCross / Aetna</span>
    <span class="patient-meta-item"><strong>Gender:</strong> Male</span>
  `;

  // Mock coverage
  document.getElementById('coverage-list').innerHTML = `
    <div class="ins-row">
      <div class="ins-rank">1</div>
      <div style="flex:1">
        <div class="ins-name">BlueCross BlueShield</div>
        <div style="font-size:10.5px;color:var(--gray-400)">ID: BCB-9918273 · Group: GRP-443</div>
      </div>
      <div class="ins-amt" style="color:var(--blue)">$580.00</div>
      <span class="ins-status badge badge-green">Active</span>
    </div>
    <div class="ins-row">
      <div class="ins-rank" style="background:var(--teal)">2</div>
      <div style="flex:1">
        <div class="ins-name">Aetna Commercial</div>
        <div style="font-size:10.5px;color:var(--gray-400)">ID: AET-5534102 · Group: GRP-881</div>
      </div>
      <div class="ins-amt" style="color:var(--teal)">$420.00</div>
      <span class="ins-status badge badge-green">Active</span>
    </div>
    <div class="ins-row">
      <div class="ins-rank" style="background:var(--amber)">SP</div>
      <div style="flex:1">
        <div class="ins-name">Self Pay</div>
        <div style="font-size:10.5px;color:var(--gray-400)">Patient responsibility</div>
      </div>
      <div class="ins-amt" style="color:var(--amber)">$245.50</div>
      <span class="ins-status badge badge-amber">Active</span>
    </div>
  `;

  renderMockAppointments();
  showToast('info', '⚠️ Using mock data (FHIR sandbox unavailable)');
}

function renderPatientHeader(pt) {
  const name = pt.name?.[0];
  const fullName = name ? `${name.family}, ${name.given?.join(' ')}` : 'Unknown';
  const dob = pt.birthDate || '—';
  const gender = pt.gender || '—';
  const phone = pt.telecom?.find(t => t.system === 'phone')?.value || '—';

  document.getElementById('pt-name').textContent = fullName;
  document.getElementById('pt-id').textContent = `FHIR:${pt.id}`;
  document.getElementById('pt-meta').innerHTML = `
    <span class="patient-meta-item"><strong>DOB:</strong> ${dob}</span>
    <span class="patient-meta-item"><strong>FHIR ID:</strong> ${pt.id}</span>
    <span class="patient-meta-item"><strong>Phone:</strong> ${phone}</span>
    <span class="patient-meta-item"><strong>Gender:</strong> ${gender}</span>
  `;
}

async function loadCoverage(patientId) {
  try {
    const res = await fetch(`${FHIR_BASE}/Coverage?patient=${patientId}&_count=5`, {
      headers: { 'Accept': 'application/fhir+json' }
    });
    if (!res.ok) { renderMockPatient(); return; }
    const bundle = await res.json();
    const coverages = bundle.entry?.map(e => e.resource) || [];
    if (coverages.length === 0) { renderMockPatient(); return; }

    let html = '';
    coverages.forEach((cov, i) => {
      const payor = cov.payor?.[0]?.display || 'Unknown Payer';
      const status = cov.status || 'unknown';
      html += `
        <div class="ins-row">
          <div class="ins-rank">${i+1}</div>
          <div style="flex:1">
            <div class="ins-name">${payor}</div>
            <div style="font-size:10.5px;color:var(--gray-400)">ID: ${cov.subscriberId || '—'} · ${cov.type?.text || ''}</div>
          </div>
          <span class="ins-status badge ${status==='active'?'badge-green':'badge-gray'}">${status}</span>
        </div>`;
    });
    document.getElementById('coverage-list').innerHTML = html;
  } catch(e) { renderMockPatient(); }
}

async function loadAppointments(patientId) {
  try {
    const res = await fetch(`${FHIR_BASE}/Appointment?patient=${patientId}&date=ge${new Date().toISOString().split('T')[0]}&_count=5`, {
      headers: { 'Accept': 'application/fhir+json' }
    });
    if (!res.ok) { renderMockAppointments(); return; }
    const bundle = await res.json();
    const appts = bundle.entry?.map(e => e.resource) || [];
    if (appts.length === 0) { renderMockAppointments(); return; }

    let html = '';
    appts.forEach(appt => {
      const dt = appt.start ? new Date(appt.start) : null;
      const month = dt ? dt.toLocaleString('en',{month:'short'}).toUpperCase() : '—';
      const day = dt ? dt.getDate() : '—';
      const time = dt ? dt.toLocaleTimeString('en',{hour:'2-digit',minute:'2-digit'}) : '—';
      const type = appt.serviceType?.[0]?.text || appt.appointmentType?.text || 'Appointment';
      const provider = appt.participant?.find(p => p.actor?.reference?.includes('Practitioner'))?.actor?.display || 'Unknown Provider';

      html += `
        <div class="appt-item">
          <div class="appt-date"><div class="month">${month}</div><div class="day">${day}</div></div>
          <div class="appt-info">
            <div class="appt-type">${type}</div>
            <div class="appt-provider">${provider}</div>
          </div>
          <div class="appt-time">${time}</div>
        </div>`;
    });
    document.getElementById('appointments-list').innerHTML = html;
  } catch(e) { renderMockAppointments(); }
}

function renderMockAppointments() {
  document.getElementById('appointments-list').innerHTML = `
    <div class="appt-item">
      <div class="appt-date"><div class="month">JUL</div><div class="day">14</div></div>
      <div class="appt-info"><div class="appt-type">Follow-up Visit</div><div class="appt-provider">Dr. Sarah Chen</div></div>
      <div class="appt-time">10:30 AM</div>
    </div>
    <div class="appt-item">
      <div class="appt-date"><div class="month">AUG</div><div class="day">03</div></div>
      <div class="appt-info"><div class="appt-type">Lab Review</div><div class="appt-provider">Dr. Michael Torres</div></div>
      <div class="appt-time">2:00 PM</div>
    </div>
  `;
}

// ══ Account Summary (sp_GetPatientSummaryByAccount) ══
function loadAccountSummary() {
  const data = MOCK_DB.account_summary['PER-1001'];
  document.getElementById('s-total').textContent = fmt(data.Total_Balance);
  document.getElementById('s-charges').textContent = fmt(data.Charges);
  document.getElementById('s-payments').textContent = fmt(data.Payments);
  document.getElementById('s-adj').textContent = fmt(data.Adj_Refunds);
  document.getElementById('s-acct-credit').textContent = fmt(data.Account_Unapplied_Credit);
  document.getElementById('s-enc-credit').textContent = fmt(data.Encounter_Unapplied_Credit);
  document.getElementById('s-baddebt').textContent = fmt(data.Bad_Debt);
  document.getElementById('s-self').textContent = fmt(data.Self);

  document.getElementById('summary-loading').style.display = 'none';

  // Balance bars
  const maxBar = Math.max(data.Ins1, data.Ins2, data.Ins3, data.Self, 1);
  setBar('bar-ins1', 'lbl-ins1', data.Ins1, maxBar);
  setBar('bar-ins2', 'lbl-ins2', data.Ins2, maxBar);
  setBar('bar-ins3', 'lbl-ins3', data.Ins3, maxBar);
  setBar('bar-self', 'lbl-self-bar', data.Self, maxBar);
}

function setBar(barId, lblId, val, max) {
  document.getElementById(barId).style.width = Math.max(0, (val / max) * 100) + '%';
  document.getElementById(lblId).textContent = fmt(val);
}

// ══ Encounter List ══════════════════════
function renderEncounterList() {
  const encs = MOCK_DB.encounters;
  document.getElementById('enc-count').textContent = encs.length;
  
  let html = '';
  encs.forEach(enc => {
    const statusClass = enc.status === 'CREDIT' ? 'badge-amber' : enc.status === 'CLOSED' ? 'badge-green' : 'badge-blue';
    html += `
      <div class="enc-item ${selectedEncounter === enc.id ? 'selected' : ''}" onclick="selectEncounter('${enc.id}')">
        <div class="enc-item-top">
          <span class="enc-num">${enc.id}</span>
          <span class="enc-date">${enc.date}</span>
          <span class="enc-status-badge badge ${statusClass}">${enc.status}</span>
        </div>
        <div class="enc-item-bottom">
          <div class="enc-stat"><span class="val">${fmt(enc.balance)}</span> bal</div>
          ${enc.credit < 0 ? `<div class="enc-credit">${fmt(enc.credit)} credit</div>` : ''}
          <div class="enc-stat" style="margin-left:auto;color:var(--gray-400);font-size:10px">${enc.provider}</div>
        </div>
      </div>`;
  });
  document.getElementById('encounter-list').innerHTML = html;

  // Populate move balance dropdowns
  const moveFrom = document.getElementById('move-from');
  const moveTo = document.getElementById('move-to');
  moveFrom.innerHTML = moveTo.innerHTML = encs.map(e => `<option>${e.id}</option>`).join('');
}

function selectEncounter(encId) {
  selectedEncounter = encId;
  renderEncounterList();
  loadServiceItems(encId);
  document.getElementById('selected-enc-label').textContent = encId;
  renderEncounterDetail(encId);
}

// ══ Service Items (sp_GetEncounterServiceItems) ══
function loadServiceItems(encId) {
  const rows = MOCK_DB.enc_credit;
  let html = '';
  rows.forEach(row => {
    const bal = row.amt - row.paid_amt - row.adj_amt;
    const statusClass = row.status === 'PAID' ? 'badge-green' : row.status === 'CREDIT' ? 'badge-amber' : row.status === 'PARTIAL' ? 'badge-blue' : 'badge-gray';
    html += `
      <tr>
        <td class="mono">${row.seq_nbr}</td>
        <td>${row.begin_date_of_service}</td>
        <td class="mono">${row.service_item_id}</td>
        <td class="amt">${fmt(row.amt)}</td>
        <td class="amt pos">${fmt(row.paid_amt)}</td>
        <td class="amt neg">${fmt(row.adj_amt)}</td>
        <td class="amt ${bal < 0 ? 'neg' : bal > 0 ? '' : 'pos'}">${fmt(bal)}</td>
        <td><span class="badge ${statusClass}">${row.status}</span></td>
        <td>
          <button class="btn btn-xs btn-secondary" onclick="openModal('payment')">Pay</button>
          <button class="btn btn-xs btn-secondary" onclick="openModal('adjustment')">Adj</button>
        </td>
      </tr>`;
  });
  document.getElementById('service-table-body').innerHTML = html;
}

// ══ Transactions (sp_GetPatientEncounterGrid) ══
function loadTransactions() {
  const rows = MOCK_DB.account_credit;
  let html = '';
  rows.forEach(row => {
    const balClass = row.line_item_bal < 0 ? 'neg' : '';
    const statusClass = row.enc_status === 'CLOSED' ? 'badge-green' : row.enc_status === 'CREDIT' ? 'badge-amber' : 'badge-blue';
    const typeColors = { CHG:'badge-blue', PMT:'badge-green', ADJ:'badge-purple', CRD:'badge-amber' };
    html += `
      <tr>
        <td><span class="badge ${typeColors[row.line_type]||'badge-gray'}">${row.line_type}</span></td>
        <td>${row.source_type}</td>
        <td>${row.source_date}</td>
        <td class="mono">${row.source_nbr}</td>
        <td>${row.source_desc}</td>
        <td class="amt">${row.chg_amt ? fmt(row.chg_amt) : '—'}</td>
        <td class="amt pos">${row.pay_amt ? fmt(Math.abs(row.pay_amt)) : '—'}</td>
        <td class="amt neg">${row.adj_amt ? fmt(Math.abs(row.adj_amt)) : '—'}</td>
        <td class="amt ${balClass}">${fmt(row.line_item_bal)}</td>
        <td style="font-size:11px;color:var(--gray-400)">${row.tracking_desc}</td>
        <td><span class="badge ${statusClass}">${row.enc_status}</span></td>
      </tr>`;
  });
  document.getElementById('transaction-body').innerHTML = html;
}

function renderEncounterDetail(encId) {
  const enc = MOCK_DB.encounters.find(e => e.id === encId);
  if (!enc) return;
  document.getElementById('encounter-detail-content').innerHTML = `
    <div class="info-grid">
      <div class="info-row"><div class="info-label">Encounter #</div><div class="info-value mono">${enc.id}</div></div>
      <div class="info-row"><div class="info-label">Date of Svc</div><div class="info-value">${enc.date}</div></div>
      <div class="info-row"><div class="info-label">Provider</div><div class="info-value">${enc.provider}</div></div>
      <div class="info-row"><div class="info-label">Status</div><div class="info-value"><span class="badge ${enc.status==='CLOSED'?'badge-green':enc.status==='CREDIT'?'badge-amber':'badge-blue'}">${enc.status}</span></div></div>
      <div class="info-row"><div class="info-label">Balance</div><div class="info-value mono">${fmt(enc.balance)}</div></div>
      <div class="info-row"><div class="info-label">Credit</div><div class="info-value mono" style="color:var(--amber)">${fmt(enc.credit)}</div></div>
    </div>`;
}

// ══ Modals ══════════════════════════════
function openModal(name) {
  // Set default dates
  const today = new Date().toISOString().split('T')[0];
  ['pay-date','adj-date','task-due','bp-start'].forEach(id => {
    const el = document.getElementById(id);
    if (el && !el.value) el.value = today;
  });
  document.getElementById(`modal-${name}`).classList.add('open');
}

function closeModal(name) {
  document.getElementById(`modal-${name}`).classList.remove('open');
}

function submitAction(type) {
  const actions = {
    payment:    { msg: '💵 Payment posted successfully', color: 'success' },
    adjustment: { msg: '✏️ Adjustment posted successfully', color: 'success' },
    refund:     { msg: '💸 Refund request submitted', color: 'success' },
    moveBal:    { msg: '↔️ Balance moved between encounters', color: 'success' },
    task:       { msg: '📝 Task created and assigned', color: 'success' },
    escalate:   { msg: '🚨 Issue escalated to supervisor', color: 'info' },
    note:       { msg: '🗒️ Work log note saved', color: 'success' },
    batch:      { msg: '📦 Batch sent to BBP', color: 'success' },
    budgetplan: { msg: '📊 Budget plan created', color: 'success' },
  };

  const action = actions[type];

  // Add to work log
  const entry = {
    time: new Date().toLocaleTimeString(),
    date: new Date().toLocaleDateString(),
    text: action.msg.replace(/^[^ ]+ /, ''),
    type: type,
    user: 'Billing Manager'
  };
  workLog.unshift(entry);
  renderWorkLog();

  closeModal(type);
  showToast(action.color, action.msg);
}

// ══ Work Log ════════════════════════════
function renderWorkLog() {
  if (workLog.length === 0) {
    document.getElementById('work-log-list').innerHTML = '<div class="no-data">No entries yet.</div>';
    return;
  }
  const colors = { payment:'var(--green)', adjustment:'var(--purple)', refund:'var(--red)', task:'var(--blue)', note:'var(--gray-400)', escalate:'var(--amber)', moveBal:'var(--teal)', batch:'var(--navy)', budgetplan:'var(--teal)' };
  let html = workLog.map(e => `
    <div class="log-item">
      <div class="log-dot" style="background:${colors[e.type]||'var(--gray-400)'}"></div>
      <div class="log-content">
        <div class="log-text">${e.text}</div>
        <div class="log-meta">${e.user} · ${e.date} ${e.time}</div>
      </div>
    </div>`).join('');
  document.getElementById('work-log-list').innerHTML = html;
}

// ══ Tab switching ═══════════════════════
function switchTab(tab) {
  currentTab = tab;
  document.querySelectorAll('.subnav-tab').forEach((btn, i) => {
    const tabs = ['account','encounter','worklist','budgetplan'];
    btn.classList.toggle('active', tabs[i] === tab);
  });
  ['account','encounter','worklist','budgetplan'].forEach(t => {
    document.getElementById(`tab-${t}`).style.display = t === tab ? 'block' : 'none';
  });
}

// ══ Service view toggle ═══════════════════
function setServiceView(v) {
  document.querySelectorAll('.view-toggle-btn').forEach(b => b.classList.remove('active'));
  event.target.classList.add('active');
}

// ══ Toast system ════════════════════════
function showToast(type, msg) {
  const container = document.getElementById('toasts');
  const toast = document.createElement('div');
  toast.className = `toast toast-${type}`;
  toast.textContent = msg;
  container.appendChild(toast);
  setTimeout(() => toast.remove(), 3500);
}

// ══ Formatters ══════════════════════════
function fmt(n) {
  if (n == null) return '$0.00';
  return new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD' }).format(n);
}

// ══ Init ════════════════════════════════
document.addEventListener('DOMContentLoaded', () => {
  initSMART();
  // Close modal on overlay click
  document.querySelectorAll('.modal-overlay').forEach(overlay => {
    overlay.addEventListener('click', e => {
      if (e.target === overlay) {
        const id = overlay.id.replace('modal-', '');
        closeModal(id);
      }
    });
  });
});
