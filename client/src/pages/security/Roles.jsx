import React, { useEffect, useMemo, useState } from 'react';
import { api } from '../../lib/api.js';
import { Card, Field, Input, Modal, PageHeader, Spinner, StickyActions, useCan, useLoad, useToast } from '../../lib/ui.jsx';

export default function Roles({ title, icon }) {
  const can = useCan();
  const [roles, loading, reload] = useLoad(() => api.get('security/roles'));
  const [roleId, setRoleId] = useState(null);
  const [edit, setEdit] = useState(null);
  const list = roles?.data || [];
  useEffect(() => { if (roleId === null && list.length) setRoleId(list[0].id); }, [list, roleId]);

  return (
    <>
      <PageHeader icon={icon} title={title} subtitle="What each HR role may open and do; a user's rights are the sum of their roles (deny wins)">
        {can('SAVE') && <button className="btn btn-sm btn-emr" onClick={() => setEdit({ id: 0, name: '', description: '', iconClass: 'bi-person-badge' })}><i className="bi bi-plus-lg me-1"></i>New role</button>}
      </PageHeader>
      <div className="row g-3">
        <div className="col-lg-3">
          <Card title="Roles">
            {loading ? <Spinner /> : (
              <div className="d-flex flex-column gap-2">
                {list.map((r) => (
                  <button key={r.id} className="role-card text-start" style={roleId === r.id ? { borderColor: 'var(--emr-primary)', background: 'var(--emr-soft)' } : undefined} onClick={() => setRoleId(r.id)}>
                    <span className="role-card-icon-wrap"><i className={`bi ${r.iconClass || 'bi-person-badge'}`}></i></span>
                    <span className="role-card-text"><span className="role-card-name">{r.name}</span><span className="role-card-meta">{r.userCount} user(s) · {r.grantCount} grant(s)</span></span>
                    {can('SAVE') && !r.isSystemRole && <i className="bi bi-pencil ms-auto" role="button" onClick={(e) => { e.stopPropagation(); setEdit(r); }}></i>}
                  </button>
                ))}
              </div>
            )}
          </Card>
        </div>
        <div className="col-lg-9">{roleId && <PermissionTree roleId={roleId} role={list.find((r) => r.id === roleId)} mayEdit={can('SAVE')} onSaved={reload} />}</div>
      </div>
      {edit && <RoleModal role={edit} onClose={() => setEdit(null)} onDone={() => { setEdit(null); reload(); }} />}
    </>
  );
}

function RoleModal({ role, onClose, onDone }) {
  const toast = useToast();
  const [r, setR] = useState({ ...role });
  const save = async () => {
    if (!r.name.trim()) return toast.err('Name is required.');
    if (toast.result(await api.post('security/roles', r))) onDone();
  };
  return (
    <Modal title={r.id ? 'Edit role' : 'New role'} onClose={onClose}
           footer={<><button className="btn btn-sm btn-outline-secondary" onClick={onClose}>Cancel</button><button className="btn btn-sm btn-emr" onClick={save}>Save</button></>}>
      <div className="row g-3">
        <Field label="Name" required col="col-md-6"><Input value={r.name} onChange={(v) => setR((x) => ({ ...x, name: v }))} /></Field>
        <Field label="Icon (Bootstrap icon class)" col="col-md-6"><Input value={r.iconClass} onChange={(v) => setR((x) => ({ ...x, iconClass: v }))} /></Field>
        <Field label="Description" col="col-12"><Input value={r.description} onChange={(v) => setR((x) => ({ ...x, description: v }))} /></Field>
      </div>
    </Modal>
  );
}

