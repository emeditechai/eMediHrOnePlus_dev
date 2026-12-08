"""
eMediHROne+ data dictionary configuration (same engine as ecare360plus Tools/datadictionary).

Edit this file when a module is reworked or a new one is added:
  * new table      -> add it to the right module's "tables" (until then it is listed under "Other ... tables")
  * new module     -> add a dict(code=..., part=..., name=..., intro=..., tables=[...]) to MODULES
  * new part       -> add it to PARTS and give it name patterns in PART_RULES
  * descriptions   -> MS_Description in the SQL script (best: EXEC dbo.usp_Dd_Describe ...), or TABLE_DESC / COL_DESC here
  * logical links  -> ALIAS / CONTEXT_ALIAS / OVERRIDE / CONDITIONAL
Then run: python3 Tools/datadictionary/update_data_dictionary.py
"""

# ── document wording ─────────────────────────────────────────────────────────────────────────────
DOC_PRODUCT = "eMediHROne+"
DOC_SHORT = "HR, Attendance and Payroll"
DOC_SUBTITLE = "Organisation · Security · Employee core — module-wise tables, columns and relations"
DOC_DATABASE = "Dev_eMediHROne"
DOC_SCOPE = "Organisation and security foundation, HR masters, employee master and documents"
DOCX_NAME = "Data_Dictionary_eMediHROne.docx"

DOC_INTRO = [
    "This data dictionary describes every database table of {PRODUCT}, grouped by business module. For each table it "
    "gives the purpose, the primary and unique keys, every column with its data type, nullability, default and meaning, "
    "and the relations to other tables in both directions.",
    "It was generated from the live database schema ({DATABASE}) on {DATE}, so names, data types and defaults match the "
    "database exactly. Descriptions come from MS_Description in the SQL scripts.",
    "Part A covers the foundation shared with ecare360plus (company, branches, departments, users, roles and "
    "permissions). Part B covers the HR modules built so far (Phase 1: masters, employee master, documents and "
    "verification). Later phases (roster, attendance, payroll, statutory, contract labour, appraisal) add their own "
    "modules here as they are built. Appendix A lists code values; Appendix B is an alphabetical index of tables.",
]

DOC_CONVENTIONS = [
    ("CompanyId", "The company (tenant). Every master and transaction belongs to one company; all queries filter by it. Links to CompanyMaster.CompanyId (not repeated in the relation lists)."),
    ("BranchId / BranchID", "The branch (Branchmaster.BranchID). A user sees employees only of the branches in UserBranches (Super Admin: all)."),
    ("CreatedBy, CreatedDate", "Who created the record (Users.Id) and when."),
    ("ModifiedBy, ModifiedDate", "Who last changed the record (Users.Id) and when."),
    ("IsActive", "1 = active and offered in lists; 0 = inactive."),
    ("Ecare_UserId", "The same person's Users.Id in ecare360plus (Dev_EMR) when the products are bundled."),
    ("CentralUserID", "Global identity in the Central licence database, for single sign-on (SRS 15A)."),
]

DOC_FLOWS = [
    "Organisation: CompanyMaster > Branchmaster; DepartmentMaster per company. When bundled with ecare360plus these are "
    "copied from Dev_EMR with the same ids by usp_Hr_Sync_FromEcare.",
    "Access: Users > UserBranches (where they may work) and Userroles (HR roles) > RolePermission on MenuMaster / "
    "PageMaster / PageControlMaster; UserPermission overrides per user. usp_Auth_GetEffectivePermissions decides, as in ecare360plus.",
    "Employee: Hr_Employee is the system of record for people; HrUserId links the HR login, Ecare_UserId the ecare360plus login.",
    "Lifecycle: every status change and every placement change (promotion, transfer, redesignation, manager or type change) "
    "writes an Hr_EmployeeEvent row with the effective date.",
    "Documents: Hr_DesignationDocument is the role-wise checklist (DesignationId NULL = all employees); Hr_EmployeeDocument "
    "holds the uploads and their verification; fn_Hr_Checklist combines them and gates joining and confirmation.",
]

PARTS = [
    ("A", "Foundation (shared model with ecare360plus)",
     "The organisation, users, roles, branch access, the navigation tree and permissions, and the audit log."),
    ("B", "HR — Employee Core (Phase 1)",
     "HR masters, the employee master with family and lifecycle history, and employee documents with verification."),
]

