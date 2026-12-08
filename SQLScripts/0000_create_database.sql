-- Run against master. Creates the eMediHROne+ database (separate from the ecare360plus database, SRS 15).
IF DB_ID(N'Dev_eMediHROne') IS NULL
BEGIN
    CREATE DATABASE [Dev_eMediHROne];
END
GO
ALTER DATABASE [Dev_eMediHROne] SET READ_COMMITTED_SNAPSHOT ON WITH ROLLBACK IMMEDIATE;
GO
