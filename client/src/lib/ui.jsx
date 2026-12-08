import React, { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';

// ── page context: allowed controls of this page, the user ─────────────────────────────────────
export const PageContext = createContext({ controls: [], user: {} });
export function useCan() {
  const { controls } = useContext(PageContext);
  return useCallback((code) => controls.includes('*') || controls.includes(code), [controls]);
}

// ── toasts ─────────────────────────────────────────────────────────────────────────────────────
const ToastContext = createContext(() => {});
export function ToastProvider({ children }) {
  const [items, setItems] = useState([]);
  const push = useCallback((kind, text) => {
    const id = Math.random().toString(36).slice(2);
    setItems((x) => [...x, { id, kind, text }]);
    setTimeout(() => setItems((x) => x.filter((t) => t.id !== id)), kind === 'err' ? 7000 : 3500);
  }, []);
  return (
    <ToastContext.Provider value={push}>
      {children}
      <div className="hr-toasts" aria-live="polite">
        {items.map((t) => (
          <div key={t.id} className={`hr-toast ${t.kind}`}>
            <i className={`bi ${t.kind === 'ok' ? 'bi-check-circle-fill' : t.kind === 'err' ? 'bi-exclamation-triangle-fill' : 'bi-info-circle-fill'}`}></i>
            <span>{t.text}</span>
          </div>
        ))}
      </div>
    </ToastContext.Provider>
  );
}
export function useToast() {
  const push = useContext(ToastContext);
  return useMemo(() => ({
    ok: (t) => push('ok', t),
    err: (t) => push('err', t),
    info: (t) => push('info', t),
    /** shows the API response message; returns whether it succeeded */
    result: (res, okText) => {
      if (res?.success) push('ok', res.message || okText || 'Saved.');
      else push('err', res?.message || 'Something went wrong.');
      return !!res?.success;
    }
  }), [push]);
}

// ── layout pieces ──────────────────────────────────────────────────────────────────────────────
export function PageHeader({ icon, title, subtitle, children }) {
  const ref = useStuck();
  return (
    <div className="hr-page-head" ref={ref}>
      <div className="hr-page-title">
        <span className="hr-page-icon"><i className={`bi ${icon || 'bi-grid'}`}></i></span>
        <div>
          <h1>{title}</h1>
          {subtitle && <small>{subtitle}</small>}
        </div>
      </div>
      <div className="d-flex gap-2 flex-wrap">{children}</div>
    </div>
  );
}

/** Marks a sticky header "is-stuck" (shadow, compact) once the page has scrolled under it. */
export function useStuck() {
  // a callback ref: the header may first appear after a loading state, and the listener must attach then
  const [el, ref] = useState(null);
  useEffect(() => {
    if (!el) return undefined;
    const top = () => parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--hr-top')) || 0;
    const check = () => el.classList.toggle('is-stuck', window.scrollY > 4 && el.getBoundingClientRect().top <= top() + 1);
    check();
    window.addEventListener('scroll', check, { passive: true });
    window.addEventListener('resize', check);
    return () => { window.removeEventListener('scroll', check); window.removeEventListener('resize', check); };
  }, [el]);
  return ref;
}

/** Save / cancel bar at the foot of a long form; it stays on screen while the form scrolls. */
export function StickyActions({ hint, children }) {
  return <div className="hr-sticky-actions">{hint && <span className="hint">{hint}</span>}{children}</div>;
}

export function Card({ title, actions, children, accent, bodyClass = '' }) {
  return (
    <div className={`hr-card ${accent ? 'accent' : ''}`}>
      {(title || actions) && (
        <div className="hr-card-head">
          {title && <h2>{title}</h2>}
          {actions && <div className="d-flex gap-2 flex-wrap align-items-center">{actions}</div>}
        </div>
      )}
      <div className={`hr-card-body ${bodyClass}`}>{children}</div>
    </div>
  );
}

export function Spinner({ text = 'Loading…' }) {
  return <div className="hr-loading"><div className="spinner-border spinner-border-sm text-primary"></div><span>{text}</span></div>;
}

export function Empty({ icon = 'bi-inbox', text = 'Nothing to show.' }) {
  return <div className="hr-empty"><i className={`bi ${icon}`}></i>{text}</div>;
}

export function Modal({ title, onClose, children, footer, wide }) {
  useEffect(() => {
    const onKey = (e) => e.key === 'Escape' && onClose();
    document.addEventListener('keydown', onKey);
    document.body.style.overflow = 'hidden';
    return () => { document.removeEventListener('keydown', onKey); document.body.style.overflow = ''; };
  }, [onClose]);
  return (
    <div className="hr-modal-backdrop" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div className={`hr-modal ${wide ? 'wide' : ''}`} role="dialog" aria-modal="true" aria-label={title}>
        <div className="hr-modal-head">
          <h3>{title}</h3>
          <button type="button" className="btn-close" onClick={onClose} aria-label="Close"></button>
        </div>
        <div className="hr-modal-body">{children}</div>
        {footer && <div className="hr-modal-foot">{footer}</div>}
      </div>
    </div>
  );
}

export function Tabs({ tabs, active, onChange }) {
  return (
    <ul className="nav nav-tabs mb-3 flex-nowrap" style={{ overflowX: 'auto', overflowY: 'hidden', scrollbarWidth: 'thin' }}>
      {tabs.map((t) => (
        <li className="nav-item" key={t.key}>
          <button type="button" className={`nav-link text-nowrap ${active === t.key ? 'active' : ''}`} onClick={() => onChange(t.key)}>
            {t.icon && <i className={`bi ${t.icon} me-1`}></i>}{t.label}
            {t.badge ? <span className="badge rounded-pill text-bg-danger ms-1">{t.badge}</span> : null}
          </button>
        </li>
      ))}
    </ul>
  );
}

// ── form fields ────────────────────────────────────────────────────────────────────────────────
export function Field({ label, required, hint, col = 'col-md-4', children }) {
  return (
    <div className={`hr-field ${col}`}>
      <label className="form-label">{label}{required && <span className="req">*</span>}</label>
      {children}
      {hint && <div className="form-text">{hint}</div>}
    </div>
  );
}

export function Input({ value, onChange, type = 'text', ...rest }) {
  const v = value === null || value === undefined ? '' : type === 'date' ? String(value).slice(0, 10) : value;
  return <input className="form-control form-control-sm" type={type} value={v} onChange={(e) => onChange(e.target.value)} {...rest} />;
}

export function Select({ value, onChange, options, placeholder = '— Select —', allowEmpty = true, ...rest }) {
  return (
    <select className="form-select form-select-sm" value={value ?? ''} onChange={(e) => onChange(e.target.value)} {...rest}>
      {allowEmpty && <option value="">{placeholder}</option>}
      {options.map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
    </select>
  );
}

export function Check({ label, checked, onChange, disabled, id }) {
  const fid = id || 'c' + label.replace(/\W/g, '');
  return (
    <div className="form-check form-switch">
      <input className="form-check-input" type="checkbox" id={fid} checked={!!checked} disabled={disabled} onChange={(e) => onChange(e.target.checked)} />
      <label className="form-check-label small" htmlFor={fid}>{label}</label>
    </div>
  );
}

// ── table with sorting and paging ──────────────────────────────────────────────────────────────
export function DataTable({ columns, rows, keyField, empty, onRowClick, sortable = true }) {
  const [sort, setSort] = useState(null);
  const sorted = useMemo(() => {
    if (!sort) return rows;
    const col = columns.find((c) => c.key === sort.key);
    const val = col?.sortValue || ((r) => r[sort.key]);
    return [...rows].sort((a, b) => {
      const x = val(a), y = val(b);
      if (x === y) return 0;
      if (x === null || x === undefined) return 1;
      if (y === null || y === undefined) return -1;
      return (x > y ? 1 : -1) * (sort.dir === 'asc' ? 1 : -1);
    });
  }, [rows, sort, columns]);
  const click = (c) => {
    if (!sortable || c.sort === false) return;
    setSort((s) => (s && s.key === c.key ? { key: c.key, dir: s.dir === 'asc' ? 'desc' : 'asc' } : { key: c.key, dir: 'asc' }));
  };
  if (!rows.length) return <Empty {...(empty || {})} />;
  return (
    <div className="table-responsive">
      <table className="table hr-table">
        <thead>
          <tr>
            {columns.map((c) => (
              <th key={c.key} className={`${sortable && c.sort !== false ? 'sortable' : ''} ${c.className || ''}`} onClick={() => click(c)}>
                {c.label}
                {sort?.key === c.key && <i className={`bi ${sort.dir === 'asc' ? 'bi-caret-up-fill' : 'bi-caret-down-fill'} ms-1`}></i>}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {sorted.map((r, i) => (
            <tr key={keyField ? r[keyField] : i} onClick={onRowClick ? () => onRowClick(r) : undefined} style={onRowClick ? { cursor: 'pointer' } : undefined}>
              {columns.map((c) => <td key={c.key} className={c.className || ''}>{c.render ? c.render(r) : fmtCell(r[c.key])}</td>)}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

export function Pager({ page, pageSize, total, onPage }) {
  const pages = Math.max(1, Math.ceil(total / pageSize));
  if (total <= pageSize) return <div className="small text-muted">{total} record{total === 1 ? '' : 's'}</div>;
  return (
    <div className="d-flex justify-content-between align-items-center flex-wrap gap-2">
      <div className="small text-muted">{(page - 1) * pageSize + 1}–{Math.min(page * pageSize, total)} of {total}</div>
      <ul className="pagination pagination-sm m-0">
        <li className={`page-item ${page <= 1 ? 'disabled' : ''}`}><button className="page-link" onClick={() => onPage(page - 1)}>‹</button></li>
        {Array.from({ length: Math.min(pages, 7) }, (_, i) => {
          const start = Math.max(1, Math.min(page - 3, pages - 6));
          const p = start + i;
          return <li key={p} className={`page-item ${p === page ? 'active' : ''}`}><button className="page-link" onClick={() => onPage(p)}>{p}</button></li>;
        })}
        <li className={`page-item ${page >= pages ? 'disabled' : ''}`}><button className="page-link" onClick={() => onPage(page + 1)}>›</button></li>
      </ul>
    </div>
  );
}

// ── formatting ─────────────────────────────────────────────────────────────────────────────────
const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
export function fmtDate(v) {
  if (!v) return '';
  const s = String(v);
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(s);
  if (!m) return s;
  return `${m[3]} ${MONTHS[Number(m[2]) - 1]} ${m[1]}`;
}
export function fmtDateTime(v) {
  if (!v) return '';
  const d = new Date(v);
  return isNaN(d) ? String(v) : `${fmtDate(v)} ${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
}
function fmtCell(v) {
  if (v === null || v === undefined) return '';
  if (typeof v === 'boolean') return v ? 'Yes' : 'No';
  if (typeof v === 'string' && /^\d{4}-\d{2}-\d{2}T/.test(v)) return fmtDate(v);
  return String(v);
}
export const today = () => new Date().toISOString().slice(0, 10);

export const STATUS_LABEL = { ONBOARDING: 'Onboarding', PROBATION: 'Probation', CONFIRMED: 'Confirmed', NOTICE: 'On notice', EXITED: 'Exited' };
export function StatusBadge({ status }) {
  return <span className={`hr-badge s-${(status || '').toLowerCase()}`}>{STATUS_LABEL[status] || status}</span>;
}
export const DOC_LABEL = { M: 'Missing', P: 'Awaiting verification', V: 'Verified', R: 'Rejected', W: 'Waived', E: 'Expired' };
export function DocBadge({ status }) {
  return <span className={`hr-badge d-${status}`}>{DOC_LABEL[status] || status}</span>;
}
export function initials(name) {
  return (name || '?').split(/\s+/).filter(Boolean).slice(0, 2).map((p) => p[0]).join('').toUpperCase();
}
export const opts = (list, label = 'name', value = 'id') => (list || []).map((x) => ({ value: x[value], label: x[label] }));

/** CSV download of rows (opens in Excel). */
export function downloadCsv(fileName, columns, rows) {
  const esc = (v) => {
    const s = v === null || v === undefined ? '' : String(v);
    return /[",\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
  };
  const lines = [columns.map((c) => esc(c.label)).join(',')]
    .concat(rows.map((r) => columns.map((c) => esc(c.csv ? c.csv(r) : fmtCell(r[c.key]))).join(',')));
  const blob = new Blob(['﻿' + lines.join('\r\n')], { type: 'text/csv;charset=utf-8' });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = fileName;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}

/** Loads once (and again on reload()); returns [data, loading, reload]. */
export function useLoad(loader, deps = []) {
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [tick, setTick] = useState(0);
  useEffect(() => {
    let alive = true;
    setLoading(true);
    loader().then((d) => { if (alive) { setData(d); setLoading(false); } });
    return () => { alive = false; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [...deps, tick]);
  return [data, loading, () => setTick((t) => t + 1)];
}
