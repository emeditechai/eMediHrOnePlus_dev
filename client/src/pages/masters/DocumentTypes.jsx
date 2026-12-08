import React, { useEffect, useState } from 'react';
import { api } from '../../lib/api.js';
import { Card, PageHeader, Select, Spinner, StickyActions, Tabs, useCan, useLoad, useToast } from '../../lib/ui.jsx';
import MasterCrud, { activeColumn } from './MasterCrud.jsx';

const CATEGORIES = ['IDENTITY', 'EDUCATION', 'REGISTRATION', 'EXPERIENCE', 'TRAINING', 'MEDICAL', 'VERIFICATION', 'OTHER']
  .map((c) => ({ value: c, label: c.charAt(0) + c.slice(1).toLowerCase() }));
const tick = (v) => (v ? <i className="bi bi-check-lg text-success"></i> : '');

export default function DocumentTypes({ title, icon }) {
  const [tab, setTab] = useState('checklist');
  return (
    <>
      <Tabs active={tab} onChange={setTab} tabs={[
        { key: 'checklist', label: 'Checklists by designation', icon: 'bi-card-checklist' },
        { key: 'types', label: 'Document types', icon: 'bi-file-earmark-text' }
      ]} />
      {tab === 'types' ? (
        <MasterCrud title="Document types" icon={icon} subtitle="Kinds of documents an employee may need to provide" listPath="masters/document-types"
          savePath="masters/document-types" idKey="documentTypeId"
          blank={{ documentTypeId: 0, docCode: '', docName: '', category: 'EDUCATION', hasNumber: false, hasExpiry: false, issuingBody: '', originalRequired: false, isActive: true }}
          columns={[
            { key: 'docCode', label: 'Code' }, { key: 'docName', label: 'Document' },
            { key: 'category', label: 'Category', render: (r) => r.category.charAt(0) + r.category.slice(1).toLowerCase() },
            { key: 'issuingBody', label: 'Issued by' }, { key: 'hasNumber', label: 'Number', render: (r) => tick(r.hasNumber) },
            { key: 'hasExpiry', label: 'Expires', render: (r) => tick(r.hasExpiry) }, { key: 'originalRequired', label: 'Original to be seen', render: (r) => tick(r.originalRequired) },
            activeColumn
          ]}
          fields={[
            { key: 'docCode', label: 'Code', required: true, upper: true, col: 'col-md-4' }, { key: 'docName', label: 'Name', required: true, col: 'col-md-8' },
            { key: 'category', label: 'Category', type: 'select', options: CATEGORIES, required: true }, { key: 'issuingBody', label: 'Issued by' },
            { key: 'hasNumber', label: 'Has a number (registration / certificate no.)', type: 'check' }, { key: 'hasExpiry', label: 'Expires (renewal alerts)', type: 'check' },
            { key: 'originalRequired', label: 'Original must be seen', type: 'check' }, { key: 'isActive', label: 'Active', type: 'check' }
          ]} />
      ) : <Checklists title={title} icon={icon} />}
    </>
  );
}

function Checklists({ title, icon }) {
  const can = useCan();
  const toast = useToast();
  const [designations] = useLoad(() => api.get('masters/designations'));
  const [designationId, setDesignationId] = useState('0');
  const [rows, setRows] = useState(null);
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    setRows(null);
    api.get(`masters/checklist/${designationId}`).then((r) => setRows(r.success ? r.data : []));
  }, [designationId]);

  const upd = (i, k, v) => setRows((x) => x.map((r, j) => (j === i ? { ...r, [k]: v } : r)));
  const save = async () => {
    setBusy(true);
    const items = rows.filter((r) => r.isRequired).map((r) => ({ documentTypeId: r.documentTypeId, isMandatory: !!r.isMandatory, graceDays: Number(r.graceDays) || 0 }));
    const res = await api.post(`masters/checklist/${designationId}`, items);
    setBusy(false);
    toast.result(res);
  };
  const options = [{ value: '0', label: 'All employees (every designation)' },
    ...(designations?.data || []).filter((d) => d.isActive).map((d) => ({ value: String(d.designationId), label: `${d.designationName} (${d.roleFamily.toLowerCase()})` }))];
  const mayEdit = can('SAVE');

  return (
    <>
      <PageHeader icon={icon} title={title} subtitle="Which documents each role must provide before joining (grace 0) or within some days after">
        {mayEdit && <button className="btn btn-sm btn-emr" disabled={busy || !rows} onClick={save}><i className="bi bi-check2 me-1"></i>Save checklist</button>}
      </PageHeader>
      <Card actions={<div style={{ minWidth: 320 }}><Select value={designationId} onChange={setDesignationId} options={options} allowEmpty={false} /></div>}
            title={designationId === '0' ? 'Required from every employee' : 'Required for this designation (in addition to the common list)'}>
        {!rows ? <Spinner /> : (
          <div className="table-responsive">
            <table className="table hr-table">
              <thead><tr><th style={{ width: 90 }}>Required</th><th>Document</th><th>Category</th><th style={{ width: 110 }}>Mandatory</th><th style={{ width: 170 }}>Grace after joining (days)</th></tr></thead>
              <tbody>
                {rows.map((r, i) => (
                  <tr key={r.documentTypeId} className={r.isRequired ? '' : 'text-muted'}>
                    <td><input type="checkbox" className="form-check-input" checked={!!r.isRequired} disabled={!mayEdit} onChange={(e) => upd(i, 'isRequired', e.target.checked)} /></td>
                    <td className="fw-semibold">{r.docName}<div className="small text-muted fw-normal">{r.docCode}</div></td>
                    <td>{r.category.charAt(0) + r.category.slice(1).toLowerCase()}</td>
                    <td><input type="checkbox" className="form-check-input" checked={!!r.isMandatory} disabled={!mayEdit || !r.isRequired} onChange={(e) => upd(i, 'isMandatory', e.target.checked)} /></td>
                    <td><input type="number" min={0} className="form-control form-control-sm" value={r.graceDays} disabled={!mayEdit || !r.isRequired} onChange={(e) => upd(i, 'graceDays', e.target.value)} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
        {mayEdit && rows && (
          <StickyActions hint={`${rows.filter((r) => r.isRequired).length} document(s) required`}>
            <button className="btn btn-sm btn-emr px-4" disabled={busy} onClick={save}><i className="bi bi-check2 me-1"></i>Save checklist</button>
          </StickyActions>
        )}
      </Card>
    </>
  );
}
