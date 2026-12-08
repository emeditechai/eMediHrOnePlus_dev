import React from 'react';
import { api } from '../../lib/api.js';
import { opts, useLoad } from '../../lib/ui.jsx';
import MasterCrud, { activeColumn } from './MasterCrud.jsx';

export const FAMILIES = ['DOCTOR', 'NURSING', 'LAB', 'RADIOLOGY', 'PHARMACY', 'PARAMEDIC', 'ADMIN', 'SUPPORT'].map((f) => ({ value: f, label: f.charAt(0) + f.slice(1).toLowerCase() }));

export default function Designations({ title, icon }) {
  const [grades] = useLoad(() => api.get('employees/lookups'));
  return (
    <MasterCrud title={title} icon={icon} subtitle="Job roles; each carries its mandatory document checklist" listPath="masters/designations" savePath="masters/designations"
      idKey="designationId" lookups={grades?.data}
      blank={{ designationId: 0, designationCode: '', designationName: '', roleFamily: 'ADMIN', isClinical: false, defaultGradeId: '', isActive: true }}
      columns={[
        { key: 'designationCode', label: 'Code' }, { key: 'designationName', label: 'Designation' },
        { key: 'roleFamily', label: 'Role family', render: (r) => r.roleFamily.charAt(0) + r.roleFamily.slice(1).toLowerCase() },
        { key: 'isClinical', label: 'Clinical', render: (r) => (r.isClinical ? <i className="bi bi-check-lg text-success"></i> : '') },
        { key: 'defaultGradeName', label: 'Default grade' },
        { key: 'mandatoryDocCount', label: 'Mandatory docs' }, { key: 'employeeCount', label: 'Employees' }, activeColumn
      ]}
      fields={[
        { key: 'designationCode', label: 'Code', required: true, upper: true, col: 'col-md-4' },
        { key: 'designationName', label: 'Name', required: true, col: 'col-md-8' },
        { key: 'roleFamily', label: 'Role family', type: 'select', options: FAMILIES, required: true },
        { key: 'defaultGradeId', label: 'Default grade', type: 'select', options: (l) => opts(l?.grades) },
        { key: 'isClinical', label: 'Clinical role (registration needed)', type: 'check' },
        { key: 'isActive', label: 'Active', type: 'check' }
      ]} />
  );
}
