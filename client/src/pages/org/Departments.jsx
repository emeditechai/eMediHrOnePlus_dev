import React from 'react';
import MasterCrud, { activeColumn } from '../masters/MasterCrud.jsx';

const TYPES = ['OPD', 'IPD', 'LAB', 'RADIOLOGY', 'PHARMACY', 'ADMIN', 'SUPPORT', 'CLINICAL', 'OTHER'].map((t) => ({ value: t, label: t }));

export default function Departments({ title, icon }) {
  return (
    <MasterCrud title={title} icon={icon} subtitle="OPD, laboratory, IPD and support departments" listPath="org/departments" savePath="org/departments" idKey="deptId"
      blank={{ deptId: 0, deptCode: '', deptName: '', deptType: 'OPD', isActive: true }}
      columns={[{ key: 'deptCode', label: 'Code' }, { key: 'deptName', label: 'Department' }, { key: 'deptType', label: 'Type' }, { key: 'employeeCount', label: 'Employees' }, activeColumn]}
      fields={[
        { key: 'deptCode', label: 'Code', required: true, upper: true, col: 'col-md-4' }, { key: 'deptName', label: 'Name', required: true, col: 'col-md-8' },
        { key: 'deptType', label: 'Type', type: 'select', options: TYPES, required: true }, { key: 'isActive', label: 'Active', type: 'check' }
      ]} />
  );
}
