-- Essais 2 et 3. Simulation sur la même instance avec fichiers et bases dédiés.
-- Aucune corruption provoquée. La source reçoit seulement un BACKUP COPY_ONLY.
USE master;
GO
SET NOCOUNT ON;
DECLARE @id varchar(32)=REPLACE(CONVERT(varchar(36),NEWID()),'-',''),
 @d nvarchar(2048)=CONVERT(nvarchar(2048),SERVERPROPERTY('InstanceDefaultDataPath')),
 @l nvarchar(2048)=CONVERT(nvarchar(2048),SERVERPROPERTY('InstanceDefaultLogPath')),
 @b nvarchar(2048)=CONVERT(nvarchar(2048),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF RIGHT(@b,1)<>'\' SET @b+=N'\';
DECLARE @source sysname='AtlasExercice_'+@id,@nom sysname,@cmd nvarchar(max),
 @copie nvarchar(4000)=@b+'AtlasSecours_'+@id+'.bak',
 @f nvarchar(4000)=@b+'AtlasBase_'+@id+'.bak',
 @dif nvarchar(4000)=@b+'AtlasDelta_'+@id+'.dif',
 @j nvarchar(4000)=@b+'AtlasFin_'+@id+'.trn',
 @i int=1,@avant datetime2,@apres datetime2,@ok int;
IF @d IS NULL OR @l IS NULL OR @b IS NULL OR DB_ID(@source) IS NOT NULL THROW 51510,'Destination incorrecte',1;
DECLARE @restore nvarchar(max)=N'RESTORE DATABASE [#N#] FROM DISK=@bak WITH CHECKSUM,
 MOVE N''Atlas_Primary'' TO N'''+REPLACE(@d,'''','''''')+'#N#.mdf'',
 MOVE N''Atlas_Data'' TO N'''+REPLACE(@d,'''','''''')+'#N#_data.ndf'',
 MOVE N''Atlas_Log'' TO N'''+REPLACE(@l,'''','''''')+'#N#.ldf'', ';
PRINT @copie; PRINT @f; PRINT @dif; PRINT @j;
BACKUP DATABASE AtlasBoutique TO DISK=@copie WITH COPY_ONLY, CHECKSUM, COMPRESSION;
SET @cmd=REPLACE(@restore,'#N#',@source)+'RECOVERY;';
EXEC sys.sp_executesql @cmd,N'@bak nvarchar(4000)',@copie;
SET @cmd=N'USE '+QUOTENAME(@source)+N'; CREATE TABLE dbo.TemoinSecours (n int NOT NULL CONSTRAINT PK_Secours PRIMARY KEY);
 INSERT dbo.TemoinSecours VALUES(1);';
EXEC(@cmd);
BACKUP DATABASE @source TO DISK=@f WITH CHECKSUM, COMPRESSION;
SET @cmd=N'INSERT '+QUOTENAME(@source)+N'.dbo.TemoinSecours VALUES(2);';
EXEC(@cmd);
BACKUP DATABASE @source TO DISK=@dif WITH DIFFERENTIAL, CHECKSUM, COMPRESSION;
SET @cmd=N'INSERT '+QUOTENAME(@source)+N'.dbo.TemoinSecours VALUES(3);';
EXEC(@cmd);
BACKUP LOG @source TO DISK=@j WITH CHECKSUM, COMPRESSION;
WHILE @i<=2
BEGIN
 SET @nom=CONCAT('AtlasSecours',@i,'_',@id);
 IF DB_ID(@nom) IS NOT NULL THROW 51511,'Nom occupe',1;
 SET @avant=SYSUTCDATETIME();
 SET @cmd=REPLACE(@restore,'#N#',@nom)+'NORECOVERY;';
 EXEC sys.sp_executesql @cmd,N'@bak nvarchar(4000)',@f;
 IF @i=1
 BEGIN
  -- Perte du serveur : rejouer la chaîne complète.
  RESTORE DATABASE @nom FROM DISK=@dif WITH CHECKSUM,NORECOVERY;
  RESTORE LOG @nom FROM DISK=@j WITH CHECKSUM,RECOVERY;
 END
 ELSE
 BEGIN
  -- Retour à la dernière sauvegarde réputée saine, ici la différentielle.
  RESTORE DATABASE @nom FROM DISK=@dif WITH CHECKSUM,RECOVERY;
 END;
 SET @apres=SYSUTCDATETIME();
 SET @cmd=N'DBCC CHECKDB ('+QUOTENAME(@nom)+N') WITH NO_INFOMSGS,ALL_ERRORMSGS;';
 EXEC(@cmd);
 SET @cmd=N'SELECT @n=COUNT(*) FROM '+QUOTENAME(@nom)+N'.dbo.TemoinSecours;';
 SET @ok=NULL;
 EXEC sys.sp_executesql @cmd,N'@n int OUTPUT',@ok OUTPUT;
 IF ISNULL(@ok,0)<>4-@i THROW 51512,'Etat inattendu',1;
 SELECT @i+1 AS Scenario,@ok AS Temoins,DATEDIFF_BIG(ms,@avant,@apres) AS Restauration_ms,
  DATEDIFF_BIG(ms,@avant,SYSUTCDATETIME()) AS AvecControles_ms;
 IF NOT EXISTS(SELECT 1 FROM sys.master_files WHERE database_id=DB_ID(@nom) AND file_id=1 AND physical_name=@d+@nom+'.mdf')
  THROW 51513,'Fichier inattendu',1;
 SET @cmd='DROP DATABASE '+QUOTENAME(@nom); EXEC(@cmd);
 SET @i+=1;
END;
IF NOT EXISTS(SELECT 1 FROM sys.master_files WHERE database_id=DB_ID(@source) AND file_id=1 AND physical_name=@d+@source+'.mdf')
 THROW 51514,'Fichier source inattendu',1;
SET @cmd='DROP DATABASE '+QUOTENAME(@source); EXEC(@cmd);
PRINT 'OK - simulations terminees et copies temporaires retirees';
GO
