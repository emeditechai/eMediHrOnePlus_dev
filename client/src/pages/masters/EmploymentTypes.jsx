import React from 'react';
import MasterCrud, { activeColumn } from './MasterCrud.jsx';

export default function EmploymentTypes({ title, icon }) {
  return (
    <MasterCrud title={title} icon={icon} subtitle="Permanent, contract, trainee, resident, visiting consultant" listPath="masters/employment-types"
      savePath="masters/employment-types" idKey="employmentTypeId"
      blank={{ employmentTypeId: 0, typeCode: '', typeName: '', defaultProbationMonths: 0, isFixedTerm: false, isActive: true }}
      columns={[
        { key: 'typeCode', label: 'Code' }, { key: 'typeName', label: 'Employment type' },
        { key: 'defaultProbationMonths', label: 'Probation (months)' },
        { key: 'isFixedTerm', label: 'Fixed term', render: (r) => (r.isFixedTerm ? <i className="bi bi-check-lg text-success"></i> : '') }, activeColumn
      ]}
      fields={[
        { key: 'typeCode', label: 'Code', required: true, upper: true, col: 'col-md-4' }, { key: 'typeName', label: 'Name', required: true, col: 'col-md-8' },
        { key: 'defaultProbationMonths', label: 'Probation (months)', type: 'number', hint: '0 = confirmed on joining' },
        { key: 'isFixedTerm', label: 'Fixed-term (has a contract end date)', type: 'check' }, { key: 'isActive', label: 'Active', type: 'check' }
      ]} />
  );
}
