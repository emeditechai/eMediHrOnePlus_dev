import React, { useState } from 'react';
import { api, clean } from '../../lib/api.js';
import { Card, Check, DataTable, Field, Input, Modal, PageHeader, Select, Spinner, downloadCsv, useCan, useLoad, useToast } from '../../lib/ui.jsx';

/**
 * List + add/edit dialog for one master. fields: [{ key, label, type: 'text'|'number'|'select'|'check', options, required, col, hint }]
 */
export default function MasterCrud({ title, icon, subtitle, listPath, savePath, idKey, columns, fields, blank, saveControl = 'SAVE', extraActions, lookups }) {
  const can = useCan();
  const toast = useToast();
  const [res, loading, reload] = useLoad(() => api.get(listPath));
  const [edit, setEdit] = useState(null);
  const [busy, setBusy] = useState(false);
  const [filter, setFilter] = useState('');
  const mayEdit = can(saveControl);

  const rows = (res?.data || []).filter((r) => !filter || JSON.stringify(r).toLowerCase().includes(filter.toLowerCase()));

  const save = async () => {
    const missing = fields.find((f) => f.required && (edit[f.key] === '' || edit[f.key] === null || edit[f.key] === undefined));
    if (missing) return toast.err(`${missing.label} is required.`);
    setBusy(true);
    const r = await api.post(savePath, clean(edit));
    setBusy(false);
    if (toast.result(r)) { setEdit(null); reload(); }
  };

  const cols = [
    ...columns,
    ...(mayEdit || extraActions ? [{
      key: '__act', label: '', sort: false, className: 'text-end', render: (r) => (
        <div className="d-flex justify-content-end gap-1">
          {extraActions && extraActions(r)}
          {mayEdit && <button className="btn btn-sm btn-outline-emr" onClick={() => setEdit({ ...blank, ...r })}><i className="bi bi-pencil"></i></button>}
        </div>
      )
    }] : [])
  ];

  return (
    <>
      <PageHeader icon={icon} title={title} subtitle={subtitle}>
        <button className="btn btn-sm btn-outline-emr" disabled={!rows.length} onClick={() => downloadCsv(`${title.toLowerCase().replace(/\W+/g, '-')}.csv`, columns, rows)}><i className="bi bi-download me-1"></i>Export</button>
        {mayEdit && <button className="btn btn-sm btn-emr" onClick={() => setEdit({ ...blank })}><i className="bi bi-plus-lg me-1"></i>Add</button>}
      </PageHeader>
      <Card actions={<div className="input-group input-group-sm" style={{ width: 260 }}><span className="input-group-text"><i className="bi bi-search"></i></span>
        <input className="form-control" placeholder="Filter" value={filter} onChange={(e) => setFilter(e.target.value)} /></div>}>
        {loading ? <Spinner /> : !res?.success ? <div className="alert alert-danger">{res?.message}</div> :
          <DataTable columns={cols} rows={rows} keyField={idKey} empty={{ text: 'No records yet.' }} />}
      </Card>
      {edit && (
        <Modal title={`${edit[idKey] ? 'Edit' : 'Add'} ${title.replace(/s$/, '').toLowerCase()}`} onClose={() => setEdit(null)}
               footer={<><button className="btn btn-sm btn-outline-secondary" onClick={() => setEdit(null)}>Cancel</button>
                 <button className="btn btn-sm btn-emr" disabled={busy} onClick={save}>{busy && <span className="spinner-border spinner-border-sm me-1"></span>}Save</button></>}>
          <div className="row g-3">
            {fields.map((f) => (
              f.type === 'check'
                ? <div key={f.key} className={f.col || 'col-md-6'}><Check id={'f-' + f.key} label={f.label} checked={edit[f.key]} onChange={(v) => setEdit((x) => ({ ...x, [f.key]: v }))} /></div>
                : <Field key={f.key} label={f.label} required={f.required} hint={f.hint} col={f.col || 'col-md-6'}>
                    {f.type === 'select'
                      ? <Select value={edit[f.key]} onChange={(v) => setEdit((x) => ({ ...x, [f.key]: v }))} options={typeof f.options === 'function' ? f.options(lookups) : f.options} allowEmpty={!f.required} />
                      : <Input type={f.type || 'text'} value={edit[f.key]} onChange={(v) => setEdit((x) => ({ ...x, [f.key]: f.upper ? v.toUpperCase() : v }))} />}
                  </Field>
            ))}
          </div>
        </Modal>
      )}
    </>
  );
}

export const activeColumn = { key: 'isActive', label: 'Active', render: (r) => (r.isActive ? <span className="hr-badge d-V">Active</span> : <span className="hr-badge s-exited">Inactive</span>) };
