-- Sur le jeu initial. Lancer aussi parcours.sql et session_A/B.sql.
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF (SELECT COUNT(*) FROM dbo.Adresse WHERE ClientId=1)<2 THROW 52501,'Adresses',1;
IF (SELECT COUNT(*) FROM dbo.fnCategories(NULL) WHERE Id<=30)<>30 THROW 52502,'Arbre',1;
PRINT 'RG02 OK - 30 categories';
IF NOT EXISTS (SELECT 1 FROM dbo.Produit WHERE Id=2000 AND Actif=0) OR EXISTS (SELECT 1 FROM dbo.vCatalogue WHERE Id=2000) THROW 52503,'Retrait logique',1;
IF (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('dbo.Paiement'))<>6 OR EXISTS
(SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dbo.Paiement') AND name NOT IN ('Id','CommandeId','Reference','TypeOp','Montant','PayeLe')) THROW 52509,'Structure paiement',1;
PRINT 'RG09 OK - liste blanche';
BEGIN TRAN;
DECLARE @q dbo.Panier,@commande int,@s int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
INSERT @q VALUES(1,2);
EXEC dbo.Commander 1,1,1,@q,@commande OUTPUT;
IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@s-2 THROW 52512,'Reservation',1;
EXEC dbo.Annuler @commande;
IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@s THROW 52512,'Restitution',1;
ROLLBACK;
PRINT 'RG12 OK - stock restitue';
GO
-- RG01 : Dupliquer un courriel en majuscules, vérifier deux adresses.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 EXEC dbo.CreerClient 'CLIENT1@example.invalid','Essai',@id OUTPUT;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (2601,2627) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG01 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG03 : Interroger la référence retirée AT-2000 et la commander.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 INSERT @p VALUES(2000,1); EXEC dbo.Commander 1,1,1,@p,@id OUTPUT;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51003) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG03 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG04 : Envoyer un panier vide puis une adresse étrangère.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 EXEC dbo.Commander 1,1,1,@p,@id OUTPUT;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51001) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG04 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG04 : Envoyer un panier vide puis une adresse étrangère.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 INSERT @p VALUES(1,1); EXEC dbo.Commander 1,2,1,@p,@id OUTPUT;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51002) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG04 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG07 : Parcourir le cycle puis tenter un saut d’état.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 UPDATE dbo.Commande SET Statut='LIVREE' WHERE Id=100000;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51007) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG07 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG13 : Demander zéro unité.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 INSERT @p VALUES(1,0); EXEC dbo.Commander 1,1,1,@p,@id OUTPUT;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51001) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG13 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG17 : Dépasser le total d’une commande.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 EXEC dbo.Payer 100000,'ERR17','ACCEPTE',99999999;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51006) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG17 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG18 : Rejouer la même référence sur un refus.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 EXEC dbo.Payer 100000,'ERR18','REFUSE',1; EXEC dbo.Payer 100000,'ERR18','REFUSE',1;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (2601,2627) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG18 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG19 : Préparer une commande en attente.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 EXEC dbo.Preparer 100000;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51005) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG19 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG21 : Annuler une commande expédiée.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 EXEC dbo.Annuler 97000;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51005) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG21 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG22 : Rembourser plus que le paiement reçu.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 EXEC dbo.Rembourser 1,'ERR22',99999999;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51006) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG22 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG23 : Annuler une commande déjà annulée.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 EXEC dbo.Annuler 10;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51005) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG23 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG24 : Ajouter une quantité négative.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 EXEC dbo.Approvisionner 1,-1;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51008) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG24 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG25 : Associer article disponible et article retiré.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 INSERT @p VALUES(1,1),(2000,1); EXEC dbo.Commander 1,1,1,@p,@id OUTPUT;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51003) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG25 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG26 : Rejouer une livraison clôturée.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 SELECT TOP(1) @id=Id FROM dbo.Livraison WHERE LivreLe IS NOT NULL; EXEC dbo.Livrer @id;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51005) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG26 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG27 : Dupliquer le suivi d’un colis.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 INSERT dbo.Livraison(CommandeId,Transporteur,Suivi) SELECT TOP(1) CommandeId,Transporteur,Suivi FROM dbo.Livraison;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (2601,2627) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG27 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG28 : Fixer le seuil à −1.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 UPDATE dbo.Produit SET Seuil=-1 WHERE Id=1;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (547) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG28 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG29 : Enregistrer un règlement nul.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 EXEC dbo.Payer 100000,'ERR29','ACCEPTE',0;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51004) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG29 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
-- RG06 : Acheter la dernière unité dans deux sessions.
DECLARE @id int,@p dbo.Panier,@avant int=(SELECT Stock FROM dbo.Produit WHERE Id=1);
BEGIN TRY
 BEGIN TRAN;
 INSERT @p VALUES(1,2147483647); EXEC dbo.Commander 1,1,1,@p,@id OUTPUT;
 ROLLBACK;
 THROW 52600,'Absence de refus',1;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 IF ERROR_NUMBER() NOT IN (51003) THROW;
 IF (SELECT Stock FROM dbo.Produit WHERE Id=1)<>@avant THROW 52601,'Effet partiel',1;
 PRINT CONCAT('RG06 OK - refus ',ERROR_NUMBER());
END CATCH;
GO
