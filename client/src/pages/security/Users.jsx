import React, { useState } from 'react';
import { api } from '../../lib/api.js';
import { Card, Check, DataTable, Field, Input, Modal, PageHeader, Select, Spinner, fmtDateTime, opts, useCan, useLoad, useToast } from '../../lib/ui.jsx';

export default function Users({ title, icon }) {
  const can = useCan();
  const [res, loading, reload] = useLoad(() => api.get('security/users'));
  const [editId, setEditId] = useState(null);
  const [filter, setFilter] = useState('');
  const rows = (res?.data || []).filter((u) => !filter || `${u.fullName} ${u.email} ${u.roles}`.toLowerCase().includes(filter.toLowerCase()));

  const columns = [
    { key: 'fullName', label: 'User', render: (u) => <><div className="fw-semibold">{u.fullName}{u.isSuperAdmin && <span className="badge text-bg-warning ms-1">Super Admin</span>}</div><small className="text-muted">{u.email}</small></> },
    { key: 'roles', label: 'HR roles', render: (u) => u.roles || <span className="text-muted small">No HR role (cannot sign in)</span> },
    { key: 'branches', label: 'Branches' },
    { key: 'employeeCode', label: 'Employee', render: (u) => u.employeeCode || '' },
    { key: 'source', label: 'Source', render: (u) => (u.source === 'E' ? <span className="badge text-bg-light border" title="Synced from ecare360plus">ecare360plus</span> : <span className="badge text-bg-light border">HR</span>) },
    { key: 'lastLoginDate', label: 'Last sign-in', render: (u) => fmtDateTime(u.lastLoginDate) },
    { key: 'isActive', label: 'State', render: (u) => (!u.isActive ? <span className="hr-badge s-exited">Inactive</span> : u.isLockedOut ? <span className="hr-badge d-E">Locked</span> : <span className="hr-badge d-V">Active</span>) },
    { key: 'act', label: '', sort: false, render: (u) => can('SAVE') && <button className="btn btn-sm btn-outline-emr" onClick={() => setEditId(u.id)}><i className="bi bi-pencil"></i></button> }
  ];

  return (
    <>
      <PageHeader icon={icon} title={title} subtitle="Who may sign in, to which branches, with which HR roles">
        {can('SAVE') && <button className="btn btn-sm btn-emr" onClick={() => setEditId(0)}><i className="bi bi-person-plus me-1"></i>New user</button>}
      </PageHeader>
      <Card actions={<div className="input-group input-group-sm" style={{ width: 280 }}><span className="input-group-text"><i className="bi bi-search"></i></span>
        <input className="form-control" placeholder="Name, e-mail or role" value={filter} onChange={(e) => setFilter(e.target.value)} /></div>}>
        <div className="small text-muted mb-2"><i className="bi bi-info-circle me-1"></i>ecare360plus users arrive through Settings &gt; Integration &gt; Sync and sign in with their ecare360plus password; they need an HR role here to open eMediHROne+.</div>
        {loading ? <Spinner /> : <DataTable columns={columns} rows={rows} keyField="id" />}
      </Card>
      {editId !== null && <UserModal id={editId} mayReset={can('RESET_PASSWORD')} onClose={() => setEditId(null)} onDone={() => { setEditId(null); reload(); }} />}
    </>
  );
}

