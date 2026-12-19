-- Lancer A puis B dans les quatre secondes. Le jeu initial possède un article à une unité.
SET NOCOUNT ON;
DECLARE @p dbo.Panier,@id int,@produit int=(SELECT MIN(Id) FROM dbo.Produit WHERE Stock=1 AND Actif=1);
IF @produit IS NULL THROW 52410,'Aucun article a une unite',1;
INSERT @p VALUES(@produit,1);
CREATE TABLE ##AtlasDernier (ProduitId int,Debut datetime2,Fin datetime2,Erreur int);
INSERT ##AtlasDernier(ProduitId) VALUES(@produit);
BEGIN TRAN;
EXEC dbo.Commander 1,1,1,@p,@id OUTPUT;
SELECT @@SPID AS SessionA,@produit AS Produit,@id AS Commande,Stock,SYSUTCDATETIME() AS ReservationUTC FROM dbo.Produit WHERE Id=@produit;
WAITFOR DELAY '00:00:06';
COMMIT;
DECLARE @attente int=0;
WHILE NOT EXISTS(SELECT 1 FROM ##AtlasDernier WHERE Erreur IS NOT NULL) AND @attente<50
BEGIN
 WAITFOR DELAY '00:00:00.200';
 SET @attente+=1;
END;
SELECT Stock,Erreur,DATEDIFF(ms,Debut,Fin) AS AttenteB_ms FROM dbo.Produit p JOIN ##AtlasDernier a ON a.ProduitId=p.Id;
DECLARE @ok int=(SELECT COUNT(*) FROM ##AtlasDernier a JOIN dbo.Produit p ON p.Id=a.ProduitId WHERE Stock=0 AND Erreur=51003 AND DATEDIFF(ms,Debut,Fin)>500);
EXEC dbo.Annuler @id;
IF (SELECT Stock FROM dbo.Produit WHERE Id=@produit)<>1 THROW 52412,'Stock non restitue',1;
IF @ok<>1 THROW 52411,'Essai incomplet, lancer B pendant la pause de A',1;
PRINT 'RG06 OK : une seule vente, puis annulation de la commande de test et stock restitue.';
GO
