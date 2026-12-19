/* Installation facultative, connexion DBA. Par défaut, seule la liste est affichée.
   Renseigner un opérateur SQL Agent déjà testé et passer @Installer à 1.
   Les travaux restent désactivés jusqu'à l'activation explicite dans SQL Agent. */
USE msdb;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
DECLARE @Installer bit=0, @Operateur sysname=NULL,
        @Dossier nvarchar(2000)=CONVERT(nvarchar(2000),SERVERPROPERTY('InstanceDefaultBackupPath'));
IF @Dossier IS NULL THROW 51200, N'Dossier de sauvegarde absent.', 1;
IF RIGHT(@Dossier,1) NOT IN ('/','\') SET @Dossier+=N'\';
DECLARE @prefixe nvarchar(max)=N'IF DB_ID(N''AtlasBoutique'') IS NULL THROW 51204, N''Base absente'', 1;
DECLARE @f nvarchar(4000)=N'''+REPLACE(@Dossier,'''','''''')+N'AtlasBoutique_#TYPE#_''+
CONVERT(char(8),GETDATE(),112)+N''_''+REPLACE(CONVERT(char(8),GETDATE(),108),'':'','''')+
N''_''+CONVERT(nvarchar(36),NEWID())+N''.#EXT#'';
',
@fin nvarchar(max)=N' COMPRESSION, CHECKSUM;
RESTORE VERIFYONLY FROM DISK=@f WITH CHECKSUM;';
DECLARE @t TABLE (id int PRIMARY KEY,nom sysname,commande nvarchar(max),
                   frequence int,jours int,heure int,minutes int);
-- Fréquence Agent 8 = hebdomadaire, masque 1 = dimanche et 126 = lundi à samedi.
INSERT @t VALUES
(1,N'AtlasBoutique - Complete',REPLACE(REPLACE(@prefixe,'#TYPE#','FULL'),'#EXT#','bak')+
 N'BACKUP DATABASE AtlasBoutique TO DISK=@f WITH'+@fin,8,1,010000,0),
(2,N'AtlasBoutique - Differentielle',REPLACE(REPLACE(@prefixe,'#TYPE#','DIFF'),'#EXT#','dif')+
 N'BACKUP DATABASE AtlasBoutique TO DISK=@f WITH DIFFERENTIAL,'+@fin,8,126,010000,0),
(3,N'AtlasBoutique - Journal',REPLACE(REPLACE(@prefixe,'#TYPE#','LOG'),'#EXT#','trn')+
 N'BACKUP LOG AtlasBoutique TO DISK=@f WITH'+@fin,4,1,000000,10),
(4,N'AtlasBoutique - Integrite',N'DBCC CHECKDB (N''AtlasBoutique'') WITH NO_INFOMSGS, ALL_ERRORMSGS;',
 4,1,030000,0),
(5,N'AtlasBoutique - Index et statistiques',N'USE AtlasBoutique;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET LOCK_TIMEOUT 15000;
DECLARE @sql nvarchar(max);
DECLARE ix CURSOR LOCAL FAST_FORWARD FOR
 SELECT N''ALTER INDEX ''+QUOTENAME(i.name)+N'' ON ''+
 QUOTENAME(OBJECT_SCHEMA_NAME(i.object_id))+N''.''+QUOTENAME(OBJECT_NAME(i.object_id))+
 CASE WHEN d.avg_fragmentation_in_percent>=30 THEN N'' REBUILD WITH (MAXDOP=2);''
 ELSE N'' REORGANIZE;'' END
 FROM sys.dm_db_index_physical_stats(DB_ID(),NULL,NULL,NULL,''LIMITED'') AS d
 JOIN sys.indexes AS i ON i.object_id=d.object_id AND i.index_id=d.index_id
 JOIN sys.tables AS t ON t.object_id=i.object_id
 WHERE i.type IN (1,2) AND t.is_ms_shipped=0 AND i.is_disabled=0
 AND d.index_level=0 AND d.alloc_unit_type_desc=''IN_ROW_DATA'' AND d.page_count>=1000
 AND d.avg_fragmentation_in_percent>=10;
OPEN ix;
FETCH NEXT FROM ix INTO @sql;
WHILE @@FETCH_STATUS=0
BEGIN
 PRINT @sql;
 EXEC sys.sp_executesql @sql;
 FETCH NEXT FROM ix INTO @sql;
END;
CLOSE ix;
DEALLOCATE ix;
EXEC sys.sp_updatestats;',8,1,050000,0);
SELECT nom,frequence,jours,heure,minutes FROM @t ORDER BY id;
IF @Installer=0
BEGIN
 PRINT N'Aperçu uniquement. Aucun job créé ni déclenché.';
 RETURN;
END;
IF NOT EXISTS (SELECT 1 FROM msdb.dbo.sysoperators WHERE name=@Operateur AND enabled=1
               AND NULLIF(email_address,N'') IS NOT NULL)
 THROW 51201, N'Configurer et tester un opérateur Agent avant installation.', 1;
IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name=N'AtlasBoutique' AND recovery_model_desc='FULL')
 THROW 51202, N'La base doit être en mode FULL.', 1;

DECLARE @i int=1,@nom sysname,@cmd nvarchar(max),@freq int,@jours int,@heure int,@min int,
        @sub int,@pas int,@job uniqueidentifier,@rc int,
        @marque nvarchar(200)=N'AtlasBoutique / lot 12 / v1';
BEGIN TRY
 BEGIN TRANSACTION;
 WHILE @i<=5
 BEGIN
  SELECT @nom=nom,@cmd=commande,@freq=frequence,@jours=jours,@heure=heure,@min=minutes
  FROM @t WHERE id=@i;
  SET @sub=CASE WHEN @min=0 THEN 1 ELSE 4 END;
  SET @pas=CASE WHEN @min=0 THEN 0 ELSE @min END;
  IF EXISTS (SELECT 1 FROM dbo.sysjobs WHERE name=@nom)
  BEGIN
   IF NOT EXISTS (SELECT 1 FROM dbo.sysjobs j JOIN dbo.sysjobsteps s ON j.job_id=s.job_id
       JOIN dbo.sysoperators o ON o.id=j.notify_email_operator_id
       WHERE j.name=@nom AND j.description=@marque AND s.step_id=1
       AND s.command=@cmd AND o.name=@Operateur AND j.notify_level_email=2)
     THROW 51203, N'Job existant différent. Examiner sa définition avant toute intervention.', 1;
   PRINT @nom+N' déjà présent, laissé en place.';
  END
  ELSE
  BEGIN
   SET @job=NULL;
   EXEC @rc=dbo.sp_add_job @job_name=@nom,@enabled=0,@description=@marque,
        @notify_level_email=2,@notify_email_operator_name=@Operateur,@job_id=@job OUTPUT;
   IF @rc<>0 THROW 51210, N'Création du job impossible.', 1;
   EXEC @rc=dbo.sp_add_jobstep @job_id=@job,@step_name=N'Exécuter et contrôler',
        @subsystem=N'TSQL',@database_name=N'master',@command=@cmd,
        @on_success_action=1,@on_fail_action=2;
   IF @rc<>0 THROW 51211, N'Étape non créée.', 1;
   EXEC @rc=dbo.sp_add_jobschedule @job_id=@job,@name=@nom,@freq_type=@freq,
        @freq_interval=@jours,@freq_recurrence_factor=1,@active_start_time=@heure,
        @freq_subday_type=@sub,@freq_subday_interval=@pas;
   IF @rc<>0 THROW 51212, N'Planification non créée.', 1;
   EXEC @rc=dbo.sp_add_jobserver @job_id=@job,@server_name=N'(LOCAL)';
   IF @rc<>0 THROW 51213, N'Cible non liée.', 1;
  END;
  SET @i+=1;
 END;
 COMMIT;
END TRY
BEGIN CATCH
 IF @@TRANCOUNT<>0 ROLLBACK;
 THROW;
END CATCH;
PRINT N'Installation terminée. Les nouveaux travaux sont désactivés.';
GO
USE AtlasBoutique;
GO
