# eMediHROne+

HR, attendance and payroll for healthcare, built to run alone or bundled with ecare360plus.
Specification: `eMediHROnePlus_HR_Solution_SRS.docx`; phases: `eMediHROnePlus_Phasewise_Development_Plan.docx`.

## Architecture (same patterns as ecare360plus / EMR_Dev)

```
Browser ── React screens (client/, Vite) mounted in MVC pages
   │  cookie session + antiforgery header; calls only /bff/...
   ▼
eMediHROne.Web  (ASP.NET Core 9 MVC, port 5224)   EMR look (wwwroot/css/emr-theme.css copied from EMR.Web)
   │  sign-in, top menu from MenuMaster/PageMaster, encrypted ?q= page links, /bff proxy
   │  on-behalf JWT per call (HMAC-SHA256, ApiAuth:SigningKey = same key and token format as ecare360plus)
   ▼
eMediHROne.Api  (ASP.NET Core 9 Web API, port 5225)   [HrPermission("PAGE","CONTROL")] on every action
   ▼
eMediHROne.Services  (service layer, Dapper → stored procedures usp_*)
   ▼
SQL Server  Dev_eMediHROne  (separate database; org/user/role tables shaped as in Dev_EMR)
```

| Project | Holds |
|---|---|
| `src/eMediHROne.Shared` | `ConnectionStringCrypto` (ENC: AES-256-GCM, same key as ecare360plus, so the ConnStringEncryptor tool works for both), API token service, `ApiResponse<T>` |
| `src/eMediHROne.Services` | Dapper services: auth (BCrypt, lockout, company validity), permissions (`usp_Auth_GetEffectivePermissions`, cached by `Permission_Version`), employees, documents (AES-256-GCM encrypted file store), admin |
| `src/eMediHROne.Api` | REST controllers, JWT validation, permission filter, Swagger in Development |
| `src/eMediHROne.Web` | MVC host: login, branch choice/switch, layout, `/bff` proxy, `/app/link` (server-made encrypted page URLs) |
| `client/` | React 18 screens, built into `src/eMediHROne.Web/wwwroot/app` |
| `SQLScripts/` | Numbered, re-runnable scripts (schema, procedures, seed) |
| `Tools/` | `conn_string.py`, `dbdeploy/apply_sql.py`, `datadictionary/` (same generator as ecare360plus) |

**Single sign-on is left open (Phase 0):** `Users.CentralUserID` / `Hr_Employee.CentralUserID` exist, tokens share
ecare360plus's format and key, and `ApiAuth:AdditionalAudiences` can accept ecare360plus tokens. Until the identity
provider (SRS 15A) is built, bundled clients sync users from ecare360plus (with their password hash), so the same
e-mail and password work in both products.

## Setup

```bash
pip3 install -r Tools/datadictionary/requirements.txt          # pymssql, python-docx, Pillow, cryptography
python3 Tools/dbdeploy/apply_sql.py                            # creates Dev_eMediHROne if missing, applies new/changed scripts
cd client && npm install && npm run build && cd ..            # React bundle into the web app
dotnet run --project src/eMediHROne.Api --launch-profile http
dotnet run --project src/eMediHROne.Web --launch-profile http   # http://localhost:5224
```

Secrets are not in the repository: `appsettings.json` holds empty placeholders. Put the real values in
`appsettings.Local.json` next to it (git-ignored) or in environment variables (`ApiAuth__SigningKey` ...):

| App | Keys |
|---|---|
| `src/eMediHROne.Api/appsettings.Local.json` | `ConnectionStrings:DefaultConnection` (ENC: value from the ConnStringEncryptor tool), `ApiAuth:SigningKey` (32+ chars, same in both apps), `Documents:EncryptionKey` (base64 of 32 random bytes) |
| `src/eMediHROne.Web/appsettings.Local.json` | `ApiAuth:SigningKey`, `QueryStringEncryption:Key` |

```json
{ "ConnectionStrings": { "DefaultConnection": "ENC:..." }, "ApiAuth": { "SigningKey": "..." }, "Documents": { "EncryptionKey": "..." } }
```

Changing `Documents:EncryptionKey` makes already uploaded documents unreadable; keep it with the backups.
Bundled with ecare360plus: sign in as an ecare360plus Super Admin after running the sync once
(`EXEC dbo.usp_Hr_Sync_FromEcare @SourceDb = 'Dev_EMR'`, or Settings > Integration > Sync), then grant HR roles under
Settings > Security > Users. A local test sign-in, when created, is kept in `dev-credentials.local.txt` (git-ignored).

Data dictionary: `python3 Tools/datadictionary/update_data_dictionary.py` → `Docs/DataDictionary/Data_Dictionary_eMediHROne.docx`
(apply SQL scripts first; describe new tables with `EXEC dbo.usp_Dd_Describe` in the script and add them to `dd_config.py`).

## Standing rules

- Page URLs carry one encrypted `?q=` token (`Url.ActionEncrypted`, `/app/link` for React) — never plain query strings.
- Every API action has `[HrPermission]`; every new page gets a PageMaster row and controls in a SQL script.
- Business rules live in stored procedures; services stay thin. SQL scripts are numbered and re-runnable.
- Configurable per company with starter-kit seeds (`usp_Hr_Seed_StarterKit`), not hard-coded.

## Phase 1 status (Employee Core)

Built: org and security structure (company, branches, departments, users, roles, menu/page/control permissions,
users and role-permission screens); HR masters (designations, grades, employment types, document types and role-wise
checklists with the SRS 3A starter kit); employee master (personal, employment, statutory and bank with masking,
qualification and registration, family and nominees); lifecycle (join, grace, confirm, notice, exit, promotion,
transfer, redesignation, manager and type change, all dated); documents (encrypted upload, versions, verification
queue with verify / reject / waive, maker-checker, joining and confirmation gates, expiry views); ecare360plus sync and
create-employees-from-users; dashboard; reports (employee register, staff file completeness, credential register).

Not yet built (rest of Phase 1): onboarding and induction checklists, asset issue, appointment / confirmation letter
templates, pre-joining candidate portal, employee self-service (web and mobile), expiry alerts by e-mail / SMS,
background-verification agency assignment, duplicate matching in the migration (only the ecare360plus link is used),
pushing HR joiners and exits back to ecare360plus via its API, photo upload, Excel import of employee details.