function UserModal({ id, mayReset, onClose, onDone }) {
  const toast = useToast();
  const [data] = useLoad(() => api.get(`security/users/${id}`));
  const [lookups] = useLoad(() => api.get('employees/lookups'));
  const [u, setU] = useState(null);
  const [busy, setBusy] = useState(false);
  if (data?.success && !u) {
    const d = data.data;
    setU({
      id: d.user?.id || 0, username: d.user?.username || '', email: d.user?.email || '', fullName: d.user?.fullName || '', phoneNumber: d.user?.phoneNumber || '',
      isActive: d.user ? d.user.isActive : true, isLockedOut: d.user?.isLockedOut || false, source: d.user?.source || 'H', password: '', mustChangePassword: true,
      employeeId: d.user?.employeeId || '', branches: d.branches.filter((b) => b.assigned).map((b) => b.id), roles: d.roles.filter((r) => r.assigned).map((r) => r.id),
      allBranches: d.branches, allRoles: d.roles
    });
  }
  if (!u) return <Modal title="User" onClose={onClose}><Spinner /></Modal>;
  const set = (k) => (v) => setU((x) => ({ ...x, [k]: v }));
  const toggle = (k, val) => setU((x) => ({ ...x, [k]: x[k].includes(val) ? x[k].filter((y) => y !== val) : [...x[k], val] }));
  const synced = u.source === 'E';
  const save = async () => {
    if (!u.fullName.trim() || !u.email.trim() || !u.username.trim()) return toast.err('Name, username and e-mail are required.');
    if (!u.id && !u.password) return toast.err('Give the new user a password.');
    if (!u.branches.length) return toast.err('Choose at least one branch.');
    setBusy(true);
    const { allBranches, allRoles, source, ...body } = u;
    const res = await api.post('security/users', { ...body, employeeId: body.employeeId || null, password: body.password || null });
    setBusy(false);
    if (toast.result(res)) onDone();
  };
  return (
    <Modal title={u.id ? `Edit ${u.fullName}` : 'New user'} onClose={onClose} wide
           footer={<><button className="btn btn-sm btn-outline-secondary" onClick={onClose}>Cancel</button><button className="btn btn-sm btn-emr" disabled={busy} onClick={save}>Save</button></>}>
      {synced && <div className="alert alert-info py-2 small"><i className="bi bi-link-45deg me-1"></i>Synced from ecare360plus: name, e-mail, password, active state and branches are kept in step with ecare360plus at each sync. Grant HR roles here.</div>}
      <div className="row g-3">
        <Field label="Full name" required col="col-md-4"><Input value={u.fullName} onChange={set('fullName')} disabled={synced} /></Field>
        <Field label="E-mail (sign-in)" required col="col-md-4"><Input type="email" value={u.email} onChange={set('email')} disabled={synced} /></Field>
        <Field label="Username" required col="col-md-4"><Input value={u.username} onChange={set('username')} disabled={synced} /></Field>
        <Field label="Mobile" col="col-md-4"><Input value={u.phoneNumber} onChange={set('phoneNumber')} disabled={synced} /></Field>
        <Field label="Linked employee" col="col-md-4" hint="The person's own employee record"><Select value={u.employeeId} onChange={set('employeeId')} options={opts(lookups?.data?.managers)} placeholder="— None —" /></Field>
        {!synced && (u.id === 0 || mayReset) && <Field label={u.id ? 'Reset password' : 'Password'} required={!u.id} col="col-md-4" hint="8+ characters with letters and digits">
          <Input type="password" value={u.password} onChange={set('password')} autoComplete="new-password" /></Field>}
        <div className="col-md-4 d-flex flex-column gap-1 justify-content-end">
          <Check id="u-active" label="Active" checked={u.isActive} onChange={set('isActive')} disabled={synced} />
          <Check id="u-locked" label="Locked by administrator" checked={u.isLockedOut} onChange={set('isLockedOut')} />
          {!synced && u.password && <Check id="u-must" label="Must change password at next sign-in" checked={u.mustChangePassword} onChange={set('mustChangePassword')} />}
        </div>
        <div className="col-md-6">
          <div className="hr-section-title">HR roles</div>
          {u.allRoles.map((r) => <Check key={r.id} id={`r${r.id}`} label={r.name} checked={u.roles.includes(r.id)} onChange={() => toggle('roles', r.id)} />)}
        </div>
        <div className="col-md-6">
          <div className="hr-section-title">Branches</div>
          {u.allBranches.map((b) => <Check key={b.id} id={`b${b.id}`} label={b.name} checked={u.branches.includes(b.id)} onChange={() => toggle('branches', b.id)} disabled={synced} />)}
        </div>
      </div>
    </Modal>
  );
}