/** Allow / deny per nav, menu, page and control; empty = inherit from the level above (as in ecare360plus). */
function PermissionTree({ roleId, role, mayEdit, onSaved }) {
  const toast = useToast();
  const [res, loading] = useLoad(() => api.get(`security/roles/${roleId}/permissions`), [roleId]);
  const [grants, setGrants] = useState({});
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    if (!res?.success) return;
    const g = {};
    res.data.grants.forEach((x) => { g[key(x)] = x.permission; });
    setGrants(g);
  }, [res]);

  const tree = useMemo(() => {
    if (!res?.success) return [];
    const { menus, pages, controls } = res.data;
    const out = [];
    const walk = (parentId, depth) => {
      menus.filter((m) => (m.parentMenuId ?? null) === parentId).forEach((m) => {
        out.push({ kind: 'menu', id: m.menuId, title: m.title, icon: m.icon, depth, k: key({ menuId: m.menuId }) });
        pages.filter((p) => p.menuId === m.menuId).forEach((p) => {
          out.push({ kind: 'page', id: p.pageId, title: p.title, depth: depth + 1, k: key({ pageId: p.pageId }) });
          controls.filter((c) => c.pageId === p.pageId).forEach((c) => out.push({ kind: 'control', id: c.controlId, title: c.title, code: c.controlCode, depth: depth + 2, k: key({ controlId: c.controlId }), pageId: p.pageId }));
        });
        walk(m.menuId, depth + 1);
      });
    };
    walk(null, 0);
    return out;
  }, [res]);

  if (loading) return <Card><Spinner /></Card>;
  const setG = (k, v) => setGrants((g) => { const n = { ...g }; if (v) n[k] = v; else delete n[k]; return n; });
  const save = async () => {
    setBusy(true);
    const items = Object.entries(grants).map(([k, permission]) => {
      const [kind, id] = k.split(':');
      return { menuId: kind === 'm' ? Number(id) : null, pageId: kind === 'p' ? Number(id) : null, controlId: kind === 'c' ? Number(id) : null, permission };
    });
    const r = await api.post(`security/roles/${roleId}/permissions`, items);
    setBusy(false);
    if (toast.result(r)) onSaved();
  };

  return (
    <Card title={`Permissions: ${role?.name || ''}`} accent>
      <div className="small text-muted mb-2">Allow a whole area at the top level, then deny single pages or actions below it. Blank follows the level above; nothing allowed anywhere means no access.</div>
      <div className="table-responsive">
        <table className="table hr-table hr-perm-tree">
          <thead><tr><th>Menu / page / action</th><th style={{ width: 210 }}>Permission</th></tr></thead>
          <tbody>
            {tree.map((n) => (
              <tr key={n.k} className={n.kind === 'menu' ? 'menu-row' : ''}>
                <td className={`indent-${Math.min(n.depth, 3)}`}>
                  {n.kind === 'menu' && <i className={`bi ${n.icon || 'bi-folder'} me-2`}></i>}
                  {n.kind === 'page' && <i className="bi bi-window me-2 text-muted"></i>}
                  {n.kind === 'control' && <i className="bi bi-dot"></i>}
                  {n.title}{n.code && <span className="text-muted small ms-1">({n.code})</span>}
                </td>
                <td>
                  <div className="btn-group btn-group-sm hr-perm-toggle">
                    {[['', 'Inherit'], ['A', 'Allow'], ['D', 'Deny']].map(([v, l]) => (
                      <button key={v} type="button" disabled={!mayEdit}
                              className={`btn ${(grants[n.k] || '') === v ? (v === 'A' ? 'btn-success' : v === 'D' ? 'btn-danger' : 'btn-secondary') : 'btn-outline-secondary'}`}
                              onClick={() => setG(n.k, v)}>{l}</button>
                    ))}
                  </div>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      {mayEdit && (
        <StickyActions hint={`Signed-in holders of ${role?.name || 'this role'} get the change at their next request.`}>
          <button className="btn btn-sm btn-emr px-4" disabled={busy} onClick={save}><i className="bi bi-check2 me-1"></i>Save permissions</button>
        </StickyActions>
      )}
    </Card>
  );
}

function key(x) {
  if (x.controlId) return `c:${x.controlId}`;
  if (x.pageId) return `p:${x.pageId}`;
  return `m:${x.menuId}`;
}
