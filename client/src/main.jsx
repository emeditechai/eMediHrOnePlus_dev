import React, { Suspense, lazy } from 'react';
import { createRoot } from 'react-dom/client';
import { PageContext, Spinner, ToastProvider } from './lib/ui.jsx';

const pages = {
  dashboard: lazy(() => import('./pages/Dashboard.jsx')),
  employees: lazy(() => import('./pages/Employees.jsx')),
  'employee-edit': lazy(() => import('./pages/EmployeeEdit.jsx')),
  'document-queue': lazy(() => import('./pages/DocumentQueue.jsx')),
  'master-designations': lazy(() => import('./pages/masters/Designations.jsx')),
  'master-grades': lazy(() => import('./pages/masters/Grades.jsx')),
  'master-employment-types': lazy(() => import('./pages/masters/EmploymentTypes.jsx')),
  'master-document-types': lazy(() => import('./pages/masters/DocumentTypes.jsx')),
  reports: lazy(() => import('./pages/Reports.jsx')),
  'org-company': lazy(() => import('./pages/org/Company.jsx')),
  'org-branches': lazy(() => import('./pages/org/Branches.jsx')),
  'org-departments': lazy(() => import('./pages/org/Departments.jsx')),
  'sec-users': lazy(() => import('./pages/security/Users.jsx')),
  'sec-roles': lazy(() => import('./pages/security/Roles.jsx')),
  'ecare-sync': lazy(() => import('./pages/integration/EcareSync.jsx')),
  'ecare-unlinked': lazy(() => import('./pages/integration/EcareUnlinked.jsx'))
};

const host = document.getElementById('hr-root');
if (host) {
  const parse = (v, fallback) => { try { return JSON.parse(v); } catch { return fallback; } };
  const page = host.dataset.page;
  const Page = pages[page];
  const ctx = { controls: parse(host.dataset.controls, []), user: parse(host.dataset.user, {}) };
  const props = { ...parse(host.dataset.props, {}), title: host.dataset.title, icon: host.dataset.icon };

  host.replaceChildren();
  createRoot(host).render(
    <React.StrictMode>
      <PageContext.Provider value={ctx}>
        <ToastProvider>
          <Suspense fallback={<Spinner />}>
            {Page ? <Page {...props} /> : <div className="alert alert-warning">Unknown screen: {page}</div>}
          </Suspense>
        </ToastProvider>
      </PageContext.Provider>
    </React.StrictMode>
  );
}
