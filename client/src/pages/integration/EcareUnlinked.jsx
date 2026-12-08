import React, { useEffect, useState } from 'react';
import { api } from '../../lib/api.js';
import { Card, Empty, PageHeader, Select, Spinner, fmtDate, opts, useCan, useLoad, useToast } from '../../lib/ui.jsx';

/** Migration review (SRS 16): logins with no employee record; HR picks who becomes an employee and where. */
export default function EcareUnlinked({ title, icon }) {
  const can = useCan();
  const toast = useToast();
  const [res, loading, reload] = useLoad(() => api.get('integration/ecare/unlinked'));
  const [lookups] = useLoad(() => api.get('employees/lookups'));
  const [rows, setRows] = useState([]);
  const [busy, setBusy] = useState(false);
  const [results, setResults] = useState(null);
  const [bulk, setBulk] = useState({ designationId: '', departmentId: '', employmentTypeId: '' });

  useEffect(() => {
    if (res?.success) setRows(res.data.map((u) => ({ ...u, pick: false, branchId: u.branchId ?? '', departmentId: '', designationId: '', employmentTypeId: '' })));
  }, [res]);

  const L = lookups?.data || {};
  const upd = (i, k, v) => setRows((x) => x.map((r, j) => (j === i ? { ...r, [k]: v } : r)));
  const picked = rows.filter((r) => r.pick);
  const applyBulk = () => setRows((x) => x.map((r) => (r.pick ? {
    ...r, designationId: bulk.designationId || r.designationId, departmentId: bulk.departmentId || r.departmentId, employmentTypeId: bulk.employmentTypeId || r.employmentTypeId
  } : r)));

  const create = async () => {
    if (!picked.length) return toast.err('Tick the users who are employees.');
    setBusy(true);
    const r = await api.post('integration/ecare/create-employees', picked.map((p) => ({
      userId: p.userId, branchId: p.branchId || null, departmentId: p.departmentId || null, designationId: p.designationId || null, employmentTypeId: p.employmentTypeId || null
    })));
    setBusy(false);
    if (r.success) { toast.ok(r.data.message); setResults(r.data.results); reload(); } else toast.err(r.message);
  };

  return (
    <>
      <PageHeader icon={icon} title={title} subtitle="Logins that have no employee record yet. Tick the real staff; leave out shared, test and vendor logins.">
        {can('CREATE') && <button className="btn btn-sm btn-emr" disabled={busy || !picked.length} onClick={create}>
          {busy ? <span className="spinner-border spinner-border-sm me-1"></span> : <i className="bi bi-person-plus me-1"></i>}Create {picked.length || ''} employee(s)</button>}
      </PageHeader>
      {results && (
        <div className="alert alert-light border small">
          {results.filter((x) => !x.success).map((x, i) => <div key={i} className="text-danger">{x.message}</div>)}
          {results.filter((x) => x.success).length} created as Onboarding. Open each one to complete statutory details and upload documents.
        </div>
      )}
      <Card actions={picked.length > 0 && (
        <div className="hr-filters">
          <span className="small text-muted">For the {picked.length} ticked:</span>
          <Select value={bulk.designationId} onChange={(v) => setBulk((b) => ({ ...b, designationId: v }))} options={opts(L.designations)} placeholder="Designation" />
          <Select value={bulk.departmentId} onChange={(v) => setBulk((b) => ({ ...b, departmentId: v }))} options={opts(L.departments)} placeholder="Department" />
          <Select value={bulk.employmentTypeId} onChange={(v) => setBulk((b) => ({ ...b, employmentTypeId: v }))} options={opts(L.employmentTypes)} placeholder="Employment type" />
          <button className="btn btn-sm btn-outline-emr" onClick={applyBulk}>Apply</button>
        </div>)}>
        {loading ? <Spinner /> : rows.length === 0 ? <Empty icon="bi-check2-all" text="Every active login is already linked to an employee." /> : (
          <div className="table-responsive">
            <table className="table hr-table">
              <thead><tr>
                <th><input type="checkbox" className="form-check-input" checked={picked.length === rows.length} onChange={(e) => setRows((x) => x.map((r) => ({ ...r, pick: e.target.checked })))} /></th>
                <th>User</th><th>Source</th><th>Joined</th><th>Branch</th><th>Department</th><th>Designation</th><th>Employment type</th>
              </tr></thead>
              <tbody>
                {rows.map((r, i) => (
                  <tr key={r.userId} className={r.pick ? 'table-active' : ''}>
                    <td><input type="checkbox" className="form-check-input" checked={r.pick} onChange={(e) => upd(i, 'pick', e.target.checked)} /></td>
                    <td><div className="fw-semibold">{r.fullName}</div><small className="text-muted">{r.email} {r.phoneNumber && `· ${r.phoneNumber}`} {r.employeeCode && `· code ${r.employeeCode}`}</small></td>
                    <td>{r.source === 'E' ? 'ecare360plus' : 'HR'}</td>
                    <td>{fmtDate(r.dateOfJoining)}</td>
                    <td style={{ minWidth: 150 }}><Select value={r.branchId} onChange={(v) => upd(i, 'branchId', v)} options={opts(L.branches)} /></td>
                    <td style={{ minWidth: 150 }}><Select value={r.departmentId} onChange={(v) => upd(i, 'departmentId', v)} options={opts(L.departments)} /></td>
                    <td style={{ minWidth: 160 }}><Select value={r.designationId} onChange={(v) => upd(i, 'designationId', v)} options={opts(L.designations)} /></td>
                    <td style={{ minWidth: 150 }}><Select value={r.employmentTypeId} onChange={(v) => upd(i, 'employmentTypeId', v)} options={opts(L.employmentTypes)} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>
    </>
  );
}
