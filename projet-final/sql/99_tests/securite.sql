-- Chaque bloc simule un principal et vérifie un accès effectif et un refus.
SET NOCOUNT ON;
EXECUTE AS USER='uSite';
IF ISNULL(HAS_PERMS_BY_NAME('dbo.vCatalogue','OBJECT','SELECT'),0)<>1 THROW 52400,'Droit manquant vCatalogue',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.CreerClient','OBJECT','EXECUTE'),0)<>1 THROW 52400,'Droit manquant CreerClient',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.AjouterAdresse','OBJECT','EXECUTE'),0)<>1 THROW 52400,'Droit manquant AjouterAdresse',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.SuiviClient','OBJECT','EXECUTE'),0)<>1 THROW 52400,'Droit manquant SuiviClient',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.Commander','OBJECT','EXECUTE'),0)<>1 THROW 52400,'Droit manquant Commander',1;
BEGIN TRY
 SELECT TOP(1) Id FROM dbo.Client;
 THROW 52401,'Lecture directe inattendue',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>229 THROW;
 PRINT 'uSite : 5 interfaces autorisees, lecture directe Client refusee (229)';
END CATCH
SELECT TOP(1) Reference,Nom FROM dbo.vCatalogue ORDER BY Id;
DECLARE @p dbo.Panier,@id int;
INSERT @p VALUES(1,1);
BEGIN TRAN;
EXEC dbo.Commander 1,1,1,@p,@id OUTPUT;
ROLLBACK;
PRINT 'Commande applicative autorisee, essai annule';
BEGIN TRY
 EXEC dbo.Preparer -1;
 THROW 52401,'Preparation accordee au site',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>229 THROW;
 PRINT 'Preparation refusee au site (229)';
END CATCH
REVERT;
GO
EXECUTE AS USER='uCatalogue';
IF ISNULL(HAS_PERMS_BY_NAME('dbo.vCatalogue','OBJECT','SELECT'),0)<>1 THROW 52400,'Droit manquant vCatalogue',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.vStocks','OBJECT','SELECT'),0)<>1 THROW 52400,'Droit manquant vStocks',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.fnCategories','OBJECT','SELECT'),0)<>1 THROW 52400,'Droit manquant fnCategories',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.EnregistrerProduit','OBJECT','EXECUTE'),0)<>1 THROW 52400,'Droit manquant EnregistrerProduit',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.AjouterCategorie','OBJECT','EXECUTE'),0)<>1 THROW 52400,'Droit manquant AjouterCategorie',1;
BEGIN TRY
 SELECT TOP(1) Id FROM dbo.Client;
 THROW 52401,'Lecture directe inattendue',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>229 THROW;
 PRINT 'uCatalogue : 5 interfaces autorisees, lecture directe Client refusee (229)';
END CATCH

REVERT;
GO
EXECUTE AS USER='uLogistique';
IF ISNULL(HAS_PERMS_BY_NAME('dbo.vStocks','OBJECT','SELECT'),0)<>1 THROW 52400,'Droit manquant vStocks',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.vExpeditions','OBJECT','SELECT'),0)<>1 THROW 52400,'Droit manquant vExpeditions',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.Approvisionner','OBJECT','EXECUTE'),0)<>1 THROW 52400,'Droit manquant Approvisionner',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.Preparer','OBJECT','EXECUTE'),0)<>1 THROW 52400,'Droit manquant Preparer',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.Expedier','OBJECT','EXECUTE'),0)<>1 THROW 52400,'Droit manquant Expedier',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.Livrer','OBJECT','EXECUTE'),0)<>1 THROW 52400,'Droit manquant Livrer',1;
BEGIN TRY
 SELECT TOP(1) Id FROM dbo.Client;
 THROW 52401,'Lecture directe inattendue',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>229 THROW;
 PRINT 'uLogistique : 6 interfaces autorisees, lecture directe Client refusee (229)';
END CATCH
SELECT TOP(1) Reference,Stock FROM dbo.vStocks ORDER BY Id;
REVERT;
GO
EXECUTE AS USER='uSupport';
IF ISNULL(HAS_PERMS_BY_NAME('dbo.vCommandes','OBJECT','SELECT'),0)<>1 THROW 52400,'Droit manquant vCommandes',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.FicheClient','OBJECT','EXECUTE'),0)<>1 THROW 52400,'Droit manquant FicheClient',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.Annuler','OBJECT','EXECUTE'),0)<>1 THROW 52400,'Droit manquant Annuler',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.Rembourser','OBJECT','EXECUTE'),0)<>1 THROW 52400,'Droit manquant Rembourser',1;
BEGIN TRY
 SELECT TOP(1) Id FROM dbo.Client;
 THROW 52401,'Lecture directe inattendue',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>229 THROW;
 PRINT 'uSupport : 4 interfaces autorisees, lecture directe Client refusee (229)';
END CATCH
EXEC dbo.FicheClient N'client1@example.invalid';
REVERT;
GO
EXECUTE AS USER='uComptabilite';
IF ISNULL(HAS_PERMS_BY_NAME('dbo.vCommandes','OBJECT','SELECT'),0)<>1 THROW 52400,'Droit manquant vCommandes',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.vEncaissements','OBJECT','SELECT'),0)<>1 THROW 52400,'Droit manquant vEncaissements',1;
IF ISNULL(HAS_PERMS_BY_NAME('dbo.vIdentifiants','OBJECT','SELECT'),0)<>1 THROW 52400,'Droit manquant vIdentifiants',1;
BEGIN TRY
 SELECT TOP(1) Id FROM dbo.Client;
 THROW 52401,'Lecture directe inattendue',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>229 THROW;
 PRINT 'uComptabilite : 3 interfaces autorisees, lecture directe Client refusee (229)';
END CATCH
DECLARE @m nvarchar(254);
SELECT @m=Email FROM dbo.vIdentifiants WHERE Id=1;
IF @m IS NULL OR @m='client1@example.invalid' THROW 52402,'Masquage incorrect',1;
SELECT @m AS EmailMasque;
REVERT;
GO
EXECUTE AS USER='uDirection';
IF ISNULL(HAS_PERMS_BY_NAME('dbo.vVentes','OBJECT','SELECT'),0)<>1 THROW 52400,'Droit manquant vVentes',1;
BEGIN TRY
 SELECT TOP(1) Id FROM dbo.Client;
 THROW 52401,'Lecture directe inattendue',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>229 THROW;
 PRINT 'uDirection : 1 interfaces autorisees, lecture directe Client refusee (229)';
END CATCH

REVERT;
GO
EXECUTE AS USER='uPrestataire';
IF ISNULL(HAS_PERMS_BY_NAME('dbo.Payer','OBJECT','EXECUTE'),0)<>1 THROW 52400,'Droit manquant Payer',1;
BEGIN TRY
 SELECT TOP(1) Id FROM dbo.Client;
 THROW 52401,'Lecture directe inattendue',1;
END TRY
BEGIN CATCH
 IF ERROR_NUMBER()<>229 THROW;
 PRINT 'uPrestataire : 1 interfaces autorisees, lecture directe Client refusee (229)';
END CATCH

REVERT;
GO
