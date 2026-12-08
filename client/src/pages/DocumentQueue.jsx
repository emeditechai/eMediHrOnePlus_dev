import React, { useState } from 'react';
import { api, go } from '../lib/api.js';
import {
  Card, DataTable, DocBadge, Field, Input, Modal, PageHeader, Select, Spinner, StatusBadge, downloadCsv, fmtDate, fmtDateTime, opts, useCan, useLoad, useToast
} from '../lib/ui.jsx';

const MODES = [
  { key: 'PENDING', label: 'Awaiting verification', icon: 'bi-hourglass-split' },
  { key: 'MISSING', label: 'Missing / rejected', icon: 'bi-x-octagon' },
  { key: 'EXPIRING', label: 'Expiring soon', icon: 'bi-alarm' },
  { key: 'EXPIRED', label: 'Expired', icon: 'bi-exclamation-octagon' }
];
const METHODS = [
  { value: 'ORIGINAL_SEEN', label: 'Original seen, copy attested' },
  { value: 'COUNCIL_REGISTER', label: "Checked on the council's online register" },
  { value: 'UNIVERSITY', label: 'Confirmed with the university / board' },
  { value: 'PREV_EMPLOYER', label: 'Confirmed with the previous employer' },
  { value: 'BGV_AGENCY', label: 'Background verification agency report' },
  { value: 'DIGILOCKER', label: 'DigiLocker / issuer portal' }
];

export default function DocumentQueue({ title, icon }) {
  const can = useCan();
  const [mode, setMode] = useState('PENDING');
  const [branchId, setBranchId] = useState('');
  const [days, setDays] = useState(90);
  const [lookups] = useLoad(() => api.get('employees/lookups'));
  const [res, loading, reload] = useLoad(() => api.get('documents/queue', { mode, branchId, days }), [mode, branchId, days]);
  const [verify, setVerify] = useState(null);
  const rows = res?.data || [];

  const columns = [
    { key: 'fullName', label: 'Employee', render: (r) => <><a href="#" onClick={(e) => { e.preventDefault(); go('employee', r.employeeId, 'documents'); }} className="fw-semibold">{r.fullName}</a><div className="small text-muted">{r.employeeCode} · {r.designationName}</div></> },
    { key: 'branchName', label: 'Branch' },
    { key: 'docName', label: 'Document', render: (r) => <>{r.docName}{r.isMandatory ? <span className="badge text-bg-light border ms-1">Mandatory</span> : null}<div className="small text-muted">{r.documentNo}</div></> },
    { key: 'employeeStatus', label: 'Employee status', render: (r) => <StatusBadge status={r.employeeStatus} /> },
    mode === 'PENDING'
      ? { key: 'uploadedDate', label: 'Uploaded', render: (r) => <>{fmtDateTime(r.uploadedDate)}<div className="small text-muted">{r.ageDays} day(s) waiting</div></> }
      : mode === 'MISSING'
        ? { key: 'graceDays', label: 'Grace', render: (r) => (r.graceDays ? `${r.graceDays} days after joining` : 'Needed before joining') }
        : { key: 'expiryDate', label: 'Valid until', render: (r) => <>{fmtDate(r.expiryDate)}<div className={`small ${r.daysToExpiry < 0 ? 'text-danger' : 'text-muted'}`}>{r.daysToExpiry < 0 ? `${-r.daysToExpiry} days ago` : `in ${r.daysToExpiry} days`}</div></> },
    { key: 'docStatus', label: 'State', render: (r) => <DocBadge status={r.docStatus} /> },
    {
      key: 'act', label: '', sort: false, className: 'text-end', render: (r) => (
        <div className="d-flex gap-1 justify-content-end">
          {r.employeeDocumentId && <a className="btn btn-sm btn-outline-secondary" target="_blank" rel="noreferrer" href={api.fileUrl(`documents/${r.employeeDocumentId}/file`)} title="View"><i className="bi bi-eye"></i></a>}
          {can('VERIFY') && r.docStatus === 'P' && <button className="btn btn-sm btn-emr" onClick={() => setVerify(r)}>Verify</button>}
          {mode !== 'PENDING' && <button className="btn btn-sm btn-outline-emr" onClick={() => go('employee', r.employeeId, 'documents')}>Open</button>}
        </div>
      )
    }
  ];

  return (
    <>
      <PageHeader icon={icon} title={title} subtitle="Qualifications, council registrations and other mandatory documents, by role">
        <button className="btn btn-sm btn-outline-emr" disabled={!rows.length}
                onClick={() => downloadCsv(`documents-${mode.toLowerCase()}.csv`, columns.filter((c) => c.key !== 'act'), rows)}><i className="bi bi-download me-1"></i>Export</button>
      </PageHeader>
      <Card>
        <div className="d-flex flex-wrap gap-2 mb-3 align-items-center">
          <div className="btn-group btn-group-sm flex-wrap" role="group">
            {MODES.map((m) => (
              <button key={m.key} type="button" className={`btn ${mode === m.key ? 'btn-emr' : 'btn-outline-emr'}`} onClick={() => setMode(m.key)}>
                <i className={`bi ${m.icon} me-1`}></i>{m.label}
              </button>
            ))}
          </div>
          <div style={{ minWidth: 200 }}><Select value={branchId} onChange={setBranchId} options={opts(lookups?.data?.branches)} placeholder="All branches" /></div>
          {mode === 'EXPIRING' && <div className="d-flex align-items-center gap-1 small">within <input type="number" className="form-control form-control-sm" style={{ width: 80 }} value={days} min={1} max={365} onChange={(e) => setDays(e.target.value || 90)} /> days</div>}
        </div>
        {loading ? <Spinner /> : !res?.success ? <div className="alert alert-danger">{res?.message}</div> :
          <DataTable columns={columns} rows={rows} empty={{ icon: 'bi-check2-all', text: 'Nothing here.' }} />}
      </Card>
      {verify && <VerifyModal doc={verify} onClose={() => setVerify(null)} onDone={() => { setVerify(null); reload(); }} />}
    </>
  );
}

