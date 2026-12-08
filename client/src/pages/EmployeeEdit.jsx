import React, { useEffect, useMemo, useState } from 'react';
import { api, clean, go } from '../lib/api.js';
import {
  Card, Check, DocBadge, Empty, Field, Input, Modal, PageHeader, Select, Spinner, StatusBadge, StickyActions, Tabs, fmtDate, fmtDateTime,
  initials, opts, today, useCan, useLoad, useStuck, useToast
} from '../lib/ui.jsx';

const GENDER = [{ value: 'M', label: 'Male' }, { value: 'F', label: 'Female' }, { value: 'O', label: 'Other' }];
const MARITAL = [{ value: 'S', label: 'Single' }, { value: 'M', label: 'Married' }, { value: 'W', label: 'Widowed' }, { value: 'D', label: 'Divorced' }];
const BLOOD = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'].map((b) => ({ value: b, label: b }));
const TITLES = ['Mr', 'Ms', 'Mrs', 'Dr'].map((t) => ({ value: t, label: t }));
const REGIME = [{ value: 'N', label: 'New regime' }, { value: 'O', label: 'Old regime' }];
const PAYMODE = [{ value: 'B', label: 'Bank transfer' }, { value: 'C', label: 'Cash' }, { value: 'Q', label: 'Cheque' }];
const RELATIONS = ['Spouse', 'Father', 'Mother', 'Son', 'Daughter', 'Brother', 'Sister', 'Other'].map((r) => ({ value: r, label: r }));
const EVENT_ICON = { CREATED: 'bi-plus', JOINED: 'bi-door-open', CONFIRMED: 'bi-patch-check', PROMOTION: 'bi-graph-up-arrow', TRANSFER: 'bi-arrow-left-right',
  REDESIGNATION: 'bi-award', MANAGER_CHANGE: 'bi-person-up', TYPE_CHANGE: 'bi-briefcase', NOTICE: 'bi-hourglass-bottom', EXITED: 'bi-box-arrow-right', GRACE: 'bi-clock-history' };
const EVENT_LABEL = { CREATED: 'Record created', JOINED: 'Joined', CONFIRMED: 'Confirmed', PROMOTION: 'Promotion', TRANSFER: 'Transfer', REDESIGNATION: 'Redesignation',
  MANAGER_CHANGE: 'Manager changed', TYPE_CHANGE: 'Employment type changed', NOTICE: 'Notice period', EXITED: 'Exited', GRACE: 'Document grace approved' };

const blank = {
  employeeId: 0, branchId: '', title: '', firstName: '', middleName: '', lastName: '', gender: '', dateOfBirth: '', bloodGroup: '', maritalStatus: '',
  nationality: 'Indian', personalEmail: '', officialEmail: '', mobile: '', alternateMobile: '', emergencyContactName: '', emergencyContactRelation: '',
  emergencyContactPhone: '', currentAddress: '', currentCity: '', currentState: '', currentPincode: '', permanentAddress: '', permanentCity: '',
  permanentState: '', permanentPincode: '', aadhaarNo: '', pan: '', passportNo: '', passportExpiry: '', uan: '', pfNumber: '', esicNumber: '',
  isPFApplicable: true, isESIApplicable: false, isEPSEligible: true, ptState: '', lwfState: '', taxRegime: 'N', departmentId: '', subDepartment: '',
  designationId: '', gradeId: '', employmentTypeId: '', reportingManagerId: '', dateOfJoining: '', probationEndDate: '', contractEndDate: '',
  noticePeriodDays: 30, qualification: '', specialisation: '', councilName: '', registrationNo: '', registrationExpiry: '', payMode: 'B',
  bankName: '', bankAccountNo: '', ifsc: '', accountHolderName: '', costCentre: '', employeeCode: '', status: 'ONBOARDING'
};

