/* Terminal administrateur, connexion dédiée à master, sans transaction.
   La source ne reçoit aucune écriture métier. Deux bases temporaires et trois
   fichiers de sauvegarde distincts sont créés. Aucune option REPLACE ou INIT.
   En cas d'échec, le script s'arrête et conserve les pièces du diagnostic. */
USE master;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF @@TRANCOUNT <> 0 THROW 51400, N'Exécuter hors transaction.', 1;
IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name=N'AtlasBoutique'
               AND state=0 AND recovery_model_desc='FULL')
   THROW 51401, N'AtlasBoutique doit être en ligne en mode FULL.', 1;
IF (SELECT COUNT(*) FROM sys.master_files WHERE database_id=DB_ID(N'AtlasBoutique')) <> 3
   OR (SELECT COUNT(*) FROM sys.master_files WHERE database_id=DB_ID(N'AtlasBoutique')
       AND name IN (N'Atlas_Primary',N'Atlas_Data',N'Atlas_Log')) <> 3
   THROW 51402, N'Adapter les trois clauses MOVE à la topologie des fichiers.', 1;

DECLARE @id varchar(32)=REPLACE(CONVERT(varchar(36),NEWID()),'-',''),
        @b nvarchar(3000)=CONVERT(nvarchar(3000),SERVERPROPERTY('InstanceDefaultBackupPath')),
        @d nvarchar(3000)=CONVERT(nvarchar(3000),SERVERPROPERTY('InstanceDefaultDataPath')),
        @l nvarchar(3000)=CONVERT(nvarchar(3000),SERVERPROPERTY('InstanceDefaultLogPath'));
IF @b IS NULL OR @d IS NULL OR @l IS NULL THROW 51403, N'Dossiers par défaut introuvables.', 1;
IF RIGHT(@b,1) NOT IN ('/','\') SET @b+=N'\';
IF RIGHT(@d,1) NOT IN ('/','\') SET @d+=N'\';
IF RIGHT(@l,1) NOT IN ('/','\') SET @l+=N'\';
DECLARE @a sysname=N'AtlasIncident_'+@id, @r sysname=N'AtlasRetour_'+@id,
        @origine nvarchar(4000)=@b+N'AtlasCopie_'+@id+N'.bak',
        @base nvarchar(4000)=@b+N'AtlasIncident_'+@id+N'.bak',
        @journal nvarchar(4000)=@b+N'AtlasIncident_'+@id+N'.trn',
        @req nvarchar(max), @cible datetime, @debut datetime2, @fin datetime2,
        @avant int, @apres int, @retrouves int, @somme int, @idA int, @idR int;
IF DB_ID(@a) IS NOT NULL OR DB_ID(@r) IS NOT NULL
   THROW 51404, N'Nom déjà attribué. Relancer pour obtenir un autre identifiant.', 1;
PRINT N'Bases temporaires : '+@a+N' / '+@r;
PRINT @origine;
PRINT @base;
PRINT @journal;

-- Les deux restaurations redirigent tous les fichiers vers des chemins inédits.
DECLARE @modele nvarchar(max)=N'RESTORE DATABASE [#DB#] FROM DISK=@f WITH CHECKSUM,
 MOVE N''Atlas_Primary'' TO N'''+REPLACE(@d,'''','''''')+N'#DB#.mdf'',
 MOVE N''Atlas_Data'' TO N'''+REPLACE(@d,'''','''''')+N'#DB#_data.ndf'',
 MOVE N''Atlas_Log'' TO N'''+REPLACE(@l,'''','''''')+N'#DB#.ldf'', ';
BACKUP DATABASE AtlasBoutique TO DISK=@origine WITH COPY_ONLY, COMPRESSION, CHECKSUM;
SET @req=REPLACE(@modele,N'#DB#',@a)+N'RECOVERY;';
EXEC sys.sp_executesql @req,N'@f nvarchar(4000)',@f=@origine;
SET @idA=DB_ID(@a);
IF @idA IS NULL OR @idA=DB_ID(N'AtlasBoutique') THROW 51405, N'Copie non identifiée.', 1;

-- Un témoin existe dans la complète. Deux autres doivent provenir du journal.
SET @req=N'USE '+QUOTENAME(@a)+N';
 CREATE TABLE dbo.TemoinPITR (Id int NOT NULL CONSTRAINT PK_TemoinPITR PRIMARY KEY, Valeur int NOT NULL);
 INSERT dbo.TemoinPITR VALUES(1,100);';
EXEC sys.sp_executesql @req;
BACKUP DATABASE @a TO DISK=@base WITH COMPRESSION, CHECKSUM;
RESTORE VERIFYONLY FROM DISK=@base WITH CHECKSUM;
SET @req=N'USE '+QUOTENAME(@a)+N';
 INSERT dbo.TemoinPITR VALUES(2,200),(3,300);
 SELECT @n=COUNT(*) FROM dbo.TemoinPITR;';
EXEC sys.sp_executesql @req,N'@n int OUTPUT',@n=@avant OUTPUT;
WAITFOR DELAY '00:00:01';
-- STOPAT utilise l'heure locale de l'instance, contrairement aux dates métier UTC.
SET @cible=GETDATE();
WAITFOR DELAY '00:00:01';
SET @req=N'USE '+QUOTENAME(@a)+N';
 DELETE dbo.TemoinPITR WHERE Id IN (2,3);
 SELECT @n=COUNT(*) FROM dbo.TemoinPITR;';
EXEC sys.sp_executesql @req,N'@n int OUTPUT',@n=@apres OUTPUT;
IF @avant<>3 OR @apres<>1 THROW 51406, N'Incident non reproduit.', 1;

-- Chronomètre de reprise, depuis la capture du journal jusqu'au contrôle métier.
SET @debut=SYSUTCDATETIME();
BACKUP LOG @a TO DISK=@journal WITH COMPRESSION, CHECKSUM;
SET @req=REPLACE(@modele,N'#DB#',@r)+N'NORECOVERY;';
EXEC sys.sp_executesql @req,N'@f nvarchar(4000)',@f=@base;
RESTORE LOG @r FROM DISK=@journal WITH CHECKSUM, STOPAT=@cible, RECOVERY;
SET @idR=DB_ID(@r);
IF @idR IS NULL OR @idR IN (@idA,DB_ID(N'AtlasBoutique')) THROW 51407, N'Retour non identifié.', 1;
SET @req=N'USE '+QUOTENAME(@r)+N';
 SELECT @n=COUNT(*), @s=SUM(Valeur) FROM dbo.TemoinPITR WHERE Id IN (1,2,3) AND Valeur=Id*100;';
EXEC sys.sp_executesql @req,N'@n int OUTPUT,@s int OUTPUT',@n=@retrouves OUTPUT,@s=@somme OUTPUT;
IF ISNULL(@retrouves,0)<>3 OR ISNULL(@somme,0)<>600 THROW 51408, N'Échec de la reprise.', 1;
SET @fin=SYSUTCDATETIME();
SELECT CONVERT(varchar(23),@cible,121) AS CibleLocale,@avant AS Avant,@apres AS ApresSuppression,
       @retrouves AS ApresReprise,@somme AS SommeControle,
       DATEDIFF_BIG(millisecond,@debut,@fin) AS Reprise_ms;
SET @req=N'DBCC CHECKDB ('+QUOTENAME(@r)+N') WITH NO_INFOMSGS, ALL_ERRORMSGS;';
EXEC sys.sp_executesql @req;

-- Double contrôle du nom et du chemin avant retrait des seules copies de cet essai.
IF NOT EXISTS (SELECT 1 FROM sys.master_files WHERE database_id=@idA AND DB_NAME(database_id)=@a
               AND file_id=1 AND physical_name=@d+@a+N'.mdf')
   OR NOT EXISTS (SELECT 1 FROM sys.master_files WHERE database_id=@idR AND DB_NAME(database_id)=@r
               AND file_id=1 AND physical_name=@d+@r+N'.mdf')
   THROW 51409, N'Identité des copies à vérifier manuellement.', 1;
SET @req=N'DROP DATABASE '+QUOTENAME(@r)+N'; DROP DATABASE '+QUOTENAME(@a)+N';';
EXEC sys.sp_executesql @req;
PRINT N'OK : deux lignes récupérées, copies retirées. Les trois sauvegardes restent disponibles.';
GO
