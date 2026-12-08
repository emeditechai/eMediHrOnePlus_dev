import React from 'react';
import MasterCrud, { activeColumn } from '../masters/MasterCrud.jsx';

export default function Branches({ title, icon }) {
  return (
    <MasterCrud title={title} icon={icon} subtitle="Hospitals, labs and clinics of the company" listPath="org/branches" savePath="org/branches" idKey="branchId"
      blank={{ branchId: 0, branchCode: '', branchName: '', address: '', city: '', state: '', pincode: '', country: 'India', isHOBranch: false, isLab: false, isActive: true }}
      columns={[
        { key: 'branchCode', label: 'Code' }, { key: 'branchName', label: 'Branch', render: (r) => <>{r.branchName}{r.isHOBranch && <span className="badge text-bg-light border ms-1">HO</span>}{r.isLab && <span className="badge text-bg-light border ms-1">Lab</span>}</> },
        { key: 'city', label: 'City' }, { key: 'state', label: 'State' }, { key: 'employeeCount', label: 'Employees' }, activeColumn
      ]}
      fields={[
        { key: 'branchCode', label: 'Code', required: true, upper: true, col: 'col-md-4' }, { key: 'branchName', label: 'Name', required: true, col: 'col-md-8' },
        { key: 'address', label: 'Address', col: 'col-12' }, { key: 'city', label: 'City', col: 'col-md-4' }, { key: 'state', label: 'State', col: 'col-md-4', hint: 'Decides PT and LWF' },
        { key: 'pincode', label: 'PIN', col: 'col-md-4' }, { key: 'isHOBranch', label: 'Head office', type: 'check', col: 'col-md-4' },
        { key: 'isLab', label: 'Laboratory', type: 'check', col: 'col-md-4' }, { key: 'isActive', label: 'Active', type: 'check', col: 'col-md-4' }
      ]} />
  );
}
