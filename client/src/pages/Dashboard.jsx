import React, { useState } from 'react';
import { api, go } from '../lib/api.js';
import { Card, Empty, PageHeader, Spinner, fmtDate, useLoad } from '../lib/ui.jsx';

function Kpi({ color, icon, value, label, href }) {
  const Tag = href ? 'a' : 'div';
  return (
    <Tag className={`stat-card ${color}`} href={href}>
      <span className="stat-icon"><i className={`bi ${icon}`}></i></span>
      <div>
        <div className="stat-value">{value ?? 0}</div>
        <div className="stat-label">{label}</div>
      </div>
    </Tag>
  );
}

export default function Dashboard({ title, icon }) {
  const [branchId] = useState('');
  const [data, loading] = useLoad(() => api.get('dashboard', { branchId }), [branchId]);
  if (loading) return <Spinner />;
  if (!data?.success) return <div className="alert alert-danger">{data?.message}</div>;
  const { kpi, byDepartment, expiring, probationDue } = data.data;
  const maxDept = Math.max(1, ...byDepartment.map((d) => d.value));

  return (
    <>
      <PageHeader icon={icon} title={title} subtitle="Workforce, onboarding and credential status at a glance">
        <a className="btn btn-sm btn-emr" href="/Employees"><i className="bi bi-person-vcard me-1"></i>Employees</a>
        <a className="btn btn-sm btn-outline-emr" href="/Documents"><i className="bi bi-patch-check me-1"></i>Verify documents</a>
      </PageHeader>

      <div className="hr-kpis">
        <Kpi color="stat-purple" icon="bi-people-fill" value={kpi.activeEmployees} label="Active employees" />
        <Kpi color="stat-blue" icon="bi-person-plus-fill" value={kpi.onboarding} label="In onboarding" />
        <Kpi color="stat-yellow" icon="bi-hourglass-split" value={kpi.onProbation} label="On probation" />
        <Kpi color="stat-green" icon="bi-patch-check-fill" value={kpi.confirmed} label="Confirmed" />
        <Kpi color="stat-teal" icon="bi-calendar-plus" value={kpi.joinedThisMonth} label="Joined this month" />
        <Kpi color="stat-red" icon="bi-box-arrow-right" value={kpi.onNotice} label="On notice" />
      </div>

      <div className="row g-3">
        <div className="col-xl-4 col-lg-6">
          <Card title="Credential compliance" accent>
            <div className="d-flex align-items-end justify-content-between mb-2">
              <div className="display-6 fw-bold" style={{ color: 'var(--emr-primary)' }}>{kpi.docCompliancePct}%</div>
              <small className="text-muted">mandatory documents verified</small>
            </div>
            <div className="hr-progress mb-3"><span style={{ width: `${kpi.docCompliancePct}%` }}></span></div>
            <ul className="list-unstyled small mb-0">
              <li className="d-flex justify-content-between py-1 border-bottom"><span><i className="bi bi-hourglass me-2 text-warning"></i>Awaiting verification</span><a href="/Documents"><b>{kpi.docsAwaitingVerification}</b></a></li>
              <li className="d-flex justify-content-between py-1 border-bottom"><span><i className="bi bi-x-octagon me-2 text-danger"></i>Missing or rejected</span><b>{kpi.docsMissing}</b></li>
              <li className="d-flex justify-content-between py-1 border-bottom"><span><i className="bi bi-alarm me-2 text-warning"></i>Expiring in 90 days</span><b>{kpi.docsExpiring90}</b></li>
              <li className="d-flex justify-content-between py-1"><span><i className="bi bi-exclamation-octagon me-2 text-danger"></i>Expired</span><b>{kpi.docsExpired}</b></li>
            </ul>
          </Card>
        </div>
        <div className="col-xl-4 col-lg-6">
          <Card title="Headcount by department">
            {byDepartment.length === 0 ? <Empty text="No active employees yet." /> : (
              <div className="d-flex flex-column gap-2">
                {byDepartment.slice(0, 10).map((d) => (
                  <div key={d.label}>
                    <div className="d-flex justify-content-between small"><span>{d.label}</span><b>{d.value}</b></div>
                    <div className="hr-progress"><span style={{ width: `${(100 * d.value) / maxDept}%` }}></span></div>
                  </div>
                ))}
              </div>
            )}
          </Card>
        </div>
        <div className="col-xl-4 col-lg-12">
          <Card title="Credentials expiring (90 days)">
            {expiring.length === 0 ? <Empty icon="bi-shield-check" text="Nothing expiring." /> : (
              <ul className="list-unstyled mb-0 small">
                {expiring.map((x, i) => (
                  <li key={i} className="d-flex justify-content-between align-items-center py-2 border-bottom">
                    <span>
                      <a href="#" onClick={(e) => { e.preventDefault(); go('employee', x.employeeId, 'documents'); }}><b>{x.fullName}</b></a>
                      <div className="text-muted">{x.docName}</div>
                    </span>
                    <span className={`hr-badge ${x.daysToExpiry < 0 ? 'd-E' : 'd-P'}`}>
                      {x.daysToExpiry < 0 ? `Expired ${fmtDate(x.expiryDate)}` : `${x.daysToExpiry} days`}
                    </span>
                  </li>
                ))}
              </ul>
            )}
          </Card>
          <Card title={`Probation ending in 30 days (${kpi.probationDue})`}>
            {probationDue.length === 0 ? <Empty icon="bi-calendar-check" text="No confirmations due." /> : (
              <ul className="list-unstyled mb-0 small">
                {probationDue.map((x) => (
                  <li key={x.employeeId} className="d-flex justify-content-between py-2 border-bottom">
                    <a href="#" onClick={(e) => { e.preventDefault(); go('employee', x.employeeId); }}>{x.fullName}<span className="text-muted"> · {x.designationName}</span></a>
                    <span>{fmtDate(x.probationEndDate)}</span>
                  </li>
                ))}
              </ul>
            )}
          </Card>
        </div>
      </div>
    </>
  );
}
