import React, { useMemo, useState } from 'react';
import { api, clean } from '../../lib/api.js';
import { Card, Check, DataTable, Field, Input, Modal, PageHeader, Select, Spinner, downloadCsv, useCan, useLoad, useToast } from '../../lib/ui.jsx';

/**
 * A master list in the ecare360plus master layout: count cards (all / active / inactive, click to filter), status and
 * search filter, code badges, a status pill that switches Active / Inactive, and View / Edit buttons per row.
 * fields: [{ key, label, type: 'text'|'number'|'select'|'check', options, required, col, hint, upper }]
 */
export default function MasterCrud({ title, icon, subtitle, listPath, savePath, idKey, columns, fields, blank, saveControl = 'SAVE', extraActions, lookups }) {
  const can = useCan();
  const toast = useToast();
  const [res, loading, reload] = useLoad(() => api.get(listPath));
  const [edit, setEdit] = useState(null);
  const [view, setView] = useState(null);
  const [toggle, setToggle] = useState(null);
  const [busy, setBusy] = useState(false);
  const [search, setSearch] = useState('');
  const [status, setStatus] = useState('all');
  const mayEdit = can(saveControl);
  const singular = title.replace(/ies$/, 'y').replace(/s$/, '').toLowerCase();

  const all = res?.data || [];
  const counts = useMemo(() => ({ all: all.length, active: all.filter((r) => r.isActive).length, inactive: all.filter((r) => !r.isActive).length }), [all]);
  const rows = all
    .filter((r) => status === 'all' || (status === 'active') === !!r.isActive)
    .filter((r) => !search || JSON.stringify(r).toLowerCase().includes(search.toLowerCase()));

  const codeKey = columns.find((c) => /code$/i.test(c.key))?.key;
  const nameKey = columns.find((c) => c.key !== codeKey && /name$/i.test(c.key))?.key || columns[1]?.key;

  const send = async (record) => {
    const missing = fields.find((f) => f.required && (record[f.key] === '' || record[f.key] === null || record[f.key] === undefined));
    if (missing) { toast.err(`${missing.label} is required.`); return false; }
    setBusy(true);
    const r = await api.post(savePath, clean(record));
    setBusy(false);
    return toast.result(r);
  };
  const save = async () => { if (await send(edit)) { setEdit(null); reload(); } };
  const flip = async () => { if (await send({ ...blank, ...toggle, isActive: !toggle.isActive })) { setToggle(null); reload(); } };

  const cols = [
    ...columns.filter((c) => c.key !== 'isActive').map((c) => (c.key === codeKey && !c.render
      ? { ...c, render: (r) => <span className="badge bg-light text-dark border font-monospace px-2 py-1">{r[c.key]}</span> }
      : c)),
    {
      key: 'isActive', label: 'Status', className: 'text-center', sortValue: (r) => (r.isActive ? 1 : 0), render: (r) => (
        <button type="button" className="btn btn-link p-0 text-decoration-none" disabled={!mayEdit}
                title={mayEdit ? `Click to make ${r.isActive ? 'inactive' : 'active'}` : undefined} onClick={() => setToggle(r)}>
          {r.isActive
            ? <span className="badge bg-success-subtle text-success border border-success-subtle px-3 py-1 rounded-pill"><i className="bi bi-check-circle-fill me-1"></i>Active</span>
            : <span className="badge bg-danger-subtle text-danger border border-danger-subtle px-3 py-1 rounded-pill"><i className="bi bi-x-circle-fill me-1"></i>Inactive</span>}
        </button>
      )
    },
    {
      key: '__act', label: 'Actions', sort: false, className: 'text-end pe-3', render: (r) => (
        <div className="btn-group btn-group-sm shadow-sm" role="group">
          {extraActions && extraActions(r)}
          <button type="button" className="btn btn-outline-info" title="View details" onClick={() => setView(r)}><i className="bi bi-eye"></i></button>
          {mayEdit && <button type="button" className="btn btn-outline-primary" title={`Edit ${singular}`} onClick={() => setEdit({ ...blank, ...r })}><i className="bi bi-pencil"></i></button>}
        </div>
      )
    }
  ];

  const kpi = (key, label, cls, iconCls) => (
    <div className="col-md-4" key={key}>
      <button type="button" onClick={() => setStatus(key)}
              className={`card border-0 shadow-sm h-100 w-100 text-start hr-kpi ${status === key ? `border-start border-4 ${cls.border} ${cls.bg}` : ''}`}>
        <div className="card-body p-3 d-flex align-items-center justify-content-between w-100">
          <div>
            <span className="text-muted small fw-semibold text-uppercase d-block">{label}</span>
            <h3 className={`fw-bold mb-0 ${cls.text}`}>{counts[key]}</h3>
            <span className="small text-muted">{key === 'all' ? `${singular} records` : `of ${counts.all}`}</span>
          </div>
          <div className={`${cls.icon} text-white rounded-3 shadow-sm d-flex align-items-center justify-content-center`} style={{ width: 48, height: 48 }}>
            <i className={`bi ${iconCls} fs-4`}></i>
          </div>
        </div>
      </button>
    </div>
  );

  const fieldInput = (f, rec, setRec, readOnly) => (f.type === 'check'
    ? <div key={f.key} className={f.col || 'col-md-6'}><Check id={(readOnly ? 'v-' : 'f-') + f.key} label={f.label} checked={rec[f.key]} disabled={readOnly} onChange={(v) => setRec((x) => ({ ...x, [f.key]: v }))} /></div>
    : <Field key={f.key} label={f.label} required={!readOnly && f.required} hint={readOnly ? undefined : f.hint} col={f.col || 'col-md-6'}>
        {f.type === 'select'
          ? <Select value={rec[f.key]} disabled={readOnly} onChange={(v) => setRec((x) => ({ ...x, [f.key]: v }))} options={typeof f.options === 'function' ? f.options(lookups) : f.options} allowEmpty={!f.required} />
          : <Input type={f.type || 'text'} value={rec[f.key]} disabled={readOnly || (f.key === codeKey && !!rec[idKey] && f.lockOnEdit)}
                   onChange={(v) => setRec((x) => ({ ...x, [f.key]: f.upper ? v.toUpperCase() : v }))} />}
      </Field>);

  return (
    <>
      <PageHeader icon={icon} title={title} subtitle={subtitle}>
        <button className="btn btn-sm btn-outline-emr" disabled={!rows.length} onClick={() => downloadCsv(`${title.toLowerCase().replace(/\W+/g, '-')}.csv`, columns, rows)}><i className="bi bi-download me-1"></i>Export</button>
        {mayEdit && <button className="btn btn-sm btn-emr" onClick={() => setEdit({ ...blank })}><i className="bi bi-plus-lg me-1"></i>Add {singular}</button>}
      </PageHeader>

      {!loading && res?.success && (
        <div className="row g-3 mb-3">
          {kpi('all', `All ${title.toLowerCase()}`, { text: 'text-primary', border: 'border-primary', bg: 'bg-primary-subtle', icon: 'bg-primary' }, 'bi-collection')}
          {kpi('active', 'Active', { text: 'text-success', border: 'border-success', bg: 'bg-success-subtle', icon: 'bg-success' }, 'bi-check-circle')}
          {kpi('inactive', 'Inactive', { text: 'text-danger', border: 'border-danger', bg: 'bg-danger-subtle', icon: 'bg-danger' }, 'bi-x-circle')}
        </div>
      )}

      <Card>
        <div className="hr-filters mb-3">
          <div className="btn-group btn-group-sm" role="group" aria-label="Status">
            {[['all', 'All'], ['active', 'Active'], ['inactive', 'Inactive']].map(([k, l]) => (
              <button key={k} type="button" className={`btn ${status === k ? 'btn-emr' : 'btn-outline-emr'}`} onClick={() => setStatus(k)}>{l} <span className="opacity-75">({counts[k]})</span></button>
            ))}
          </div>
          <div className="input-group input-group-sm" style={{ width: 340 }}>
            <span className="input-group-text bg-light"><i className="bi bi-search text-muted"></i></span>
            <input className="form-control" style={{ maxWidth: 'none' }} placeholder="Search by name or code" value={search} onChange={(e) => setSearch(e.target.value)} />
          </div>
          {(search || status !== 'all') && <button className="btn btn-sm btn-outline-secondary" title="Reset filters" onClick={() => { setSearch(''); setStatus('all'); }}><i className="bi bi-arrow-counterclockwise"></i></button>}
          <span className="small text-muted ms-auto">{rows.length} shown</span>
        </div>
        {loading ? <Spinner /> : !res?.success ? <div className="alert alert-danger">{res?.message}</div> :
          <DataTable columns={cols} rows={rows} keyField={idKey} empty={{ text: `No ${title.toLowerCase()} match the filter.` }} />}
      </Card>

      {edit && (
        <Modal title={`${edit[idKey] ? 'Edit' : 'Add'} ${singular}`} onClose={() => setEdit(null)}
               footer={<><button className="btn btn-sm btn-outline-secondary" onClick={() => setEdit(null)}>Cancel</button>
                 <button className="btn btn-sm btn-emr" disabled={busy} onClick={save}>{busy && <span className="spinner-border spinner-border-sm me-1"></span>}Save</button></>}>
          <div className="row g-3">{fields.map((f) => fieldInput(f, edit, setEdit, false))}</div>
        </Modal>
      )}

      {view && (
        <Modal title={`${view[nameKey] ?? ''}${codeKey ? ` · ${view[codeKey]}` : ''}`} onClose={() => setView(null)}
               footer={<><button className="btn btn-sm btn-outline-secondary" onClick={() => setView(null)}>Close</button>
                 {mayEdit && <button className="btn btn-sm btn-emr" onClick={() => { setEdit({ ...blank, ...view }); setView(null); }}><i className="bi bi-pencil me-1"></i>Edit</button>}</>}>
          <div className="row g-3">{fields.map((f) => fieldInput(f, view, () => {}, true))}</div>
          {columns.some((c) => /count$/i.test(c.key)) && (
            <div className="d-flex gap-2 flex-wrap mt-3">
              {columns.filter((c) => /count$/i.test(c.key)).map((c) => <span key={c.key} className="badge bg-light text-dark border px-2 py-1">{c.label}: {view[c.key] ?? 0}</span>)}
            </div>
          )}
        </Modal>
      )}

      {toggle && (
        <Modal title={toggle.isActive ? `Make ${singular} inactive?` : `Make ${singular} active?`} onClose={() => setToggle(null)}
               footer={<><button className="btn btn-sm btn-outline-secondary" onClick={() => setToggle(null)}>Cancel</button>
                 <button className={`btn btn-sm ${toggle.isActive ? 'btn-danger' : 'btn-success'}`} disabled={busy} onClick={flip}>
                   {toggle.isActive ? 'Make inactive' : 'Make active'}</button></>}>
          <p className="mb-0">
            <b>{toggle[nameKey]}</b>{codeKey && <> (<code>{toggle[codeKey]}</code>)</>}{' '}
            {toggle.isActive ? 'will no longer be offered in lists. Existing records that use it are kept.' : 'will be offered in lists again.'}
          </p>
        </Modal>
      )}
    </>
  );
}

/** Kept for the pages' column lists; MasterCrud draws its own Status column in its place. */
export const activeColumn = { key: 'isActive', label: 'Status' };
