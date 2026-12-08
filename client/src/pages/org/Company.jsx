import React, { useEffect, useState } from 'react';
import { api, clean } from '../../lib/api.js';
import { Card, Field, Input, PageHeader, Spinner, fmtDate, useCan, useLoad, useToast } from '../../lib/ui.jsx';

export default function Company({ title, icon }) {
  const can = useCan();
  const toast = useToast();
  const [res, loading, reload] = useLoad(() => api.get('org/company'));
  const [c, setC] = useState(null);
  const [busy, setBusy] = useState(false);
  useEffect(() => { if (res?.success && res.data) setC(Object.fromEntries(Object.entries(res.data).map(([k, v]) => [k, v ?? '']))); }, [res]);
  if (loading || !c) return <Spinner />;
  const set = (k) => (v) => setC((x) => ({ ...x, [k]: v }));
  const ro = !can('SAVE');
  const save = async () => {
    if (!c.companyName.trim()) return toast.err('Company name is required.');
    setBusy(true);
    const r = await api.post('org/company', clean(c));
    setBusy(false);
    if (toast.result(r)) reload();
  };
  return (
    <>
      <PageHeader icon={icon} title={title} subtitle={`Code ${c.companyCode} · licensed from ${fmtDate(c.validFrom)} to ${fmtDate(c.validTo)}`}>
        {!ro && <button className="btn btn-sm btn-emr" disabled={busy} onClick={save}><i className="bi bi-check2 me-1"></i>Save</button>}
      </PageHeader>
      <Card accent>
        <div className="row g-3">
          <Field label="Company name" required col="col-md-6"><Input value={c.companyName} onChange={set('companyName')} disabled={ro} /></Field>
          <Field label="Legal name" col="col-md-6"><Input value={c.legalName} onChange={set('legalName')} disabled={ro} /></Field>
          <Field label="Registration number (CIN)" col="col-md-4"><Input value={c.registrationNumber} onChange={set('registrationNumber')} disabled={ro} /></Field>
          <Field label="GSTIN" col="col-md-4"><Input value={c.gstin} onChange={set('gstin')} disabled={ro} /></Field>
          <Field label="PAN" col="col-md-4"><Input value={c.pan} onChange={set('pan')} disabled={ro} /></Field>
          <Field label="E-mail" col="col-md-4"><Input value={c.email} onChange={set('email')} disabled={ro} /></Field>
          <Field label="Phone" col="col-md-4"><Input value={c.phone} onChange={set('phone')} disabled={ro} /></Field>
          <Field label="Website" col="col-md-4"><Input value={c.website} onChange={set('website')} disabled={ro} /></Field>
          <Field label="Address" col="col-md-12"><Input value={c.address} onChange={set('address')} disabled={ro} /></Field>
          <Field label="City" col="col-md-3"><Input value={c.city} onChange={set('city')} disabled={ro} /></Field>
          <Field label="State" col="col-md-3"><Input value={c.state} onChange={set('state')} disabled={ro} /></Field>
          <Field label="PIN" col="col-md-3"><Input value={c.pincode} onChange={set('pincode')} disabled={ro} /></Field>
          <Field label="Country" col="col-md-3"><Input value={c.country} onChange={set('country')} disabled={ro} /></Field>
        </div>
        <div className="small text-muted mt-3"><i className="bi bi-info-circle me-1"></i>When bundled with ecare360plus, the company, branches and departments come from ecare360plus (Settings &gt; Integration &gt; Sync); edits there flow here on the next sync.</div>
      </Card>
    </>
  );
}
