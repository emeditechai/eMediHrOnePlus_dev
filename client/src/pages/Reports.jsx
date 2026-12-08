import React, { useState } from 'react';
import { api } from '../lib/api.js';
import { Card, DataTable, PageHeader, Select, Spinner, downloadCsv, opts, useCan, useLoad } from '../lib/ui.jsx';

const REPORTS = [
  { key: 'employee-register', title: 'Employee register', icon: 'bi-people', text: 'Every employee with placement, dates and statutory numbers', status: true },
  { key: 'document-compliance', title: 'Staff file completeness', icon: 'bi-folder-check', text: 'Mandatory documents verified per employee (NABH / NABL)', department: true },
  { key: 'credential-register', title: 'Credential register', icon: 'bi-award', text: 'Registrations and certificates of clinical staff with expiry' }
];
const STATUS = [{ value: 'ALL', label: 'All, including exited' }, { value: 'ONBOARDING', label: 'Onboarding' }, { value: 'PROBATION', label: 'Probation' },
  { value: 'CONFIRMED', label: 'Confirmed' }, { value: 'NOTICE', label: 'On notice' }, { value: 'EXITED', label: 'Exited' }];

const label = (k) => k.replace(/([a-z])([A-Z])/g, '$1 $2').replace(/^./, (c) => c.toUpperCase()).replace(/\bPct\b/, '%');

export default function Reports({ title, icon }) {
  const can = useCan();
  const [lookups] = useLoad(() => api.get('employees/lookups'));
  const [report, setReport] = useState(REPORTS[0]);
  const [f, setF] = useState({ branchId: '', departmentId: '', status: '' });
  const [res, loading] = useLoad(() => api.get(`reports/${report.key}`, f), [report, f]);
  const rows = res?.data || [];
  const columns = rows.length ? Object.keys(rows[0]).map((k) => ({
    key: k, label: label(k),
    render: k === 'completePct' ? (r) => <div style={{ minWidth: 110 }}><div className="small">{r.completePct}%</div><div className="hr-progress"><span style={{ width: `${r.completePct}%` }}></span></div></div> : undefined,
    sortValue: (r) => r[k]
  })) : [];
  const set = (k) => (v) => setF((x) => ({ ...x, [k]: v }));

  return (
    <>
      <PageHeader icon={icon} title={title} subtitle="Registers and audit reports; export to Excel">
        {can('EXPORT') && <button className="btn btn-sm btn-outline-emr" disabled={!rows.length} onClick={() => downloadCsv(`${report.key}.csv`, columns, rows)}><i className="bi bi-file-earmark-excel me-1"></i>Export to Excel</button>}
      </PageHeader>
      <div className="row g-3 mb-1">
        {REPORTS.map((r) => (
          <div className="col-md-4" key={r.key}>
            <button className={`w-100 text-start role-card ${report.key === r.key ? 'border-2' : ''}`} style={report.key === r.key ? { borderColor: 'var(--emr-primary)', background: 'var(--emr-soft)' } : undefined} onClick={() => setReport(r)}>
              <span className="role-card-icon-wrap"><i className={`bi ${r.icon}`}></i></span>
              <span className="role-card-text"><span className="role-card-name">{r.title}</span><span className="role-card-meta">{r.text}</span></span>
            </button>
          </div>
        ))}
      </div>
      <Card title={report.title} actions={
        <div className="hr-filters">
          <Select value={f.branchId} onChange={set('branchId')} options={opts(lookups?.data?.branches)} placeholder="All branches" />
          {report.department && <Select value={f.departmentId} onChange={set('departmentId')} options={opts(lookups?.data?.departments)} placeholder="All departments" />}
          {report.status && <Select value={f.status} onChange={set('status')} options={STATUS} placeholder="Working + onboarding" />}
        </div>}>
        {loading ? <Spinner /> : !res?.success ? <div className="alert alert-danger">{res?.message}</div> :
          <><div className="small text-muted mb-2">{rows.length} row(s)</div><DataTable columns={columns} rows={rows} empty={{ icon: 'bi-file-earmark', text: 'No rows for these filters.' }} /></>}
      </Card>
    </>
  );
}