function VerifyModal({ doc, onClose, onDone }) {
  const toast = useToast();
  const [m, setM] = useState({ method: 'ORIGINAL_SEEN', remarks: '' });
  const [busy, setBusy] = useState(false);
  const send = async (status) => {
    if (status !== 'V' && !m.remarks.trim()) return toast.err('Give the reason for rejecting or waiving.');
    setBusy(true);
    const res = await api.post(`documents/${doc.employeeDocumentId}/verify`, { status, method: status === 'V' ? m.method : null, remarks: m.remarks });
    setBusy(false);
    if (toast.result(res)) onDone();
  };
  return (
    <Modal title={`Verify: ${doc.docName}`} onClose={onClose} wide
           footer={<>
             <button className="btn btn-sm btn-outline-secondary me-auto" onClick={onClose}>Cancel</button>
             <button className="btn btn-sm btn-outline-secondary" disabled={busy} onClick={() => send('W')}>Waive</button>
             <button className="btn btn-sm btn-outline-danger" disabled={busy} onClick={() => send('R')}>Reject</button>
             <button className="btn btn-sm btn-emr" disabled={busy} onClick={() => send('V')}><i className="bi bi-patch-check me-1"></i>Verified</button>
           </>}>
      <div className="row g-3">
        <div className="col-lg-7">
          {doc.employeeDocumentId
            ? <iframe title="Document" src={api.fileUrl(`documents/${doc.employeeDocumentId}/file`)} style={{ width: '100%', height: 420, border: '1px solid #e3e8f3', borderRadius: 10 }}></iframe>
            : <div className="alert alert-secondary">No file attached.</div>}
        </div>
        <div className="col-lg-5">
          <div className="small mb-2"><b>{doc.fullName}</b> ({doc.employeeCode})<br />{doc.designationName} · {doc.branchName}</div>
          <div className="small mb-3">Number: <b>{doc.documentNo || '—'}</b>{doc.expiryDate && <> · valid until <b>{fmtDate(doc.expiryDate)}</b></>}</div>
          <Field label="How was it verified?" col="col-12"><Select value={m.method} onChange={(v) => setM((x) => ({ ...x, method: v }))} options={METHODS} allowEmpty={false} /></Field>
          <Field label="Remarks" col="col-12 mt-2" hint="Required to reject or waive. Attach proof (screenshot, e-mail) as an 'Other' document if needed.">
            <textarea className="form-control form-control-sm" rows={4} value={m.remarks} onChange={(e) => setM((x) => ({ ...x, remarks: e.target.value }))}></textarea>
          </Field>
        </div>
      </div>
    </Modal>
  );
}
