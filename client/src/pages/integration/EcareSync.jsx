import React, { useState } from 'react';
import { api } from '../../lib/api.js';
import { Card, PageHeader, useCan, useLoad, useToast } from '../../lib/ui.jsx';

export default function EcareSync({ title, icon }) {
  const can = useCan();
  const toast = useToast();
  const [source] = useLoad(() => api.get('integration/ecare/source'));
  const [busy, setBusy] = useState(false);
  const [result, setResult] = useState(null);
  const run = async () => {
    setBusy(true);
    const r = await api.post('integration/ecare/sync');
    setBusy(false);
    if (r.success && r.data.success) { toast.ok(r.data.message); setResult(r.data); } else toast.err(r.data?.message || r.message);
  };
  return (
    <>
      <PageHeader icon={icon} title={title} subtitle="Bundled with ecare360plus: company, branches, departments and staff logins come from there" />
      <div className="row g-3">
        <div className="col-lg-6">
          <Card title="What the sync does" accent>
            <ul className="small mb-3">
              <li>Companies, branches and departments are copied with the same ids as in ecare360plus.</li>
              <li>Staff users are copied with their password, so they sign in here with the same e-mail and password (until single sign-on).</li>
              <li>Branch access follows ecare360plus. HR roles stay here: a synced user needs an HR role to open eMediHROne+.</li>
              <li>Nothing is written to ecare360plus.</li>
            </ul>
            <div className="small text-muted mb-3">Source database: <b>{source?.data?.database || '…'}</b> (same SQL Server)</div>
            {can('RUN') && <button className="btn btn-emr" disabled={busy} onClick={run}>{busy ? <span className="spinner-border spinner-border-sm me-2"></span> : <i className="bi bi-arrow-repeat me-2"></i>}Sync now</button>}
          </Card>
        </div>
        <div className="col-lg-6">
          <Card title="Last result">
            {!result ? <div className="text-muted small">Run the sync to see what changed.</div> : (
              <table className="table hr-table">
                <thead><tr><th>Entity</th><th>Added</th><th>Updated</th></tr></thead>
                <tbody>{result.counts.map((c) => <tr key={c.entity}><td>{c.entity}</td><td>{c.inserted}</td><td>{c.updated}</td></tr>)}</tbody>
              </table>
            )}
            <a className="btn btn-sm btn-outline-emr mt-2" href="/Integration/Unlinked"><i className="bi bi-person-plus me-1"></i>Create employees from these users</a>
          </Card>
        </div>
      </div>
    </>
  );
}
