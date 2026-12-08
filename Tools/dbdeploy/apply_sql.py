"""
Applies SQLScripts/*.sql to the eMediHROne+ database, in file-name order.

    python3 Tools/dbdeploy/apply_sql.py              # scripts that are new or changed since they were last applied
    python3 Tools/dbdeploy/apply_sql.py --all        # every script again (all scripts are re-runnable)
    python3 Tools/dbdeploy/apply_sql.py 0006_x.sql   # just these scripts

Scripts are split on lines holding only GO. 0000_* runs against master (it creates the database); the rest run against
the database named in ConnectionStrings:DefaultConnection of src/eMediHROne.Api/appsettings.json (ENC: values are
decrypted), or HR_DB_CONNECTION. Applied scripts and their SHA-256 are kept in dbo.__AppliedScripts.
"""
import hashlib
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
SCRIPTS = os.path.join(ROOT, "SQLScripts")
sys.path.insert(0, os.path.join(ROOT, "Tools"))
import conn_string  # noqa: E402


def settings():
    cs = os.environ.get("HR_DB_CONNECTION") or conn_string.default_connection()
    return conn_string.parse(cs)


def connect(s, database):
    import pymssql
    return pymssql.connect(server=s["server"], port=s["port"], user=s["user"], password=s["password"],
                           database=database, login_timeout=20, autocommit=True)


def batches(sql):
    return [b.strip() for b in re.split(r"^\s*GO\s*;?\s*$", sql, flags=re.IGNORECASE | re.MULTILINE) if b.strip()]


def run_file(con, path):
    with open(path, encoding="utf-8-sig") as f:
        sql = f.read()
    cur = con.cursor()
    for i, batch in enumerate(batches(sql), 1):
        try:
            cur.execute(batch)
            while cur.nextset():
                pass
        except Exception as ex:  # report which batch failed, then stop
            first = batch.splitlines()[0][:100]
            raise SystemExit(f"{os.path.basename(path)}: batch {i} failed ({first} ...)\n{ex}")
    return hashlib.sha256(sql.encode("utf-8")).hexdigest()


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    run_all = "--all" in sys.argv
    files = sorted(f for f in os.listdir(SCRIPTS) if f.endswith(".sql"))
    if args:
        files = [f for f in files if f in args]
        missing = set(args) - set(files)
        if missing:
            raise SystemExit(f"Not found in SQLScripts: {', '.join(sorted(missing))}")

    s = settings()
    db = s["database"]
    # 0000_ creates the database: run it only when the database is missing or the script is named
    with connect(s, "master") as con:
        cur = con.cursor()
        cur.execute("SELECT DB_ID(%s)", (db,))
        exists = cur.fetchone()[0] is not None
    for f in [f for f in files if f.startswith("0000_") and (not exists or f in args)]:
        with connect(s, "master") as con:
            run_file(con, os.path.join(SCRIPTS, f))
            print(f"applied  {f} (master)")

    with connect(s, db) as con:
        cur = con.cursor()
        cur.execute("""IF OBJECT_ID('dbo.__AppliedScripts') IS NULL
                       CREATE TABLE dbo.__AppliedScripts (ScriptName NVARCHAR(200) NOT NULL PRIMARY KEY,
                           Sha256 CHAR(64) NOT NULL, AppliedOn DATETIME2 NOT NULL DEFAULT SYSDATETIME())""")
        cur.execute("SELECT ScriptName, Sha256 FROM dbo.__AppliedScripts")
        applied = dict(cur.fetchall())
        for f in files:
            if f.startswith("0000_"):
                continue
            path = os.path.join(SCRIPTS, f)
            with open(path, encoding="utf-8-sig") as fh:
                digest = hashlib.sha256(fh.read().encode("utf-8")).hexdigest()
            if not run_all and not args and applied.get(f) == digest:
                continue
            run_file(con, path)
            cur.execute("""MERGE dbo.__AppliedScripts t USING (SELECT %s AS n, %s AS h) s ON t.ScriptName = s.n
                           WHEN MATCHED THEN UPDATE SET Sha256 = s.h, AppliedOn = SYSDATETIME()
                           WHEN NOT MATCHED THEN INSERT (ScriptName, Sha256) VALUES (s.n, s.h);""", (f, digest))
            print(f"applied  {f}")
    print(f"done ({db} on {s['server']})")


if __name__ == "__main__":
    main()
