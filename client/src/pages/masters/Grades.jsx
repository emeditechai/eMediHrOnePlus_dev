import React from 'react';
import MasterCrud, { activeColumn } from './MasterCrud.jsx';

const money = (v) => (v === null || v === undefined || v === '' ? '' : Number(v).toLocaleString('en-IN', { maximumFractionDigits: 0 }));

export default function Grades({ title, icon }) {
  return (
    <MasterCrud title={title} icon={icon} subtitle="Pay grades with the monthly pay band of each" listPath="masters/grades" savePath="masters/grades" idKey="gradeId"
      blank={{ gradeId: 0, gradeCode: '', gradeName: '', bandMin: '', bandMax: '', sortOrder: 0, isActive: true }}
      columns={[
        { key: 'gradeCode', label: 'Code' }, { key: 'gradeName', label: 'Grade' },
        { key: 'bandMin', label: 'Band from (₹)', render: (r) => money(r.bandMin) }, { key: 'bandMax', label: 'Band to (₹)', render: (r) => money(r.bandMax) },
        { key: 'sortOrder', label: 'Order' }, activeColumn
      ]}
      fields={[
        { key: 'gradeCode', label: 'Code', required: true, upper: true, col: 'col-md-4' }, { key: 'gradeName', label: 'Name', required: true, col: 'col-md-8' },
        { key: 'bandMin', label: 'Band from (₹ per month)', type: 'number' }, { key: 'bandMax', label: 'Band to (₹ per month)', type: 'number' },
        { key: 'sortOrder', label: 'Order', type: 'number' }, { key: 'isActive', label: 'Active', type: 'check' }
      ]} />
  );
}
