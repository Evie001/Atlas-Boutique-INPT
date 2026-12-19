-- Instance Windows de laboratoire. Ne remplace aucune base existante.
USE master;
GO
IF DB_ID(N'AtlasBoutique') IS NULL
BEGIN
 DECLARE @d nvarchar(4000)=REPLACE(CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultDataPath')),'''',''''''),
         @l nvarchar(4000)=REPLACE(CONVERT(nvarchar(4000),SERVERPROPERTY('InstanceDefaultLogPath')),'''','''''');
 IF @d IS NULL OR @l IS NULL THROW 52000,'Chemins de stockage absents.',1;
 DECLARE @sql nvarchar(max)=N'CREATE DATABASE AtlasBoutique ON PRIMARY
 (NAME=Atlas_Primary,FILENAME='''+@d+N'Atlas_Primary.mdf'',SIZE=64MB,FILEGROWTH=64MB),
 FILEGROUP FG_Commerce (NAME=Atlas_Data,FILENAME='''+@d+N'Atlas_Data.ndf'',SIZE=256MB,FILEGROWTH=64MB)
 LOG ON (NAME=Atlas_Log,FILENAME='''+@l+N'Atlas_Log.ldf'',SIZE=512MB,FILEGROWTH=128MB)
 COLLATE French_100_CI_AS';
 EXEC (@sql);
 EXEC AtlasBoutique.sys.sp_addextendedproperty @name=N'ProjetAtlas',@value=N'v1';
END;
IF NOT EXISTS (SELECT 1 FROM AtlasBoutique.sys.extended_properties WHERE class=0 AND name=N'ProjetAtlas' AND CONVERT(nvarchar(20),value)=N'v1')
 THROW 52001,'Base homonyme non reconnue. Installation interrompue.',1;
ALTER DATABASE AtlasBoutique SET RECOVERY FULL;
ALTER DATABASE AtlasBoutique SET QUERY_STORE=ON (OPERATION_MODE=READ_WRITE, QUERY_CAPTURE_MODE=AUTO, MAX_STORAGE_SIZE_MB=128);
GO
USE AtlasBoutique;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO
