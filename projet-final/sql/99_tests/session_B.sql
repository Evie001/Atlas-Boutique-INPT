SET NOCOUNT ON;
DECLARE @p dbo.Panier,@id int,@debut datetime2=SYSUTCDATETIME();
INSERT @p SELECT ProduitId,1 FROM ##AtlasDernier;
BEGIN TRY
 EXEC dbo.Commander 2,2,2,@p,@id OUTPUT;
 EXEC dbo.Annuler @id;
 THROW 52413,'Double vente ou essai tardif',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>51003 THROW;
 UPDATE ##AtlasDernier SET Debut=@debut,Fin=SYSUTCDATETIME(),Erreur=ERROR_NUMBER();
 SELECT @@SPID AS SessionB,ERROR_NUMBER() AS Refus,ERROR_MESSAGE() AS Motif;
END CATCH
GO
