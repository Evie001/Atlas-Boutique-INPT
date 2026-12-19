-- Démonstration facultative sur instance isolée avec Agent déjà en marche.
-- Crée un contrôle à la demande sans horaire ni courriel. Conserve son historique.
USE msdb;
GO
SET NOCOUNT ON;
IF NOT EXISTS (SELECT 1 FROM sys.dm_server_services WHERE servicename LIKE N'SQL Server Agent%' AND status=4)
 THROW 52930,'SQL Server Agent doit deja etre actif.',1;
DECLARE @id uniqueidentifier,@nom sysname=N'AtlasBoutique - Controle oral',
 @cmd nvarchar(max)=N'IF (SELECT COUNT_BIG(*) FROM dbo.Ligne WHERE CommandeId<=100000)<>300000 THROW 52931,''Volume inattendu'',1;';
SELECT @id=job_id FROM dbo.sysjobs WHERE name=@nom;
IF @id IS NULL
BEGIN
 BEGIN TRY
  BEGIN TRAN;
  EXEC dbo.sp_add_job @job_name=@nom,@enabled=1,@description=N'Atlas - controle manuel du lot de reference',@job_id=@id OUTPUT;
  EXEC dbo.sp_add_jobstep @job_id=@id,@step_name=N'Verifier les lignes',@subsystem=N'TSQL',
       @database_name=N'AtlasBoutique',@command=@cmd;
  EXEC dbo.sp_add_jobserver @job_id=@id,@server_name=N'(LOCAL)';
  COMMIT;
 END TRY
 BEGIN CATCH
  IF @@TRANCOUNT>0 ROLLBACK;
  THROW;
 END CATCH;
END;
IF NOT EXISTS(SELECT 1 FROM dbo.sysjobsteps WHERE job_id=@id AND step_id=1 AND command=@cmd
 AND database_name='AtlasBoutique' AND subsystem='TSQL')
 OR EXISTS(SELECT 1 FROM dbo.sysjobsteps WHERE job_id=@id AND step_id<>1)
 THROW 52932,'Definition homonyme non reconnue',1;
DECLARE @dernier int=ISNULL((SELECT MAX(instance_id) FROM dbo.sysjobhistory WHERE job_id=@id),0),@n int=0;
EXEC dbo.sp_start_job @job_id=@id;
WHILE @n<60 AND NOT EXISTS(SELECT 1 FROM dbo.sysjobhistory WHERE job_id=@id AND step_id=0 AND instance_id>@dernier)
BEGIN
 WAITFOR DELAY '00:00:01';
 SET @n+=1;
END;
SELECT run_date,run_time,run_duration,run_status,message FROM dbo.sysjobhistory
WHERE job_id=@id AND instance_id>@dernier ORDER BY instance_id;
IF NOT EXISTS(SELECT 1 FROM dbo.sysjobhistory WHERE job_id=@id AND step_id=0 AND instance_id>@dernier AND run_status=1)
 THROW 52933,'Verifier le journal du travail',1;
GO