MODULES = [
    dict(code="A1", part="A", name="Organisation",
         intro="The company (tenant), its branches and departments. Synced from ecare360plus when the products are bundled.",
         tables=["CompanyMaster", "Branchmaster", "DepartmentMaster"]),
    dict(code="A2", part="A", name="Users, Roles & Branch Access",
         intro="Application logins (Users) with the branches they may work in (UserBranches) and their HR roles (Userroles).",
         tables=["Users", "roles", "Userroles", "UserBranches"]),
    dict(code="A3", part="A", name="Navigation & Permissions",
         intro="The menu tree (NAV > MENU > SUBMENU), pages and their controls, and the allow / deny grants of roles and users.",
         tables=["MenuMaster", "PageMaster", "PageControlMaster", "RolePermission", "UserPermission"]),
    dict(code="A4", part="A", name="Audit",
         intro="Sign-in, change and sync events.",
         tables=["AuditLog"]),
    dict(code="B1", part="B", name="HR Masters",
         intro="Designations (job roles), grades with pay bands, employment types and the employee number series.",
         tables=["Hr_Designation", "Hr_Grade", "Hr_EmploymentType", "Hr_CodeSeries"]),
    dict(code="B2", part="B", name="Employee Master",
         intro="One row per person employed, with family members and nominees, and the dated history of every lifecycle event.",
         tables=["Hr_Employee", "Hr_EmployeeFamily", "Hr_EmployeeEvent"]),
    dict(code="B3", part="B", name="Documents & Credential Verification",
         intro="Document types, the role-wise mandatory checklist and the employee documents with their verification (SRS 3A).",
         tables=["Hr_DocumentType", "Hr_DesignationDocument", "Hr_EmployeeDocument"]),
]

TABLE_DESC = {}

COL_DESC = {
    ("Hr_Employee", "Gender"): "M = male, F = female, O = other.",
    ("Hr_Employee", "MaritalStatus"): "S = single, M = married, W = widowed, D = divorced.",
    ("Hr_EmployeeEvent", "EventType"): "CREATED, JOINED, CONFIRMED, PROMOTION, TRANSFER, REDESIGNATION, MANAGER_CHANGE, TYPE_CHANGE, NOTICE, EXITED, GRACE.",
    ("Hr_EmployeeDocument", "VerificationMethod"): "ORIGINAL_SEEN, COUNCIL_REGISTER, UNIVERSITY, PREV_EMPLOYER, BGV_AGENCY, DIGILOCKER, WAIVED.",
    ("MenuMaster", "Menu_Type"): "NAV = top bar item, MENU = group under it, SUBMENU = group under a menu.",
    ("Users", "User_Type"): "U = staff user.",
}

CONDITIONAL = {}
CONDITION_TEXT = {}

# Logical references not declared as foreign keys: normalised column name -> table.
ALIAS = {
    "branchid": "Branchmaster", "frombranchid": "Branchmaster", "tobranchid": "Branchmaster",
    "employeeid": "Hr_Employee", "reportingmanagerid": "Hr_Employee", "frommanagerid": "Hr_Employee", "tomanagerid": "Hr_Employee",
    "departmentid": "DepartmentMaster", "fromdepartmentid": "DepartmentMaster", "todepartmentid": "DepartmentMaster",
    "designationid": "Hr_Designation", "fromdesignationid": "Hr_Designation", "todesignationid": "Hr_Designation",
    "gradeid": "Hr_Grade", "fromgradeid": "Hr_Grade", "togradeid": "Hr_Grade", "defaultgradeid": "Hr_Grade",
    "employmenttypeid": "Hr_EmploymentType", "fromemploymenttypeid": "Hr_EmploymentType", "toemploymenttypeid": "Hr_EmploymentType",
    "documenttypeid": "Hr_DocumentType", "hruserid": "Users", "reportstouserid": "Users",
}

OVERRIDE = {
    ("Users", "Ecare_UserId"): None, ("Hr_Employee", "Ecare_UserId"): None,
    ("Users", "CentralUserID"): None, ("Hr_Employee", "CentralUserID"): None,
    ("AuditLog", "EntityId"): None,
}

USER_COL = r"^(Created|Modified|Updated|LastModified|Verified|Uploaded|Assigned)_?(By|ById)?$|^(UserId|ActorId|AssignedBy)$"

LOOKUP_TABLES = []
CONTEXT_ALIAS = []
EXTRA_REF = {}

# Tables a part picks up automatically when they are not in any module yet (name patterns).
PART_RULES = {
    "A": [r"^(CompanyMaster|Branchmaster|DepartmentMaster|Users|roles|Userroles|UserBranches|Menu|Page|RolePermission|UserPermission|Audit)"],
    "B": [r"^Hr_"],
}
# never picked up automatically
EXCLUDE = [r"^__", r"^tmp", r"(?i)backup|_bak$|_old$"]
