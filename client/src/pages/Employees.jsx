import React, { useEffect, useState } from 'react';
import { api, go } from '../lib/api.js';
import {
  Card, DataTable, PageHeader, Pager, Select, Spinner, StatusBadge, downloadCsv, fmtDate, initials, opts, useCan, useLoad, useToast
} from '../lib/ui.jsx';

const STATUS = [
  { value: '', label: 'Working + onboarding' }, { value: 'ONBOARDING', label: 'Onboarding' }, { value: 'PROBATION', label: 'Probation' },
  { value: 'CONFIRMED', label: 'Confirmed' }, { value: 'NOTICE', label: 'On notice' }, { value: 'EXITED', label: 'Exited' }, { value: 'ALL', label: 'All' }
];
const DOCS = [{ value: 'PENDING', label: 'Documents pending' }, { value: 'EXPIRED', label: 'Documents expired' }, { value: 'COMPLETE', label: 'Documents complete' }];

export default function Employees({ title, icon }) {
  const can = useCan();
  const toast = useToast();
  const [lookups] = useLoad(() => api.get('employees/lookups'));
  const [f, setF] = useState({ search: '', branchId: '', departmentId: '', designationId: '', status: '', docFilter: '', page: 1, pageSize: 25 });
  const [res, setRes] = useState(null);
  const [loading, setLoading] = useState(true);
  const [searchText, setSearchText] = useState('');

  useEffect(() => {
    let alive = true;
    setLoading(true);
    api.get('employees', f).then((r) => { if (alive) { setRes(r); setLoading(false); } });
    return () => { alive = false; };
  }, [f]);

  useEffect(() => {
    const t = setTimeout(() => setF((x) => (x.search === searchText ? x : { ...x, search: searchText, page: 1 })), 350);
    return () => clearTimeout(t);
  }, [searchText]);

  const set = (k) => (v) => setF((x) => ({ ...x, [k]: v, page: 1 }));
  const L = lookups?.data || {};
  const rows = res?.data?.items || [];

  const columns = [
    {
      key: 'fullName', label: 'Employee', render: (r) => (
        <div className="d-flex align-items-center gap-2">
          <span className="hr-avatar">{initials(r.fullName)}</span>
          <div><div className="fw-semibold">{r.fullName}</div><small className="text-muted">{r.employeeCode}</small></div>
        </div>
      )
    },
    { key: 'designationName', label: 'Designation', render: (r) => <>{r.designationName}<div className="small text-muted">{r.departmentName}</div></> },
    { key: 'branchName', label: 'Branch' },
    { key: 'employmentTypeName', label: 'Type' },
    { key: 'dateOfJoining', label: 'Joined', render: (r) => fmtDate(r.dateOfJoining) },
    { key: 'mobile', label: 'Mobile' },
    {
      key: 'docPending', label: 'Documents', render: (r) => r.docRequired === 0 ? <span className="text-muted small">No checklist</span>
        : r.docExpired > 0 ? <span className="hr-badge d-E">{r.docExpired} expired</span>
          : r.docPending > 0 ? <span className="hr-badge d-P">{r.docPending} pending</span>
            : <span className="hr-badge d-V">Complete</span>
    },
    { key: 'status', label: 'Status', render: (r) => <StatusBadge status={r.status} /> }
  ];

  const exportAll = async () => {
    const all = await api.get('employees', { ...f, page: 1, pageSize: 500 });
    if (!all.success) return toast.err(all.message);
    downloadCsv('employees.csv', columns.map((c) => ({ ...c, csv: (r) => (c.key === 'docPending' ? `${r.docPending} pending / ${r.docExpired} expired` : r[c.key]) })), all.data.items);
  };

  return (
    <>
      <PageHeader icon={icon} title={title} subtitle="Everyone employed, from onboarding to exit">
        {can('EXPORT') && <button className="btn btn-sm btn-outline-emr" onClick={exportAll}><i className="bi bi-download me-1"></i>Export</button>}
        {can('CREATE') && <button className="btn btn-sm btn-emr" onClick={() => go('employee-new')}><i className="bi bi-person-plus me-1"></i>New employee</button>}
      </PageHeader>
      <Card>
        <div className="hr-filters mb-3">
          <div className="input-group input-group-sm" style={{ maxWidth: 320 }}>
            <span className="input-group-text"><i className="bi bi-search"></i></span>
            <input className="form-control" placeholder="Name, code, mobile or e-mail" value={searchText} onChange={(e) => setSearchText(e.target.value)} />
          </div>
          <Select value={f.branchId} onChange={set('branchId')} options={opts(L.branches)} placeholder="All branches" />
          <Select value={f.departmentId} onChange={set('departmentId')} options={opts(L.departments)} placeholder="All departments" />
          <Select value={f.designationId} onChange={set('designationId')} options={opts(L.designations)} placeholder="All designations" />
          <Select value={f.status} onChange={set('status')} options={STATUS.slice(1)} placeholder={STATUS[0].label} />
          <Select value={f.docFilter} onChange={set('docFilter')} options={DOCS} placeholder="Any document state" />
        </div>
        {loading && !res ? <Spinner /> : !res?.success ? <div className="alert alert-danger">{res?.message}</div> : (
          <>
            <DataTable columns={columns} rows={rows} keyField="employeeId" sortable={false}
                       empty={{ icon: 'bi-people', text: 'No employees match. Create one, or bring in ecare360plus users from Employees > Create from ecare360plus Users.' }}
                       onRowClick={(r) => go('employee', r.employeeId)} />
            <Pager page={f.page} pageSize={f.pageSize} total={res.data.total} onPage={(p) => setF((x) => ({ ...x, page: p }))} />
          </>
        )}
      </Card>
    </>
  );
}
