/* Console DBA. Par défaut aucune session serveur n'est créée.
   Pour actualiser les résultats après une série de requêtes, attendre la collecte
   de Query Store puis relancer dans la même base. */
USE AtlasBoutique;
GO
SET NOCOUNT ON;
SELECT actual_state_desc,readonly_reason,current_storage_size_mb,max_storage_size_mb,
       CASE WHEN actual_state_desc<>'READ_WRITE' OR current_storage_size_mb>=0.9*max_storage_size_mb
            THEN N'Contrôler la collecte' ELSE N'OK' END AS Diagnostic
FROM sys.database_query_store_options;

-- Une ligne par requête. Pondérer par le nombre d'exécutions évite une moyenne de moyennes.
-- Fenêtre courante de 24 h et référence sur les sept jours antérieurs, par fin d'intervalle.
DECLARE @maintenant datetimeoffset=SYSDATETIMEOFFSET();
;WITH mesures AS
(
 SELECT p.query_id,
        CASE WHEN i.end_time>DATEADD(day,-1,@maintenant) THEN 1 ELSE 0 END AS rec,
        SUM(s.count_executions) AS n,
        SUM(s.avg_duration*s.count_executions)/1000.0 AS ms,
        SUM(s.avg_logical_io_reads*s.count_executions) AS lectures
 FROM sys.query_store_runtime_stats AS s
 JOIN sys.query_store_plan AS p ON p.plan_id=s.plan_id
 JOIN sys.query_store_runtime_stats_interval AS i ON i.runtime_stats_interval_id=s.runtime_stats_interval_id
 WHERE s.execution_type=0 AND i.end_time>DATEADD(day,-8,@maintenant) AND i.start_time<=@maintenant
 GROUP BY p.query_id,CASE WHEN i.end_time>DATEADD(day,-1,@maintenant) THEN 1 ELSE 0 END
)
SELECT TOP (15) m.query_id,m.n AS Nb24h,ROUND(m.ms/m.n,2) AS Moy_ms,
       ROUND(m.lectures/m.n,1) AS Pages_moy, b.n AS NbReference,
       ROUND(b.ms/b.n,2) AS Base_ms,ROUND(b.lectures/b.n,1) AS Base_pages,
       CASE WHEN m.n<5 OR COALESCE(b.n,0)<5 THEN N'Échantillon limité'
            WHEN m.ms/m.n>=2*b.ms/b.n AND m.ms/m.n>500 THEN N'Régression'
            ELSE N'OK' END AS Diagnostic
FROM mesures AS m LEFT JOIN mesures AS b ON b.query_id=m.query_id AND b.rec=0
WHERE m.rec=1 ORDER BY m.ms DESC,m.query_id;

SELECT name AS Fichier, size/128.0 AS Taille_Mo,
       (size-FILEPROPERTY(name,'SpaceUsed'))/128.0 AS LibreInterne_Mo
FROM sys.database_files WHERE type=0;
SELECT CAST(used_log_space_in_percent AS decimal(6,2)) AS Journal_pct,
       CASE WHEN used_log_space_in_percent>=80 THEN N'Contrôler log_reuse_wait_desc' ELSE N'OK' END AS Diagnostic,
       (SELECT log_reuse_wait_desc FROM sys.databases WHERE database_id=DB_ID()) AS Attente
FROM sys.dm_db_log_space_usage;
SELECT v.type_sauv,b.derniere,v.limite_min,
       CASE WHEN b.derniere IS NULL THEN N'Absente'
            WHEN DATEADD(minute,v.limite_min,b.derniere)<GETDATE() THEN N'Retard' ELSE N'OK' END AS Diagnostic
FROM (VALUES('D',10200),('I',2940),('L',15)) v(type_sauv,limite_min)
OUTER APPLY (SELECT MAX(backup_finish_date) AS derniere FROM msdb.dbo.backupset
             WHERE database_name=DB_NAME() AND type=v.type_sauv AND is_copy_only=0) b;
SELECT TOP (20) j.name,j.enabled,h.run_date,h.run_time,h.run_duration AS Duree_HHMMSS,
       CASE h.run_status WHEN 0 THEN N'Échec' WHEN 1 THEN N'Succès'
            WHEN 3 THEN N'Annulé' ELSE N'À contrôler' END AS Etat
FROM msdb.dbo.sysjobs j LEFT JOIN msdb.dbo.sysjobhistory h ON h.job_id=j.job_id AND h.step_id=0
WHERE j.name LIKE N'AtlasBoutique - %' ORDER BY h.instance_id DESC;
GO
-- Extended Events. Le prédicat vise uniquement l'identifiant courant de la boutique.
-- Les variations de taille des fichiers ne nécessitent de capturer aucun texte SQL.
DECLARE @Activer bit=0,@nom sysname=CONCAT(N'AtlasBoutique_Fichiers_',DB_ID()),@sql nvarchar(max);
IF @Activer=1
BEGIN
 IF NOT EXISTS (SELECT 1 FROM sys.server_event_sessions WHERE name=@nom)
 BEGIN
  SET @sql=N'CREATE EVENT SESSION '+QUOTENAME(@nom)+N' ON SERVER
    ADD EVENT sqlserver.database_file_size_change(WHERE ([database_id]=('+
    CONVERT(nvarchar(12),DB_ID())+N')))
    ADD TARGET package0.ring_buffer(SET max_memory=(1024),max_events_limit=(200))
    WITH (MAX_DISPATCH_LATENCY=5 SECONDS,STARTUP_STATE=OFF);';
  EXEC sys.sp_executesql @sql;
  SET @sql=N'ALTER EVENT SESSION '+QUOTENAME(@nom)+N' ON SERVER STATE=START;';
  EXEC sys.sp_executesql @sql;
 END
 ELSE PRINT N'Session déjà définie. Vérifier le filtre et démarrer via SSMS si nécessaire.';
END;
SELECT @nom AS SessionXE,
       CASE WHEN EXISTS (SELECT 1 FROM sys.dm_xe_sessions WHERE name=@nom)
            THEN N'En cours' ELSE N'Inactive' END AS Etat;
;WITH cible AS (
 SELECT CAST(t.target_data AS xml) AS x FROM sys.dm_xe_sessions s
 JOIN sys.dm_xe_session_targets t ON t.event_session_address=s.address
 WHERE s.name=@nom AND t.target_name=N'ring_buffer'
)
SELECT e.v.value('(@timestamp)[1]','datetime2') AS InstantUTC,
       e.v.value('(data[@name="file_id"]/value)[1]','int') AS Fichier,
       e.v.value('(data[@name="size_change_kb"]/value)[1]','bigint') AS Variation_Ko,
       e.v.value('(data[@name="duration"]/value)[1]','bigint') AS Duree_us
FROM cible CROSS APPLY x.nodes('/RingBufferTarget/event') e(v)
WHERE e.v.value('(data[@name="database_id"]/value)[1]','int')=DB_ID()
ORDER BY InstantUTC DESC;
GO
