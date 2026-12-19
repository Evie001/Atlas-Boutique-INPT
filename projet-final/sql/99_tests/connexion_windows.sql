-- Facultatif après installation. Choisir un groupe Windows dédié au site.
-- La valeur NULL permet de consulter le script sans créer de compte serveur.
USE master;
GO
DECLARE @groupe sysname=NULL, @sql nvarchar(max);
IF @groupe IS NULL RETURN;
IF @groupe NOT LIKE N'%\%' OR DB_ID('AtlasBoutique') IS NULL THROW 52911,'Groupe ou base incorrect',1;
IF SUSER_ID(@groupe) IS NULL
BEGIN
 SET @sql=N'CREATE LOGIN '+QUOTENAME(@groupe)+N' FROM WINDOWS;';
 EXEC(@sql);
END;
IF NOT EXISTS(SELECT 1 FROM sys.server_principals WHERE name=@groupe AND type='G' AND is_disabled=0)
 OR ISNULL(IS_SRVROLEMEMBER('sysadmin',@groupe),1)<>0
 THROW 52912,'Choisir un groupe Windows sans privileges administratifs',1;
SET @sql=N'USE AtlasBoutique;
IF USER_ID(@g) IS NULL CREATE USER '+QUOTENAME(@groupe)+' FOR LOGIN '+QUOTENAME(@groupe)+N';
IF NOT EXISTS(SELECT 1 FROM sys.database_principals WHERE name=@g AND sid=SUSER_SID(@g))
 THROW 52913,''Utilisateur homonyme'',1;
IF IS_ROLEMEMBER(''rSite'',@g)=0 ALTER ROLE rSite ADD MEMBER '+QUOTENAME(@groupe)+N';';
EXEC sys.sp_executesql @sql,N'@g sysname',@groupe;
GO