export default function EmployeeEdit({ employeeId, tab: startTab, listUrl, icon }) {
  const can = useCan();
  const toast = useToast();
  const isNew = !employeeId;
  const [lookups] = useLoad(() => api.get('employees/lookups'));
  const [data, loading, reload] = useLoad(() => (isNew ? Promise.resolve(null) : api.get(`employees/${employeeId}`)), [employeeId]);
  const [docs, , reloadDocs] = useLoad(() => (isNew ? Promise.resolve(null) : api.get(`employees/${employeeId}/documents`)), [employeeId]);
  const [emp, setEmp] = useState(blank);
  const [family, setFamily] = useState([]);
  const [tab, setTab] = useState(startTab || 'personal');
  const [saving, setSaving] = useState(false);
  const [modal, setModal] = useState(null);
  const heroRef = useStuck();

  useEffect(() => {
    if (data?.success) {
      const e = data.data.employee;
      setEmp({ ...blank, ...Object.fromEntries(Object.entries(e).map(([k, v]) => [k, v ?? ''])) });
      setFamily(data.data.family.map((f) => ({ ...f })));
    } else if (isNew && lookups?.success && !emp.branchId) {
      setEmp((x) => ({ ...x, branchId: lookups.data.branches[0]?.id ?? '' }));
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [data, lookups]);

  const L = lookups?.data || {};
  const set = (k) => (v) => setEmp((x) => ({ ...x, [k]: v }));
  const joined = emp.status !== 'ONBOARDING';
  const exited = emp.status === 'EXITED';
  const editable = (isNew ? can('CREATE') : can('EDIT')) && !exited;
  const masked = !!emp.sensitiveMasked;
  const checklist = docs?.data?.checklist || [];
  const pendingDocs = checklist.filter((c) => c.isMandatory && !['V', 'W'].includes(c.docStatus)).length;

  const save = async () => {
    if (!emp.firstName.trim()) { setTab('personal'); return toast.err('First name is required.'); }
    if (!emp.branchId) { setTab('employment'); return toast.err('Choose the branch.'); }
    setSaving(true);
    const res = await api.post('employees', clean(emp));
    setSaving(false);
    if (toast.result(res)) {
      if (isNew) go('employee', res.data.id, 'documents');
      else reload();
    }
  };

  if (!isNew && loading) return <Spinner />;
  if (!isNew && !data?.success) return <div className="alert alert-danger">{data?.message || 'Employee not found.'}</div>;

  const tabs = [
    { key: 'personal', label: 'Personal', icon: 'bi-person' },
    { key: 'employment', label: 'Employment', icon: 'bi-briefcase' },
    { key: 'statutory', label: 'Statutory & Bank', icon: 'bi-bank' },
    { key: 'clinical', label: 'Qualification & Registration', icon: 'bi-mortarboard' },
    ...(isNew ? [] : [
      { key: 'family', label: 'Family & Nominees', icon: 'bi-people' },
      { key: 'documents', label: 'Documents', icon: 'bi-folder2-open', badge: pendingDocs || null },
      { key: 'history', label: 'History', icon: 'bi-clock-history' }
    ])
  ];

  return (
    <>
      {isNew ? (
        <PageHeader icon={icon} title="New employee" subtitle="Starts in onboarding; mark as joined once the mandatory documents are verified">
          <a className="btn btn-sm btn-outline-secondary" href={listUrl}><i className="bi bi-arrow-left me-1"></i>Employees</a>
        </PageHeader>
      ) : (
        <div className="hr-emp-hero" ref={heroRef}>
          <span className="hr-avatar lg">{initials(`${emp.firstName} ${emp.lastName}`)}</span>
          <div>
            <h2>{[emp.title, emp.firstName, emp.middleName, emp.lastName].filter(Boolean).join(' ')}</h2>
            <div className="meta">{emp.employeeCode} · {emp.designationName || 'No designation'} · {emp.departmentName || 'No department'} · {emp.branchName}</div>
            <div className="mt-1"><StatusBadge status={emp.status} />
              {emp.dateOfJoining && <span className="meta ms-2">{emp.status === 'ONBOARDING' ? 'Expected to join' : 'Joined'} {fmtDate(emp.dateOfJoining)}</span>}
              {emp.status === 'PROBATION' && emp.probationEndDate && <span className="meta ms-2">· probation ends {fmtDate(emp.probationEndDate)}</span>}
            </div>
          </div>
          <div className="actions">
            <a className="btn btn-sm btn-light" href={listUrl}><i className="bi bi-arrow-left"></i></a>
            {can('STATUS') && emp.status === 'ONBOARDING' && <button className="btn btn-sm btn-light" onClick={() => setModal({ kind: 'status', action: 'JOIN' })}><i className="bi bi-door-open me-1"></i>Mark joined</button>}
            {can('APPROVE_GRACE') && emp.status === 'ONBOARDING' && pendingDocs > 0 && <button className="btn btn-sm btn-light" onClick={() => setModal({ kind: 'status', action: 'GRACE' })}><i className="bi bi-clock-history me-1"></i>Allow grace</button>}
            {can('STATUS') && emp.status === 'PROBATION' && <button className="btn btn-sm btn-light" onClick={() => setModal({ kind: 'status', action: 'CONFIRM' })}><i className="bi bi-patch-check me-1"></i>Confirm</button>}
            {can('MOVE') && ['PROBATION', 'CONFIRMED', 'NOTICE'].includes(emp.status) && <button className="btn btn-sm btn-light" onClick={() => setModal({ kind: 'move' })}><i className="bi bi-arrow-left-right me-1"></i>Promote / transfer</button>}
            {can('STATUS') && ['PROBATION', 'CONFIRMED'].includes(emp.status) && <button className="btn btn-sm btn-light" onClick={() => setModal({ kind: 'status', action: 'NOTICE' })}><i className="bi bi-hourglass-bottom me-1"></i>Notice</button>}
            {can('STATUS') && !exited && <button className="btn btn-sm btn-light text-danger" onClick={() => setModal({ kind: 'status', action: 'EXIT' })}><i className="bi bi-box-arrow-right me-1"></i>Exit</button>}
          </div>
        </div>
      )}

      {!isNew && emp.status === 'ONBOARDING' && pendingDocs > 0 && (
        <div className="alert alert-warning py-2 small d-flex align-items-center gap-2">
          <i className="bi bi-exclamation-triangle-fill"></i>
          <span>{pendingDocs} mandatory document(s) for this role are not verified yet. Joining is blocked for those without grace days
            {emp.docGraceUntil ? `; grace approved until ${fmtDate(emp.docGraceUntil)}` : ''}.</span>
          <button className="btn btn-sm btn-link ms-auto" onClick={() => setTab('documents')}>Open documents</button>
        </div>
      )}

      <Card>
        <Tabs tabs={tabs} active={tab} onChange={setTab} />

        {tab === 'personal' && (
          <div className="row g-3">
            <div className="hr-section-title col-12">Name and identity</div>
            <Field label="Title" col="col-md-1"><Select value={emp.title} onChange={set('title')} options={TITLES} placeholder="" disabled={!editable} /></Field>
            <Field label="First name" required col="col-md-3"><Input value={emp.firstName} onChange={set('firstName')} disabled={!editable} /></Field>
            <Field label="Middle name" col="col-md-2"><Input value={emp.middleName} onChange={set('middleName')} disabled={!editable} /></Field>
            <Field label="Last name" col="col-md-3"><Input value={emp.lastName} onChange={set('lastName')} disabled={!editable} /></Field>
            <Field label="Employee code" col="col-md-3" hint={isNew ? 'Leave empty to number automatically' : undefined}><Input value={emp.employeeCode} onChange={set('employeeCode')} disabled={!editable} /></Field>
            <Field label="Gender" col="col-md-2"><Select value={emp.gender} onChange={set('gender')} options={GENDER} disabled={!editable} /></Field>
            <Field label="Date of birth" col="col-md-2"><Input type="date" value={emp.dateOfBirth} onChange={set('dateOfBirth')} max={today()} disabled={!editable} /></Field>
            <Field label="Blood group" col="col-md-2"><Select value={emp.bloodGroup} onChange={set('bloodGroup')} options={BLOOD} disabled={!editable} /></Field>
            <Field label="Marital status" col="col-md-2"><Select value={emp.maritalStatus} onChange={set('maritalStatus')} options={MARITAL} disabled={!editable} /></Field>
            <Field label="Nationality" col="col-md-2"><Input value={emp.nationality} onChange={set('nationality')} disabled={!editable} /></Field>
            <div className="hr-section-title col-12">Contact</div>
            <Field label="Mobile" col="col-md-3"><Input value={emp.mobile} onChange={set('mobile')} disabled={!editable} inputMode="tel" /></Field>
            <Field label="Alternate mobile" col="col-md-3"><Input value={emp.alternateMobile} onChange={set('alternateMobile')} disabled={!editable} /></Field>
            <Field label="Official e-mail" col="col-md-3"><Input type="email" value={emp.officialEmail} onChange={set('officialEmail')} disabled={!editable} /></Field>
            <Field label="Personal e-mail" col="col-md-3"><Input type="email" value={emp.personalEmail} onChange={set('personalEmail')} disabled={!editable} /></Field>
            <Field label="Emergency contact" col="col-md-4"><Input value={emp.emergencyContactName} onChange={set('emergencyContactName')} disabled={!editable} /></Field>
            <Field label="Relation" col="col-md-4"><Input value={emp.emergencyContactRelation} onChange={set('emergencyContactRelation')} disabled={!editable} /></Field>
            <Field label="Emergency phone" col="col-md-4"><Input value={emp.emergencyContactPhone} onChange={set('emergencyContactPhone')} disabled={!editable} /></Field>
            <div className="hr-section-title col-12">Current address</div>
            <Field label="Address" col="col-md-6"><Input value={emp.currentAddress} onChange={set('currentAddress')} disabled={!editable} /></Field>
            <Field label="City" col="col-md-2"><Input value={emp.currentCity} onChange={set('currentCity')} disabled={!editable} /></Field>
            <Field label="State" col="col-md-2"><Input value={emp.currentState} onChange={set('currentState')} disabled={!editable} /></Field>
            <Field label="PIN" col="col-md-2"><Input value={emp.currentPincode} onChange={set('currentPincode')} disabled={!editable} /></Field>
            <div className="hr-section-title col-12 d-flex justify-content-between align-items-center">
              <span>Permanent address</span>
              {editable && <button type="button" className="btn btn-link btn-sm p-0" onClick={() => setEmp((x) => ({ ...x, permanentAddress: x.currentAddress, permanentCity: x.currentCity, permanentState: x.currentState, permanentPincode: x.currentPincode }))}>Same as current</button>}
            </div>
            <Field label="Address" col="col-md-6"><Input value={emp.permanentAddress} onChange={set('permanentAddress')} disabled={!editable} /></Field>
            <Field label="City" col="col-md-2"><Input value={emp.permanentCity} onChange={set('permanentCity')} disabled={!editable} /></Field>
            <Field label="State" col="col-md-2"><Input value={emp.permanentState} onChange={set('permanentState')} disabled={!editable} /></Field>
            <Field label="PIN" col="col-md-2"><Input value={emp.permanentPincode} onChange={set('permanentPincode')} disabled={!editable} /></Field>
          </div>
        )}

        {tab === 'employment' && (
          <div className="row g-3">
            {joined && <div className="col-12"><div className="alert alert-info py-2 small mb-0"><i className="bi bi-info-circle me-1"></i>
              After joining, branch, department, designation, grade, manager and employment type change only through <b>Promote / transfer</b>, so the history keeps every change with its date.</div></div>}
            <Field label="Branch" required col="col-md-4"><Select value={emp.branchId} onChange={set('branchId')} options={opts(L.branches)} disabled={!editable || joined} /></Field>
            <Field label="Department" col="col-md-4"><Select value={emp.departmentId} onChange={set('departmentId')} options={opts(L.departments)} disabled={!editable || joined} /></Field>
            <Field label="Sub-department / unit" col="col-md-4"><Input value={emp.subDepartment} onChange={set('subDepartment')} disabled={!editable} placeholder="e.g. ICU, Biochemistry" /></Field>
            <Field label="Designation" col="col-md-4" hint="Decides the mandatory document checklist"><Select value={emp.designationId} onChange={set('designationId')} options={opts(L.designations)} disabled={!editable || joined} /></Field>
            <Field label="Grade" col="col-md-4"><Select value={emp.gradeId} onChange={set('gradeId')} options={opts(L.grades)} disabled={!editable || joined} /></Field>
            <Field label="Employment type" col="col-md-4"><Select value={emp.employmentTypeId} onChange={set('employmentTypeId')} options={opts(L.employmentTypes)} disabled={!editable || joined} /></Field>
            <Field label="Reporting manager" col="col-md-4"><Select value={emp.reportingManagerId} onChange={set('reportingManagerId')} options={opts((L.managers || []).filter((m) => m.id !== emp.employeeId))} disabled={!editable || joined} /></Field>
            <Field label={joined ? 'Date of joining' : 'Expected date of joining'} col="col-md-2"><Input type="date" value={emp.dateOfJoining} onChange={set('dateOfJoining')} disabled={!editable || joined} /></Field>
            <Field label="Probation ends" col="col-md-2" hint="Defaults from the employment type"><Input type="date" value={emp.probationEndDate} onChange={set('probationEndDate')} disabled={!editable} /></Field>
            <Field label="Contract ends" col="col-md-2"><Input type="date" value={emp.contractEndDate} onChange={set('contractEndDate')} disabled={!editable} /></Field>
            <Field label="Notice period (days)" col="col-md-2"><Input type="number" value={emp.noticePeriodDays} onChange={set('noticePeriodDays')} disabled={!editable} min={0} /></Field>
            {emp.confirmationDate && <Field label="Confirmed on" col="col-md-2"><Input type="date" value={emp.confirmationDate} onChange={() => {}} disabled /></Field>}
            {emp.dateOfExit && <Field label={emp.status === 'NOTICE' ? 'Last working day' : 'Date of exit'} col="col-md-2"><Input type="date" value={emp.dateOfExit} onChange={() => {}} disabled /></Field>}
          </div>
        )}

        {tab === 'statutory' && (
          <div className="row g-3">
            {masked && <div className="col-12"><div className="alert alert-secondary py-2 small mb-0"><i className="bi bi-lock me-1"></i>Identity and bank numbers are masked for your role; they are kept as they are when you save.</div></div>}
            <div className="hr-section-title col-12">Identity</div>
            <Field label="Aadhaar number" col="col-md-3"><Input value={emp.aadhaarNo} onChange={set('aadhaarNo')} disabled={!editable || masked} maxLength={14} /></Field>
            <Field label="PAN" col="col-md-3"><Input value={emp.pan} onChange={(v) => set('pan')(v.toUpperCase())} disabled={!editable || masked} maxLength={10} /></Field>
            <Field label="Passport number" col="col-md-3"><Input value={emp.passportNo} onChange={set('passportNo')} disabled={!editable || masked} /></Field>
            <Field label="Passport expiry" col="col-md-3"><Input type="date" value={emp.passportExpiry} onChange={set('passportExpiry')} disabled={!editable} /></Field>
            <div className="hr-section-title col-12">PF, ESI, PT, LWF and tax</div>
            <Field label="UAN" col="col-md-3"><Input value={emp.uan} onChange={set('uan')} disabled={!editable} /></Field>
            <Field label="PF number" col="col-md-3"><Input value={emp.pfNumber} onChange={set('pfNumber')} disabled={!editable} /></Field>
            <Field label="ESIC IP number" col="col-md-3"><Input value={emp.esicNumber} onChange={set('esicNumber')} disabled={!editable} /></Field>
            <Field label="Tax regime" col="col-md-3"><Select value={emp.taxRegime} onChange={set('taxRegime')} options={REGIME} allowEmpty={false} disabled={!editable} /></Field>
            <Field label="PT state" col="col-md-3"><Input value={emp.ptState} onChange={set('ptState')} disabled={!editable} /></Field>
            <Field label="LWF state" col="col-md-3"><Input value={emp.lwfState} onChange={set('lwfState')} disabled={!editable} /></Field>
            <div className="col-md-6 d-flex gap-4 align-items-end flex-wrap">
              <Check id="pf" label="PF applicable" checked={emp.isPFApplicable} onChange={set('isPFApplicable')} disabled={!editable} />
              <Check id="eps" label="EPS eligible" checked={emp.isEPSEligible} onChange={set('isEPSEligible')} disabled={!editable} />
              <Check id="esi" label="ESI applicable" checked={emp.isESIApplicable} onChange={set('isESIApplicable')} disabled={!editable} />
            </div>
            <div className="hr-section-title col-12">Salary payment</div>
            <Field label="Pay mode" col="col-md-2"><Select value={emp.payMode} onChange={set('payMode')} options={PAYMODE} allowEmpty={false} disabled={!editable} /></Field>
            <Field label="Bank" col="col-md-3"><Input value={emp.bankName} onChange={set('bankName')} disabled={!editable} /></Field>
            <Field label="Account number" col="col-md-3"><Input value={emp.bankAccountNo} onChange={set('bankAccountNo')} disabled={!editable || masked} /></Field>
            <Field label="IFSC" col="col-md-2"><Input value={emp.ifsc} onChange={(v) => set('ifsc')(v.toUpperCase())} disabled={!editable} maxLength={11} /></Field>
            <Field label="Account holder" col="col-md-2"><Input value={emp.accountHolderName} onChange={set('accountHolderName')} disabled={!editable} /></Field>
            <Field label="Cost centre" col="col-md-3"><Input value={emp.costCentre} onChange={set('costCentre')} disabled={!editable} /></Field>
          </div>
        )}

        {tab === 'clinical' && (
          <div className="row g-3">
            <Field label="Highest qualification" col="col-md-4"><Input value={emp.qualification} onChange={set('qualification')} disabled={!editable} placeholder="e.g. B.Sc Nursing, DMLT, MD Pathology" /></Field>
            <Field label="Specialisation" col="col-md-4"><Input value={emp.specialisation} onChange={set('specialisation')} disabled={!editable} /></Field>
            <div className="hr-section-title col-12">Professional registration</div>
            <Field label="Council" col="col-md-4"><Input value={emp.councilName} onChange={set('councilName')} disabled={!editable} placeholder="e.g. West Bengal Nursing Council" /></Field>
            <Field label="Registration number" col="col-md-4"><Input value={emp.registrationNo} onChange={set('registrationNo')} disabled={!editable} /></Field>
            <Field label="Valid until" col="col-md-4"><Input type="date" value={emp.registrationExpiry} onChange={set('registrationExpiry')} disabled={!editable} /></Field>
            <div className="col-12 small text-muted">The registration certificate itself is uploaded and verified under <b>Documents</b>; the roster will block clinical duty when it has expired.</div>
          </div>
        )}

        {tab === 'family' && <FamilyTab employeeId={employeeId} family={family} setFamily={setFamily} editable={editable} onSaved={reload} />}
        {tab === 'documents' && <DocumentsTab employeeId={employeeId} docs={docs} reload={() => { reloadDocs(); reload(); }} canUpload={can('DOC_UPLOAD') && !exited} />}
        {tab === 'history' && <History events={data?.data?.events || []} />}

        {['personal', 'employment', 'statutory', 'clinical'].includes(tab) && editable && (
          <StickyActions hint={isNew ? 'The employee starts in onboarding.' : 'Changes on every tab are saved together.'}>
            <a className="btn btn-sm btn-outline-secondary" href={listUrl}>Cancel</a>
            <button className="btn btn-sm btn-emr px-4" disabled={saving} onClick={save}>
              {saving ? <span className="spinner-border spinner-border-sm me-1"></span> : <i className="bi bi-check2 me-1"></i>}{isNew ? 'Create employee' : 'Save changes'}
            </button>
          </StickyActions>
        )}
      </Card>

      {modal?.kind === 'status' && <StatusModal action={modal.action} employeeId={employeeId} emp={emp} onClose={() => setModal(null)} onDone={() => { setModal(null); reload(); reloadDocs(); }} />}
      {modal?.kind === 'move' && <MoveModal employeeId={employeeId} emp={emp} L={L} onClose={() => setModal(null)} onDone={() => { setModal(null); reload(); reloadDocs(); }} />}
    </>
  );
}

// ── family and nominees ───────────────────────────────────────────────────────────────────────
function FamilyTab({ employeeId, family, setFamily, editable, onSaved }) {
  const toast = useToast();
  const [saving, setSaving] = useState(false);
  const upd = (i, k, v) => setFamily((rows) => rows.map((r, j) => (j === i ? { ...r, [k]: v } : r)));
  const pf = family.reduce((s, r) => s + (Number(r.pfNomineeShare) || 0), 0);
  const gr = family.reduce((s, r) => s + (Number(r.gratuityNomineeShare) || 0), 0);
  const save = async () => {
    setSaving(true);
    const res = await api.post(`employees/${employeeId}/family`, family.map(clean));
    setSaving(false);
    if (toast.result(res)) onSaved();
  };
  return (
    <>
      <div className="table-responsive">
        <table className="table hr-table">
          <thead><tr><th>Name</th><th>Relation</th><th>Date of birth</th><th>Gender</th><th>Mobile</th><th>Dependant</th><th>PF nominee %</th><th>Gratuity nominee %</th><th></th></tr></thead>
          <tbody>
            {family.map((r, i) => (
              <tr key={i}>
                <td><Input value={r.name} onChange={(v) => upd(i, 'name', v)} disabled={!editable} /></td>
                <td><Select value={r.relation} onChange={(v) => upd(i, 'relation', v)} options={RELATIONS} disabled={!editable} /></td>
                <td><Input type="date" value={r.dateOfBirth} onChange={(v) => upd(i, 'dateOfBirth', v)} disabled={!editable} /></td>
                <td><Select value={r.gender} onChange={(v) => upd(i, 'gender', v)} options={GENDER} disabled={!editable} /></td>
                <td><Input value={r.mobile} onChange={(v) => upd(i, 'mobile', v)} disabled={!editable} /></td>
                <td className="text-center"><input type="checkbox" className="form-check-input" checked={!!r.isDependent} onChange={(e) => upd(i, 'isDependent', e.target.checked)} disabled={!editable} /></td>
                <td style={{ width: 110 }}><Input type="number" value={r.pfNomineeShare} onChange={(v) => upd(i, 'pfNomineeShare', v)} disabled={!editable} min={0} max={100} /></td>
                <td style={{ width: 110 }}><Input type="number" value={r.gratuityNomineeShare} onChange={(v) => upd(i, 'gratuityNomineeShare', v)} disabled={!editable} min={0} max={100} /></td>
                <td>{editable && <button className="btn btn-sm btn-link text-danger" onClick={() => setFamily((rows) => rows.filter((_, j) => j !== i))}><i className="bi bi-trash"></i></button>}</td>
              </tr>
            ))}
          </tbody>
          <tfoot><tr className="small"><td colSpan={6} className="text-end text-muted">Shares must add up to 100% (or stay empty)</td>
            <td className={pf && pf !== 100 ? 'text-danger fw-bold' : ''}>{pf}%</td><td className={gr && gr !== 100 ? 'text-danger fw-bold' : ''}>{gr}%</td><td></td></tr></tfoot>
        </table>
      </div>
      {family.length === 0 && <Empty icon="bi-people" text="No family members recorded." />}
      {editable && (
        <StickyActions>
          <button className="btn btn-sm btn-outline-emr me-auto" onClick={() => setFamily((r) => [...r, { name: '', relation: '', isDependent: false }])}><i className="bi bi-plus me-1"></i>Add member</button>
          <button className="btn btn-sm btn-emr" disabled={saving} onClick={save}><i className="bi bi-check2 me-1"></i>Save family</button>
        </StickyActions>
      )}
    </>
  );
}

// ── documents: the role checklist, uploads, versions ──────────────────────────────────────────
function DocumentsTab({ employeeId, docs, reload, canUpload }) {
  const [upload, setUpload] = useState(null);
  if (!docs) return <Spinner />;
  if (!docs.success) return <div className="alert alert-danger">{docs.message}</div>;
  const { checklist, documents, history } = docs.data;
  const required = new Set(checklist.map((c) => c.documentTypeId));
  const others = documents.filter((d) => !required.has(d.documentTypeId));
  const mandatory = checklist.filter((c) => c.isMandatory);
  const done = mandatory.filter((c) => ['V', 'W'].includes(c.docStatus)).length;
  const pct = mandatory.length ? Math.round((100 * done) / mandatory.length) : 100;
  const byType = Object.fromEntries(documents.map((d) => [d.documentTypeId, d]));

  return (
    <>
      <div className="row g-3 align-items-center mb-2">
        <div className="col-md-6">
          <div className="small text-muted mb-1">{done} of {mandatory.length} mandatory documents verified for this role</div>
          <div className="hr-progress"><span style={{ width: `${pct}%` }}></span></div>
        </div>
        <div className="col-md-6 text-md-end">
          {canUpload && <button className="btn btn-sm btn-emr" onClick={() => setUpload({})}><i className="bi bi-upload me-1"></i>Upload a document</button>}
          <a className="btn btn-sm btn-outline-emr ms-2" href="/Documents"><i className="bi bi-patch-check me-1"></i>Verification queue</a>
        </div>
      </div>

      <div className="hr-section-title">Checklist for this designation</div>
      {checklist.length === 0 ? <Empty icon="bi-card-checklist" text="No checklist applies. Set the designation, or define its documents in Masters > Document Types & Checklists." /> :
        checklist.map((c) => {
          const d = byType[c.documentTypeId];
          return (
            <div className="hr-checklist-row" key={c.documentTypeId}>
              <i className={`bi ${['V', 'W'].includes(c.docStatus) ? 'bi-check-circle-fill text-success' : c.docStatus === 'P' ? 'bi-hourglass-split text-warning' : 'bi-circle text-danger'} fs-5`}></i>
              <div className="flex-grow-1">
                <div className="fw-semibold">{c.docName} {c.isMandatory ? <span className="badge text-bg-light border ms-1">Mandatory</span> : null}
                  {c.graceDays > 0 && <span className="small text-muted ms-2">{c.graceDays} days grace after joining</span>}</div>
                <div className="small text-muted">
                  {c.category.toLowerCase()}
                  {d?.documentNo && <> · No. {d.documentNo}</>}
                  {d?.expiryDate && <> · valid until {fmtDate(d.expiryDate)}</>}
                  {d?.verificationRemarks && <> · {d.verificationRemarks}</>}
                </div>
              </div>
              <DocBadge status={c.docStatus} />
              {d?.fileName && <a className="btn btn-sm btn-outline-secondary" target="_blank" rel="noreferrer" href={api.fileUrl(`documents/${d.employeeDocumentId}/file`)} title={d.fileName}><i className="bi bi-eye"></i></a>}
              {canUpload && <button className="btn btn-sm btn-outline-emr" onClick={() => setUpload({ documentTypeId: c.documentTypeId })}>{d ? 'Replace / renew' : 'Upload'}</button>}
            </div>
          );
        })}

      {others.length > 0 && (
        <>
          <div className="hr-section-title">Other documents</div>
          {others.map((d) => (
            <div className="hr-checklist-row" key={d.employeeDocumentId}>
              <i className="bi bi-file-earmark-text fs-5 text-muted"></i>
              <div className="flex-grow-1"><div className="fw-semibold">{d.docName}</div>
                <div className="small text-muted">{d.documentNo && <>No. {d.documentNo} · </>}uploaded {fmtDateTime(d.uploadedDate)}</div></div>
              <DocBadge status={d.docStatus} />
              {d.fileName && <a className="btn btn-sm btn-outline-secondary" target="_blank" rel="noreferrer" href={api.fileUrl(`documents/${d.employeeDocumentId}/file`)}><i className="bi bi-eye"></i></a>}
            </div>
          ))}
        </>
      )}

      {history.length > 0 && (
        <details className="mt-3">
          <summary className="small text-muted">Earlier versions ({history.length})</summary>
          <ul className="small mt-2">{history.map((h) => (
            <li key={h.employeeDocumentId}>{h.docName} {h.documentNo && `· ${h.documentNo}`} · {h.expiryDate ? `valid until ${fmtDate(h.expiryDate)} · ` : ''}uploaded {fmtDate(h.uploadedDate)}
              {h.fileName && <> · <a target="_blank" rel="noreferrer" href={api.fileUrl(`documents/${h.employeeDocumentId}/file`)}>view</a></>}</li>
          ))}</ul>
        </details>
      )}

      {upload && <UploadModal employeeId={employeeId} preset={upload.documentTypeId} onClose={() => setUpload(null)} onDone={() => { setUpload(null); reload(); }} />}
    </>
  );
}

function UploadModal({ employeeId, preset, onClose, onDone }) {
  const toast = useToast();
  const [types] = useLoad(() => api.get('employees/lookups'));
  const [m, setM] = useState({ documentTypeId: preset || '', documentNo: '', issuedBy: '', issueDate: '', expiryDate: '' });
  const [file, setFile] = useState(null);
  const [busy, setBusy] = useState(false);
  const set = (k) => (v) => setM((x) => ({ ...x, [k]: v }));
  const submit = async () => {
    if (!m.documentTypeId) return toast.err('Choose the document type.');
    if (!file) return toast.err('Choose the file to upload.');
    const fd = new FormData();
    Object.entries(m).forEach(([k, v]) => v && fd.append(k, v));
    fd.append('file', file);
    setBusy(true);
    const res = await api.upload(`employees/${employeeId}/documents`, fd);
    setBusy(false);
    if (toast.result(res)) onDone();
  };
  return (
    <Modal title="Upload document" onClose={onClose}
           footer={<><button className="btn btn-sm btn-outline-secondary" onClick={onClose}>Cancel</button>
             <button className="btn btn-sm btn-emr" disabled={busy} onClick={submit}>{busy && <span className="spinner-border spinner-border-sm me-1"></span>}Upload</button></>}>
      <div className="row g-3">
        <Field label="Document" required col="col-12"><Select value={m.documentTypeId} onChange={set('documentTypeId')} options={opts(types?.data?.documentTypes)} /></Field>
        <Field label="Number" col="col-md-6" hint="Registration / certificate / ID number"><Input value={m.documentNo} onChange={set('documentNo')} /></Field>
        <Field label="Issued by" col="col-md-6"><Input value={m.issuedBy} onChange={set('issuedBy')} /></Field>
        <Field label="Issue date" col="col-md-6"><Input type="date" value={m.issueDate} onChange={set('issueDate')} max={today()} /></Field>
        <Field label="Valid until" col="col-md-6" hint="Needed for registrations and certificates that expire"><Input type="date" value={m.expiryDate} onChange={set('expiryDate')} /></Field>
        <Field label="File" required col="col-12" hint="PDF, JPG, PNG or WEBP up to 10 MB. Stored encrypted.">
          <input type="file" className="form-control form-control-sm" accept=".pdf,.jpg,.jpeg,.png,.webp" onChange={(e) => setFile(e.target.files[0] || null)} />
        </Field>
      </div>
    </Modal>
  );
}

// ── lifecycle ─────────────────────────────────────────────────────────────────────────────────
function History({ events }) {
  if (!events.length) return <Empty icon="bi-clock-history" text="No history yet." />;
  const change = (label, from, to) => (to ? <div className="small">{label}: <span className="text-muted">{from || '—'}</span> <i className="bi bi-arrow-right"></i> <b>{to}</b></div> : null);
  return (
    <ul className="hr-timeline">
      {events.map((e) => (
        <li key={e.eventId}>
          <span className="dot"><i className={`bi ${EVENT_ICON[e.eventType] || 'bi-dot'}`}></i></span>
          <div className="fw-semibold">{EVENT_LABEL[e.eventType] || e.eventType} <span className="text-muted small fw-normal">effective {fmtDate(e.effectiveDate)}</span></div>
          {e.eventType === 'CREATED' ? null : <>
            {change('Branch', e.fromBranch, e.toBranch)}
            {change('Department', e.fromDepartment, e.toDepartment)}
            {change('Designation', e.fromDesignation, e.toDesignation)}
            {change('Grade', e.fromGrade, e.toGrade)}
            {change('Reporting manager', e.fromManager, e.toManager)}
            {change('Employment type', e.fromEmploymentType, e.toEmploymentType)}
          </>}
          {e.remarks && <div className="small">{e.remarks}</div>}
          <div className="small text-muted">{e.createdByName || 'System'} · {fmtDateTime(e.createdDate)}</div>
        </li>
      ))}
    </ul>
  );
}

const ACTION = {
  JOIN: { title: 'Mark as joined', date: 'Date of joining', btn: 'Mark joined' },
  GRACE: { title: 'Allow joining with documents pending', date: null, btn: 'Approve grace' },
  CONFIRM: { title: 'Confirm employee', date: 'Confirmation date', btn: 'Confirm' },
  NOTICE: { title: 'Record notice / resignation', date: 'Last working day', btn: 'Record notice' },
  EXIT: { title: 'Record exit', date: 'Date of exit', btn: 'Record exit' }
};

function StatusModal({ action, employeeId, emp, onClose, onDone }) {
  const toast = useToast();
  const a = ACTION[action];
  const [m, setM] = useState({ effectiveDate: action === 'JOIN' && emp.dateOfJoining ? String(emp.dateOfJoining).slice(0, 10) : action === 'NOTICE' && emp.noticePeriodDays ? addDays(emp.noticePeriodDays) : today(), graceUntil: addDays(30), remarks: '' });
  const [busy, setBusy] = useState(false);
  const submit = async () => {
    if ((action === 'EXIT' || action === 'GRACE' || action === 'NOTICE') && !m.remarks.trim()) return toast.err('Add the reason.');
    setBusy(true);
    const res = await api.post(`employees/${employeeId}/status`, clean({ action, ...m }));
    setBusy(false);
    if (toast.result(res)) onDone();
  };
  return (
    <Modal title={a.title} onClose={onClose}
           footer={<><button className="btn btn-sm btn-outline-secondary" onClick={onClose}>Cancel</button>
             <button className={`btn btn-sm ${action === 'EXIT' ? 'btn-danger' : 'btn-emr'}`} disabled={busy} onClick={submit}>{a.btn}</button></>}>
      <div className="row g-3">
        {action === 'JOIN' && <div className="col-12 small text-muted">Mandatory documents with no grace days must be verified first (or an HR head must allow a grace period).</div>}
        {action === 'CONFIRM' && <div className="col-12 small text-muted">Every mandatory document must be verified or waived before confirmation.</div>}
        {action === 'EXIT' && <div className="col-12 small text-danger">The employee's own eMediHROne+ login is deactivated with the exit.</div>}
        {a.date && <Field label={a.date} col="col-md-6"><Input type="date" value={m.effectiveDate} onChange={(v) => setM((x) => ({ ...x, effectiveDate: v }))} /></Field>}
        {action === 'GRACE' && <Field label="Documents may stay pending until" col="col-md-6"><Input type="date" value={m.graceUntil} min={today()} onChange={(v) => setM((x) => ({ ...x, graceUntil: v }))} /></Field>}
        <Field label={action === 'EXIT' ? 'Reason for exit' : 'Remarks'} required={['EXIT', 'GRACE', 'NOTICE'].includes(action)} col="col-12">
          <textarea className="form-control form-control-sm" rows={3} value={m.remarks} onChange={(e) => setM((x) => ({ ...x, remarks: e.target.value }))}></textarea>
        </Field>
      </div>
    </Modal>
  );
}

function addDays(n) {
  const d = new Date();
  d.setDate(d.getDate() + Number(n || 0));
  return d.toISOString().slice(0, 10);
}

const MOVES = [
  { value: 'PROMOTION', label: 'Promotion (designation and/or grade)' },
  { value: 'TRANSFER', label: 'Transfer (branch and/or department)' },
  { value: 'REDESIGNATION', label: 'Redesignation' },
  { value: 'MANAGER_CHANGE', label: 'Change of reporting manager' },
  { value: 'TYPE_CHANGE', label: 'Change of employment type (e.g. contract to permanent)' }
];

function MoveModal({ employeeId, emp, L, onClose, onDone }) {
  const toast = useToast();
  const [m, setM] = useState({ eventType: 'PROMOTION', effectiveDate: today(), toBranchId: '', toDepartmentId: '', toDesignationId: '', toGradeId: '', toManagerId: '', toEmploymentTypeId: '', remarks: '' });
  const [busy, setBusy] = useState(false);
  const set = (k) => (v) => setM((x) => ({ ...x, [k]: v }));
  const show = useMemo(() => ({
    branch: m.eventType === 'TRANSFER', department: ['TRANSFER', 'PROMOTION'].includes(m.eventType),
    designation: ['PROMOTION', 'REDESIGNATION'].includes(m.eventType), grade: ['PROMOTION', 'REDESIGNATION'].includes(m.eventType),
    manager: ['TRANSFER', 'PROMOTION', 'MANAGER_CHANGE'].includes(m.eventType), type: m.eventType === 'TYPE_CHANGE'
  }), [m.eventType]);
  const submit = async () => {
    const changed = ['toBranchId', 'toDepartmentId', 'toDesignationId', 'toGradeId', 'toManagerId', 'toEmploymentTypeId'].some((k) => m[k]);
    if (!changed) return toast.err('Choose at least one new value.');
    setBusy(true);
    const res = await api.post(`employees/${employeeId}/move`, clean(m));
    setBusy(false);
    if (toast.result(res)) onDone();
  };
  const current = (label, value) => <div className="form-text">Now: {value || '—'}</div>;
  return (
    <Modal title="Promotion, transfer or change" onClose={onClose}
           footer={<><button className="btn btn-sm btn-outline-secondary" onClick={onClose}>Cancel</button>
             <button className="btn btn-sm btn-emr" disabled={busy} onClick={submit}>Save change</button></>}>
      <div className="row g-3">
        <Field label="Change" col="col-md-8"><Select value={m.eventType} onChange={set('eventType')} options={MOVES} allowEmpty={false} /></Field>
        <Field label="Effective from" col="col-md-4"><Input type="date" value={m.effectiveDate} onChange={set('effectiveDate')} /></Field>
        {show.branch && <Field label="New branch" col="col-md-6"><Select value={m.toBranchId} onChange={set('toBranchId')} options={opts(L.branches)} />{current('Branch', emp.branchName)}</Field>}
        {show.department && <Field label="New department" col="col-md-6"><Select value={m.toDepartmentId} onChange={set('toDepartmentId')} options={opts(L.departments)} />{current('Department', emp.departmentName)}</Field>}
        {show.designation && <Field label="New designation" col="col-md-6"><Select value={m.toDesignationId} onChange={set('toDesignationId')} options={opts(L.designations)} />{current('Designation', emp.designationName)}</Field>}
        {show.grade && <Field label="New grade" col="col-md-6"><Select value={m.toGradeId} onChange={set('toGradeId')} options={opts(L.grades)} />{current('Grade', emp.gradeName)}</Field>}
        {show.manager && <Field label="New reporting manager" col="col-md-6"><Select value={m.toManagerId} onChange={set('toManagerId')} options={opts((L.managers || []).filter((x) => x.id !== employeeId))} />{current('Manager', emp.reportingManagerName)}</Field>}
        {show.type && <Field label="New employment type" col="col-md-6"><Select value={m.toEmploymentTypeId} onChange={set('toEmploymentTypeId')} options={opts(L.employmentTypes)} />{current('Type', emp.employmentTypeName)}</Field>}
        <Field label="Remarks" col="col-12"><textarea className="form-control form-control-sm" rows={2} value={m.remarks} onChange={(e) => set('remarks')(e.target.value)}></textarea></Field>
        {show.designation && <div className="col-12 small text-muted"><i className="bi bi-info-circle me-1"></i>A new designation brings its own mandatory documents; they appear on the Documents tab.</div>}
      </div>
    </Modal>
  );
}
